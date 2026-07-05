import 'package:flutter/material.dart';

import '../../controllers/bridge_controller.dart';
import '../shared/ui_helpers.dart';

class DashboardPage extends StatelessWidget {
  const DashboardPage({
    required this.controller,
    required this.onOpenSettings,
    super.key,
  });

  final BridgeController controller;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final config = controller.config;
    final queue = controller.queueSnapshot;
    final lastJob = controller.jobs.isEmpty ? null : controller.jobs.first;

    return PageScaffold(
      actions: [
        FilledButton.icon(
          onPressed: controller.busy
              ? null
              : () {
                  _action(
                    context,
                    controller.bridgeRunning
                        ? controller.stopBridge
                        : controller.startBridge,
                  );
                },
          icon: Icon(controller.bridgeRunning ? Icons.stop : Icons.play_arrow),
          label: Text(
            controller.bridgeRunning ? 'Stop Bridge' : 'Start Bridge',
          ),
        ),
        OutlinedButton.icon(
          onPressed: controller.busy
              ? null
              : () {
                  _action(context, controller.runTestPrint);
                },
          icon: const Icon(Icons.receipt),
          label: const Text('Test Print'),
        ),
        IconButton.filledTonal(
          onPressed: onOpenSettings,
          tooltip: 'Buka konfigurasi',
          icon: const Icon(Icons.settings),
        ),
      ],
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            StatusPill(
              label: controller.bridgeRunning ? 'Bridge aktif' : 'Bridge stop',
              color: controller.bridgeRunning
                  ? Colors.green.shade700
                  : Colors.red.shade700,
              icon: controller.bridgeRunning ? Icons.lan : Icons.lan_outlined,
            ),
            StatusPill(
              label: config.hasSelectedPrinter
                  ? 'Printer dipilih'
                  : 'Printer kosong',
              color: config.hasSelectedPrinter
                  ? Colors.blue.shade700
                  : Colors.orange.shade800,
              icon: config.hasSelectedPrinter
                  ? Icons.print
                  : Icons.print_disabled,
            ),
          ],
        ),
        const SizedBox(height: 16),
        InfoCard(
          title: 'Bridge',
          icon: Icons.router,
          children: [
            KeyValueRow(
              label: 'Base URL',
              value: controller.bridgeBaseUrl,
              monospace: true,
            ),
            KeyValueRow(label: 'Device', value: config.deviceName),
            KeyValueRow(label: 'Port', value: config.serverPort.toString()),
            KeyValueRow(
              label: 'Token',
              value: _maskToken(config.bridgeToken),
              monospace: true,
            ),
          ],
        ),
        const SizedBox(height: 12),
        InfoCard(
          title: 'Printer',
          icon: Icons.print,
          children: [
            KeyValueRow(
              label: 'Nama',
              value: config.selectedPrinterName ?? '-',
            ),
            KeyValueRow(
              label: 'Address',
              value: config.selectedPrinterAddress ?? '-',
              monospace: true,
            ),
            KeyValueRow(label: 'Paper', value: config.paperSize),
            KeyValueRow(
              label: 'Karakter/baris',
              value: config.effectiveCharacterPerLine.toString(),
            ),
          ],
        ),
        const SizedBox(height: 12),
        InfoCard(
          title: 'Queue',
          icon: Icons.queue,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _QueueChip(label: 'Pending', value: queue.pending),
                _QueueChip(label: 'Printing', value: queue.printing),
                _QueueChip(label: 'Success', value: queue.success),
                _QueueChip(label: 'Failed', value: queue.failed),
              ],
            ),
            if (lastJob != null) ...[
              const SizedBox(height: 12),
              KeyValueRow(
                label: 'Job terakhir',
                value: lastJob.jobId,
                monospace: true,
              ),
              KeyValueRow(label: 'Status', value: lastJob.status.name),
            ],
          ],
        ),
      ],
    );
  }

  Future<void> _action(
    BuildContext context,
    Future<dynamic> Function() action,
  ) async {
    await runUiAction(context, action);
    if (context.mounted) {
      showControllerMessage(context, controller.lastMessage);
    }
  }

  String _maskToken(String token) {
    if (token.length <= 10) {
      return token;
    }

    return '${token.substring(0, 6)}...${token.substring(token.length - 4)}';
  }
}

class _QueueChip extends StatelessWidget {
  const _QueueChip({required this.label, required this.value});

  final String label;
  final int value;

  @override
  Widget build(BuildContext context) {
    return Chip(
      label: Text('$label: $value'),
      avatar: const Icon(Icons.circle, size: 12),
    );
  }
}
