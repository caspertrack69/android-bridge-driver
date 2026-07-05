import 'dart:io';

import 'package:bridge/core/storage/json_file_store.dart';
import 'package:bridge/models/app_config.dart';
import 'package:bridge/models/print_job.dart';
import 'package:bridge/services/escpos_renderer_service.dart';
import 'package:bridge/services/print_queue_service.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';
import 'test_payloads.dart';

void main() {
  late Directory tempDir;
  late FakePrinterConnectionService printer;
  late PrintQueueService queue;
  late AppConfig config;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('bridge_queue_test_');
    printer = FakePrinterConnectionService();
    queue = PrintQueueService(
      store: JsonFileStore(baseDirectory: tempDir),
      printerService: printer,
      renderer: EscPosRendererService(),
    );
    await queue.load();
    config = AppConfig.defaults(token: 'TOKEN').copyWith(
      selectedPrinterName: 'Thermal Printer',
      selectedPrinterAddress: '00:11:22:33:44:55',
      selectedPrinterType: 'bluetooth_classic',
    );
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test(
    'prints a receipt job once and returns existing success on duplicate job id',
    () async {
      final first = await queue.submitReceipt(receiptPayload(), config);
      final duplicate = await queue.submitReceipt(receiptPayload(), config);

      expect(first.status, PrintJobStatus.success);
      expect(duplicate.status, PrintJobStatus.success);
      expect(printer.writes, hasLength(1));
    },
  );

  test('force reprint prints the same job again', () async {
    await queue.submitReceipt(receiptPayload(), config);
    await queue.submitReceipt(receiptPayload(forceReprint: true), config);

    expect(printer.writes, hasLength(2));
  });

  test('fails clearly when printer is not selected', () async {
    final job = await queue.submitReceipt(
      receiptPayload(),
      AppConfig.defaults(token: 'TOKEN'),
    );

    expect(job.status, PrintJobStatus.failed);
    expect(job.errorCode, 'PRINTER_NOT_SELECTED');
  });
}
