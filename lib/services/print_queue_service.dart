import 'dart:async';

import '../core/constants/bridge_constants.dart';
import '../core/errors/bridge_error_code.dart';
import '../core/errors/bridge_exception.dart';
import '../core/storage/json_file_store.dart';
import '../models/app_config.dart';
import '../models/print_job.dart';
import '../models/printer_device.dart';
import '../models/receipt_payload.dart';
import 'escpos_renderer_service.dart';
import 'printer_connection_service.dart';

class PrintQueueService {
  PrintQueueService({
    required JsonFileStore store,
    required PrinterConnectionService printerService,
    required EscPosRendererService renderer,
  }) : _store = store,
       _printerService = printerService,
       _renderer = renderer;

  static const _fileName = 'print_jobs.json';

  final JsonFileStore _store;
  final PrinterConnectionService _printerService;
  final EscPosRendererService _renderer;
  final List<PrintJob> _jobs = [];
  Future<void> _queueLock = Future.value();

  List<PrintJob> get jobs {
    final sorted = List<PrintJob>.from(_jobs);
    sorted.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return sorted;
  }

  QueueSnapshot get snapshot {
    return QueueSnapshot(
      pending: _jobs
          .where((job) => job.status == PrintJobStatus.pending)
          .length,
      printing: _jobs
          .where((job) => job.status == PrintJobStatus.printing)
          .length,
      failed: _jobs.where((job) => job.status == PrintJobStatus.failed).length,
      success: _jobs
          .where((job) => job.status == PrintJobStatus.success)
          .length,
    );
  }

  Future<void> load() async {
    final rows = await _store.readMapList(_fileName);
    _jobs
      ..clear()
      ..addAll(
        rows.map(PrintJob.fromJson).where((job) => job.jobId.isNotEmpty),
      );
  }

  Future<void> clear() async {
    _jobs.clear();
    await _persist();
  }

  PrintJob? find(String jobId) {
    return _jobs.cast<PrintJob?>().firstWhere(
      (job) => job?.jobId == jobId,
      orElse: () => null,
    );
  }

  Future<PrintJob> submitReceipt(Map<String, Object?> json, AppConfig config) {
    final payload = ReceiptPayload.fromJson(json);
    return _enqueue(payload, config);
  }

  Future<PrintJob> submitTestPrint({
    required String paper,
    required String message,
    required AppConfig config,
  }) {
    final jobId = _testJobId();
    final payload = ReceiptPayload.test(
      jobId: jobId,
      paper: paper,
      message: message,
    );
    return _enqueue(payload, config);
  }

  Future<PrintJob> retry(String jobId, AppConfig config) {
    final job = find(jobId);
    if (job == null) {
      throw const BridgeException(
        BridgeErrorCode.invalidPayload,
        'Job cetak tidak ditemukan.',
        statusCode: 404,
      );
    }

    if (job.payloadJson == null) {
      throw const BridgeException(
        BridgeErrorCode.invalidPayload,
        'Payload job tidak tersedia untuk dicetak ulang.',
      );
    }

    final payloadJson = Map<String, Object?>.from(job.payloadJson!);
    payloadJson['force_reprint'] = true;
    return _enqueue(ReceiptPayload.fromJson(payloadJson), config);
  }

  Future<PrintJob> _enqueue(ReceiptPayload payload, AppConfig config) {
    final completer = Completer<PrintJob>();
    _queueLock = _queueLock.then((_) async {
      try {
        completer.complete(await _enqueueLocked(payload, config));
      } catch (error, stackTrace) {
        completer.completeError(error, stackTrace);
      }
    });
    return completer.future;
  }

  Future<PrintJob> _enqueueLocked(
    ReceiptPayload payload,
    AppConfig config,
  ) async {
    final existing = find(payload.jobId);
    if (existing != null && !payload.forceReprint) {
      if (existing.status == PrintJobStatus.success ||
          existing.status == PrintJobStatus.printing ||
          existing.status == PrintJobStatus.pending) {
        return existing;
      }
    }

    final job = PrintJob(
      jobId: payload.jobId,
      source: payload.source,
      invoiceNo: payload.receipt.invoiceNo,
      status: PrintJobStatus.pending,
      createdAt: DateTime.now(),
      attempt: existing == null ? 0 : existing.attempt,
      payloadJson: payload.originalJson,
    );
    _upsert(job);
    await _persist();
    return _processJob(job, payload, config);
  }

