import 'package:flutter/foundation.dart';

import '../core/constants/bridge_constants.dart';
import '../core/errors/bridge_exception.dart';
import '../core/storage/json_file_store.dart';
import '../models/app_config.dart';
import '../models/print_job.dart';
import '../models/printer_device.dart';
import '../services/app_config_service.dart';
import '../services/escpos_renderer_service.dart';
import '../services/local_http_server_service.dart';
import '../services/print_queue_service.dart';
import '../services/printer_connection_service.dart';

BridgeController createDefaultBridgeController() {
  final store = JsonFileStore();
  final configService = AppConfigService(store);
  final printerService = NativePrinterConnectionService();
  final queueService = PrintQueueService(
    store: store,
    printerService: printerService,
    renderer: EscPosRendererService(),
  );

  late final BridgeController controller;
  late final LocalHttpServerService serverService;

  controller = BridgeController(
    configService: configService,
    printerService: printerService,
    queueService: queueService,
    serverFactory: () => serverService,
  );

  serverService = LocalHttpServerService(
    configProvider: () => controller.config,
    statusProvider: controller.statusJson,
    printersProvider: controller.listPrintersForApi,
    printerSelector: controller.selectPrinterFromApi,
    receiptSubmitter: controller.submitReceiptFromApi,
    testPrintSubmitter: controller.submitTestPrintFromApi,
    jobProvider: controller.findJob,
    jobRetry: controller.retryJobFromApi,
  );

  return controller;
}

typedef LocalServerFactory = LocalHttpServerService Function();

class BridgeController extends ChangeNotifier {
  BridgeController({
    required AppConfigService configService,
    required PrinterConnectionService printerService,
    required PrintQueueService queueService,
    required LocalServerFactory serverFactory,
  }) : _configService = configService,
       _printerService = printerService,
       _queueService = queueService,
       _serverFactory = serverFactory;

  final AppConfigService _configService;
  final PrinterConnectionService _printerService;
  final PrintQueueService _queueService;
  final LocalServerFactory _serverFactory;

  LocalHttpServerService? _serverService;
  AppConfig _config = AppConfig.defaults(token: 'BOOTSTRAP');
  List<PrinterDevice> _printers = const [];
  String? _lastMessage;
  bool _initialized = false;
  bool _busy = false;

  AppConfig get config => _config;

  List<PrinterDevice> get printers => _printers;

  List<PrintJob> get jobs => _queueService.jobs;

  QueueSnapshot get queueSnapshot => _queueService.snapshot;

  bool get initialized => _initialized;

  bool get busy => _busy;

  String? get lastMessage => _lastMessage;

  bool get bridgeRunning => _serverService?.isRunning ?? false;

  String get bridgeBaseUrl => _serverService?.baseUrl ?? _config.baseUrl;

  Future<void> initialize() async {
    if (_initialized) {
      return;
    }

    await _runBusy(() async {
      _config = await _configService.load();
      await _queueService.load();
      _serverService = _serverFactory();
      _initialized = true;
      if (_config.startBridgeOnOpen) {
        await startBridge();
      }
      await scanPrinters(silent: true);
    });
  }

  Future<void> startBridge() async {
    final server = _serverService ?? _serverFactory();
    _serverService = server;
    await server.start();
    if (_config.keepServiceAlive) {
      await _ignoreNativeFailure(_printerService.startForegroundService);
    }
    _lastMessage = 'Bridge aktif di ${server.baseUrl}';
    notifyListeners();
  }

  Future<void> stopBridge() async {
    await _serverService?.stop();
    await _ignoreNativeFailure(_printerService.stopForegroundService);
    _lastMessage = 'Bridge dihentikan.';
    notifyListeners();
  }

  Future<void> saveConfig(AppConfig nextConfig) async {
    final oldPort = _config.serverPort;
    final oldKeepAlive = _config.keepServiceAlive;
    _config = nextConfig;
    await _configService.save(_config);

    if (bridgeRunning && oldPort != nextConfig.serverPort) {
      await _serverService?.restart();
    }

    if (bridgeRunning && oldKeepAlive != nextConfig.keepServiceAlive) {
      if (nextConfig.keepServiceAlive) {
        await _ignoreNativeFailure(_printerService.startForegroundService);
      } else {
        await _ignoreNativeFailure(_printerService.stopForegroundService);
      }
    }

    _lastMessage = 'Konfigurasi disimpan.';
    notifyListeners();
  }

  Future<void> regenerateToken() async {
    await saveConfig(_config.copyWith(bridgeToken: AppConfig.generateToken()));
    _lastMessage = 'Token bridge diperbarui.';
    notifyListeners();
  }

  Future<bool> requestBluetoothPermissions() async {
    final granted = await _printerService.requestBluetoothPermissions();
    _lastMessage = granted
        ? 'Permission Bluetooth siap.'
        : 'Permission Bluetooth belum diberikan.';
    notifyListeners();
    return granted;
  }

  Future<void> scanPrinters({bool silent = false}) async {
    await _runBusy(() async {
      try {
        _printers = await listPrintersForApi();
        if (!silent) {
          _lastMessage = 'Ditemukan ${_printers.length} printer paired.';
        }
      } on BridgeException catch (error) {
        _printers = const [];
        if (!silent) {
          _lastMessage = error.message;
        }
      }
    });
  }

