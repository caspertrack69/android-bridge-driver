import 'package:flutter/material.dart';

import '../../controllers/bridge_controller.dart';
import '../../models/print_job.dart';
import '../shared/ui_helpers.dart';

class PrintLogsPage extends StatelessWidget {
  const PrintLogsPage({required this.controller, super.key});

  final BridgeController controller;

  @override
  Widget build(BuildContext context) {
    return PageScaffold(
      actions: [
        OutlinedButton.icon(
          onPressed: controller.jobs.isEmpty || controller.busy
              ? null
              : () {
                  _action(context, controller.clearLogs);
                },
          icon: const Icon(Icons.delete_sweep),
          label: const Text('Clear Log'),
        ),
      ],
      children: [
        if (controller.jobs.isEmpty)
          const InfoCard(
            title: 'Print Logs',
            icon: Icons.receipt_long,
            children: [Text('Belum ada job cetak.')],
          )
        else
          ...controller.jobs.map(
            (job) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _JobCard(
                job: job,
                busy: controller.busy,
                onRetry: () {
                  _action(context, () => controller.retryJob(job.jobId));
                },
              ),
            ),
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

class _JobCard extends StatelessWidget {
  const _JobCard({
    required this.job,
    required this.busy,
    required this.onRetry,
  });

  final PrintJob job;
  final bool busy;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final color = switch (job.status) {
      PrintJobStatus.success => Colors.green.shade700,
      PrintJobStatus.failed => Colors.red.shade700,
      PrintJobStatus.printing => Colors.blue.shade700,
      PrintJobStatus.pending => Colors.orange.shade800,
    };

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.receipt_long, color: color),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    job.jobId,
                    style: Theme.of(context).textTheme.titleSmall,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Chip(
                  label: Text(job.status.name),
                  side: BorderSide(color: color.withValues(alpha: 0.5)),
                ),
              ],
            ),
            const SizedBox(height: 8),
            KeyValueRow(
              label: 'Invoice',
              value: job.invoiceNo.isEmpty ? '-' : job.invoiceNo,
            ),
            KeyValueRow(label: 'Request', value: _formatDate(job.createdAt)),
            KeyValueRow(
              label: 'Printed',
              value: job.printedAt == null ? '-' : _formatDate(job.printedAt!),
            ),
            KeyValueRow(label: 'Attempt', value: job.attempt.toString()),
            if (job.errorMessage != null)
              KeyValueRow(label: 'Error', value: job.errorMessage!),
            Align(
              alignment: Alignment.centerRight,
              child: IconButton.filledTonal(
                onPressed: busy || !job.canRetry ? null : onRetry,
                tooltip: 'Retry job',
                icon: const Icon(Icons.replay),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _formatDate(DateTime date) {
    String two(int value) => value.toString().padLeft(2, '0');
    return '${date.year}-${two(date.month)}-${two(date.day)} '
        '${two(date.hour)}:${two(date.minute)}:${two(date.second)}';
  }
}
