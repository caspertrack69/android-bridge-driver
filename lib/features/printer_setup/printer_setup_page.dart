import 'package:flutter/material.dart';

import '../../controllers/bridge_controller.dart';
import '../../models/printer_device.dart';
import '../shared/ui_helpers.dart';

class PrinterSetupPage extends StatelessWidget {
  const PrinterSetupPage({required this.controller, super.key});

  final BridgeController controller;

  @override
  Widget build(BuildContext context) {
    return PageScaffold(
      actions: [
        FilledButton.icon(
          onPressed: controller.busy
              ? null
              : () {
                  _action(context, controller.scanPrinters);
                },
          icon: const Icon(Icons.search),
          label: const Text('Scan Paired'),
        ),
        OutlinedButton.icon(
          onPressed: controller.busy
              ? null
              : () {
                  _action(context, controller.requestBluetoothPermissions);
                },
          icon: const Icon(Icons.bluetooth),
          label: const Text('Permission'),
        ),
        OutlinedButton.icon(
          onPressed: controller.busy
              ? null
              : () {
                  _action(context, controller.disconnectPrinter);
                },
          icon: const Icon(Icons.link_off),
          label: const Text('Disconnect'),
        ),
        IconButton.filledTonal(
          onPressed: controller.busy
              ? null
              : () {
                  _action(context, controller.runTestPrint);
                },
          tooltip: 'Test print',
          icon: const Icon(Icons.receipt),
        ),
      ],
      children: [
        InfoCard(
          title: 'Printer aktif',
          icon: Icons.print,
          children: [
            KeyValueRow(
              label: 'Nama',
              value: controller.config.selectedPrinterName ?? '-',
            ),
            KeyValueRow(
              label: 'Address',
              value: controller.config.selectedPrinterAddress ?? '-',
              monospace: true,
            ),
            KeyValueRow(
              label: 'Type',
              value: controller.config.selectedPrinterType ?? '-',
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (controller.printers.isEmpty)
          const InfoCard(
            title: 'Daftar Printer',
            icon: Icons.bluetooth_searching,
            children: [Text('Belum ada printer paired yang bisa ditampilkan.')],
          )
        else
          InfoCard(
            title: 'Daftar Printer',
            icon: Icons.bluetooth_searching,
            children: [
              ...controller.printers.map(
                (printer) => _PrinterTile(
                  printer: printer,
                  busy: controller.busy,
                  onSelect: () {
                    _action(context, () => controller.selectPrinter(printer));
                  },
                ),
              ),
            ],
          ),
      ],
    );
  }

  Future<void> _action(
    BuildContext context,
    Future<dynamic> Function() action,
  ) async {
    await runUiAction(context, () async {
      await action();
    });
    if (context.mounted) {
      showControllerMessage(context, controller.lastMessage);
    }
  }
}

class _PrinterTile extends StatelessWidget {
  const _PrinterTile({
    required this.printer,
    required this.busy,
    required this.onSelect,
  });

  final PrinterDevice printer;
  final bool busy;
  final VoidCallback onSelect;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(
        printer.connected ? Icons.print : Icons.print_outlined,
        color: printer.selected ? Theme.of(context).colorScheme.primary : null,
      ),
      title: Text(printer.name),
      subtitle: Text(printer.address),
      trailing: Wrap(
        spacing: 8,
        children: [
          if (printer.selected)
            const Chip(
              visualDensity: VisualDensity.compact,
              label: Text('Default'),
            ),
          IconButton.filledTonal(
            onPressed: busy ? null : onSelect,
            tooltip: 'Pilih printer',
            icon: const Icon(Icons.check),
          ),
        ],
      ),
    );
  }
}
