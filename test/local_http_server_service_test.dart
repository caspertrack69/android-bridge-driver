import 'dart:convert';
import 'dart:io';

import 'package:bridge/core/storage/json_file_store.dart';
import 'package:bridge/models/app_config.dart';
import 'package:bridge/services/escpos_renderer_service.dart';
import 'package:bridge/services/local_http_server_service.dart';
import 'package:bridge/services/print_queue_service.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';
import 'test_payloads.dart';

void main() {
  late Directory tempDir;
  late FakePrinterConnectionService printer;
  late PrintQueueService queue;
  late AppConfig config;
  late LocalHttpServerService server;
  late HttpClient client;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('bridge_http_test_');
    printer = FakePrinterConnectionService();
    queue = PrintQueueService(
      store: JsonFileStore(baseDirectory: tempDir),
      printerService: printer,
      renderer: EscPosRendererService(),
    );
    await queue.load();
    config = AppConfig.defaults(token: 'TOKEN').copyWith(
      serverPort: 0,
      selectedPrinterName: 'Thermal Printer',
      selectedPrinterAddress: '00:11:22:33:44:55',
      selectedPrinterType: 'bluetooth_classic',
    );
    server = LocalHttpServerService(
      configProvider: () => config,
      statusProvider: () async => {
        'success': true,
        'driver': 'AndroidBridgeDriver',
        'status': 'ready',
        'queue': queue.snapshot.toJson(),
      },
      printersProvider: printer.listPairedPrinters,
      printerSelector: (payload) async => {
        'success': true,
        'message': 'Printer berhasil dipilih',
      },
      receiptSubmitter: (payload) => queue.submitReceipt(payload, config),
      testPrintSubmitter: (payload) => queue.submitTestPrint(
        paper: payload['paper']?.toString() ?? '80mm',
        message: payload['message']?.toString() ?? 'Test',
        config: config,
      ),
      jobProvider: queue.find,
      jobRetry: (jobId) => queue.retry(jobId, config),
    );
    await server.start();
    client = HttpClient();
  });

  tearDown(() async {
    client.close(force: true);
    await server.stop();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('rejects missing bridge token', () async {
    final request = await client.getUrl(Uri.parse('${server.baseUrl}/status'));
    final response = await request.close();
    final body = await utf8.decodeStream(response);

    expect(response.statusCode, 401);
    expect(body, contains('UNAUTHORIZED'));
  });

  test('answers status with token and CORS headers', () async {
    final request = await client.getUrl(Uri.parse('${server.baseUrl}/status'));
    request.headers
      ..set('X-Bridge-Token', 'TOKEN')
      ..set('Origin', 'https://pos.example.test');
    final response = await request.close();
    final body = jsonDecode(await utf8.decodeStream(response));

    expect(response.statusCode, 200);
    expect(response.headers.value('Access-Control-Allow-Origin'), '*');
    expect(body['driver'], 'AndroidBridgeDriver');
  });

  test('prints receipt through HTTP API', () async {
    final request = await client.postUrl(
      Uri.parse('${server.baseUrl}/print/receipt'),
    );
    request.headers
      ..set('X-Bridge-Token', 'TOKEN')
      ..contentType = ContentType.json;
    request.write(jsonEncode(receiptPayload()));
    final response = await request.close();
    final body = jsonDecode(await utf8.decodeStream(response));

    expect(response.statusCode, 200);
    expect(body['success'], true);
    expect(body['job_id'], 'INV-20260705-0001');
    expect(printer.writes, hasLength(1));
  });
}
