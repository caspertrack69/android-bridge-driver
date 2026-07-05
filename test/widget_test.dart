import 'package:bridge/controllers/bridge_controller.dart';
import 'package:bridge/core/storage/json_file_store.dart';
import 'package:bridge/features/dashboard/dashboard_page.dart';
import 'package:bridge/services/app_config_service.dart';
import 'package:bridge/services/escpos_renderer_service.dart';
import 'package:bridge/services/local_http_server_service.dart';
import 'package:bridge/services/print_queue_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';

void main() {
  testWidgets('dashboard exposes bridge and printer operations', (
    tester,
  ) async {
    final store = JsonFileStore();
    final printer = FakePrinterConnectionService();
    final queue = PrintQueueService(
      store: store,
      printerService: printer,
      renderer: EscPosRendererService(),
    );
    late final BridgeController controller;
    late final LocalHttpServerService server;

    controller = BridgeController(
      configService: AppConfigService(store),
      printerService: printer,
      queueService: queue,
      serverFactory: () => server,
    );
    server = LocalHttpServerService(
      configProvider: () => controller.config,
      statusProvider: controller.statusJson,
      printersProvider: controller.listPrintersForApi,
      printerSelector: controller.selectPrinterFromApi,
      receiptSubmitter: controller.submitReceiptFromApi,
      testPrintSubmitter: controller.submitTestPrintFromApi,
      jobProvider: controller.findJob,
      jobRetry: controller.retryJobFromApi,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DashboardPage(controller: controller, onOpenSettings: () {}),
        ),
      ),
    );

    expect(find.text('Bridge'), findsOneWidget);
    expect(find.text('Printer'), findsOneWidget);
    expect(find.text('Queue'), findsOneWidget);
    expect(find.byIcon(Icons.receipt), findsOneWidget);
  });
}