  Future<void> selectPrinter(PrinterDevice printer) async {
    await _runBusy(() async {
      final connected = await _printerService
          .connect(printer)
          .timeout(BridgeConstants.bluetoothConnectTimeout);
      _config = _config.copyWith(
        selectedPrinterName: connected.name,
        selectedPrinterAddress: connected.address,
        selectedPrinterType: connected.type,
      );
      await _configService.save(_config);
      await scanPrinters(silent: true);
      _lastMessage = 'Printer ${connected.name} terhubung.';
    });
  }

  Future<void> disconnectPrinter() async {
    await _runBusy(() async {
      await _printerService.disconnect();
      _config = _config.copyWith(clearPrinter: true);
      await _configService.save(_config);
      await scanPrinters(silent: true);
      _lastMessage = 'Printer dilepas.';
    });
  }

  Future<PrintJob> runTestPrint() async {
    late PrintJob job;
    await _runBusy(() async {
      job = await _queueService.submitTestPrint(
        paper: _config.paperSize,
        message: 'Test print from AndroidBridgeDriver',
        config: _config,
      );
      _lastMessage = job.status == PrintJobStatus.success
          ? 'Test print berhasil.'
          : job.errorMessage;
    });
    return job;
  }

  Future<PrintJob> retryJob(String jobId) async {
    late PrintJob job;
    await _runBusy(() async {
      job = await _queueService.retry(jobId, _config);
      _lastMessage = job.status == PrintJobStatus.success
          ? 'Retry print berhasil.'
          : job.errorMessage;
    });
    return job;
  }

  Future<void> clearLogs() async {
    await _queueService.clear();
    _lastMessage = 'Log cetak dikosongkan.';
    notifyListeners();
  }

  Future<Map<String, Object?>> statusJson() async {
    final connected = await _safeIsConnected();
    final selected = _config.hasSelectedPrinter;
    final status = selected && connected ? 'ready' : 'printer_not_connected';
    final success = selected && connected;

    return {
      'success': success,
      'driver': BridgeConstants.driverName,
      'status': status,
      'message': success
          ? 'Bridge siap menerima request.'
          : 'Printer belum terhubung',
      'device_name': _config.deviceName,
      'base_url': bridgeBaseUrl,
      'printer': {
        'connected': connected,
        'name': _config.selectedPrinterName,
        'address': _config.selectedPrinterAddress,
        'paper': _config.paperSize,
      },
      'queue': _queueService.snapshot.toJson(),
    };
  }

  Future<List<PrinterDevice>> listPrintersForApi() async {
    final connectedPrinter = await _printerService.connectedPrinter();
    final printers = await _printerService.listPairedPrinters();
    return printers
        .map(
          (printer) => printer.copyWith(
            selected: printer.address == _config.selectedPrinterAddress,
            connected: connectedPrinter?.address == printer.address,
          ),
        )
        .toList(growable: false);
  }

  Future<Map<String, Object?>> selectPrinterFromApi(
    Map<String, Object?> payload,
  ) async {
    final address = payload['address']?.toString() ?? '';
    if (address.isEmpty) {
      throw BridgeException.invalidPayload('Field address wajib diisi.');
    }

    final printer = PrinterDevice(
      name: payload['name']?.toString() ?? 'Bluetooth Printer',
      address: address,
      type: payload['type']?.toString() ?? BridgeConstants.bluetoothClassicType,
      paired: true,
      selected: false,
      connected: false,
    );
    await selectPrinter(printer);
    return {'success': true, 'message': 'Printer berhasil dipilih'};
  }

  Future<PrintJob> submitReceiptFromApi(Map<String, Object?> payload) async {
    final job = await _queueService.submitReceipt(payload, _config);
    notifyListeners();
    return job;
  }

  Future<PrintJob> submitTestPrintFromApi(Map<String, Object?> payload) async {
    final paper = payload['paper']?.toString();
    final message = payload['message']?.toString();
    final job = await _queueService.submitTestPrint(
      paper: paper == '58mm' ? '58mm' : '80mm',
      message: message == null || message.isEmpty
          ? 'Test print from AndroidBridgeDriver'
          : message,
      config: _config,
    );
    notifyListeners();
    return job;
  }

  PrintJob? findJob(String jobId) => _queueService.find(jobId);

  Future<PrintJob> retryJobFromApi(String jobId) async {
    final job = await _queueService.retry(jobId, _config);
    notifyListeners();
    return job;
  }

  Future<void> _runBusy(Future<void> Function() action) async {
    _busy = true;
    notifyListeners();
    try {
      await action();
    } on BridgeException catch (error) {
      _lastMessage = error.message;
      rethrow;
    } catch (error) {
      _lastMessage = 'Operasi gagal: $error';
      rethrow;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<bool> _safeIsConnected() async {
    try {
      return await _printerService.isConnected();
    } catch (_) {
      return false;
    }
  }

  Future<void> _ignoreNativeFailure(Future<void> Function() action) async {
    try {
      await action();
    } catch (_) {
      // Foreground notification is an operational aid; bridge API should still run.
    }
  }
}