  Future<PrintJob> _processJob(
    PrintJob job,
    ReceiptPayload payload,
    AppConfig config,
  ) async {
    var current = job.copyWith(
      status: PrintJobStatus.printing,
      attempt: job.attempt + 1,
      clearError: true,
    );
    _upsert(current);
    await _persist();

    try {
      if (!config.hasSelectedPrinter) {
        throw const BridgeException(
          BridgeErrorCode.printerNotSelected,
          'Printer belum dipilih.',
        );
      }

      await _ensureConnected(config);
      final bytes = _renderer.renderReceipt(payload, config);
      await _printerService
          .writeBytes(bytes)
          .timeout(BridgeConstants.printTimeout);

      current = current.copyWith(
        status: PrintJobStatus.success,
        printedAt: DateTime.now(),
        clearError: true,
      );
      _upsert(current);
      await _persist();
      return current;
    } on TimeoutException {
      return _markFailed(
        current,
        BridgeErrorCode.printTimeout,
        'Proses cetak melewati batas waktu.',
      );
    } on BridgeException catch (error) {
      return _markFailed(current, error.errorCode, error.message);
    } catch (error) {
      return _markFailed(
        current,
        BridgeErrorCode.unknownError,
        'Proses cetak gagal: $error',
      );
    }
  }

  Future<void> _ensureConnected(AppConfig config) async {
    if (await _printerService.isConnected()) {
      return;
    }

    if (!config.autoReconnect) {
      throw const BridgeException(
        BridgeErrorCode.printerDisconnected,
        'Printer tidak terhubung.',
      );
    }

    final printer = config.selectedPrinterAddress == null
        ? null
        : await _printerService.listPairedPrinters().then(
            (printers) => printers.cast<PrinterDevice?>().firstWhere(
              (item) => item?.address == config.selectedPrinterAddress,
              orElse: () => null,
            ),
          );

    if (printer == null) {
      throw const BridgeException(
        BridgeErrorCode.printerDisconnected,
        'Printer default tidak ditemukan di daftar paired Bluetooth.',
      );
    }

    BridgeException? lastError;
    for (
      var attempt = 0;
      attempt < BridgeConstants.autoReconnectAttempts;
      attempt++
    ) {
      try {
        await _printerService
            .connect(printer)
            .timeout(BridgeConstants.bluetoothConnectTimeout);
        return;
      } on TimeoutException {
        lastError = const BridgeException(
          BridgeErrorCode.printerConnectTimeout,
          'Koneksi printer melewati batas waktu.',
        );
      } on BridgeException catch (error) {
        lastError = error;
      }
    }

    throw lastError ??
        const BridgeException(
          BridgeErrorCode.printerDisconnected,
          'Printer tidak terhubung.',
        );
  }

  Future<PrintJob> _markFailed(
    PrintJob job,
    String errorCode,
    String message,
  ) async {
    final failed = job.copyWith(
      status: PrintJobStatus.failed,
      errorCode: errorCode,
      errorMessage: message,
    );
    _upsert(failed);
    await _persist();
    return failed;
  }

  void _upsert(PrintJob job) {
    final index = _jobs.indexWhere((item) => item.jobId == job.jobId);
    if (index >= 0) {
      _jobs[index] = job;
      return;
    }

    _jobs.add(job);
  }

  Future<void> _persist() async {
    await _store.writeMapList(
      _fileName,
      _jobs.map((job) => job.toJson()).toList(growable: false),
    );
  }

  String _testJobId() {
    final now = DateTime.now();
    String two(int value) => value.toString().padLeft(2, '0');
    return 'TEST-${now.year}${two(now.month)}${two(now.day)}-'
        '${two(now.hour)}${two(now.minute)}${two(now.second)}';
  }
}
