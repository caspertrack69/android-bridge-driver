import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../controllers/bridge_controller.dart';
import '../../models/app_config.dart';
import '../shared/ui_helpers.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({required this.controller, super.key});

  final BridgeController controller;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late final TextEditingController _deviceName;
  late final TextEditingController _port;
  late final TextEditingController _allowedOrigins;
  late final TextEditingController _characters;
  late String _paperSize;
  late bool _autoCut;
  late bool _autoReconnect;
  late bool _startBridgeOnOpen;
  late bool _keepServiceAlive;
  late bool _startOnBoot;

  @override
  void initState() {
    super.initState();
    _load(widget.controller.config);
  }

  @override
  void dispose() {
    _deviceName.dispose();
    _port.dispose();
    _allowedOrigins.dispose();
    _characters.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final config = widget.controller.config;
    return PageScaffold(
      actions: [
        FilledButton.icon(
          onPressed: widget.controller.busy
              ? null
              : () {
                  _save(context);
                },
          icon: const Icon(Icons.save),
          label: const Text('Save'),
        ),
        OutlinedButton.icon(
          onPressed: widget.controller.busy
              ? null
              : () {
                  _regenerateToken(context);
                },
          icon: const Icon(Icons.refresh),
          label: const Text('Regenerate Token'),
        ),
        IconButton.filledTonal(
          onPressed: () {
            _copyToken(context, config.bridgeToken);
          },
          tooltip: 'Copy token',
          icon: const Icon(Icons.copy),
        ),
      ],
      children: [
        InfoCard(
          title: 'Bridge Config',
          icon: Icons.settings_ethernet,
          children: [
            TextField(
              controller: _deviceName,
              decoration: const InputDecoration(labelText: 'Device name'),
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _port,
              decoration: const InputDecoration(labelText: 'Local server port'),
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _allowedOrigins,
              decoration: const InputDecoration(labelText: 'Allowed origin'),
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: 12),
            KeyValueRow(
              label: 'Bridge token',
              value: config.bridgeToken,
              monospace: true,
            ),
          ],
        ),
        const SizedBox(height: 12),
        InfoCard(
          title: 'Printer Config',
          icon: Icons.tune,
          children: [
            DropdownButtonFormField<String>(
              initialValue: _paperSize,
              decoration: const InputDecoration(labelText: 'Paper size'),
              items: const [
                DropdownMenuItem(value: '58mm', child: Text('58mm')),
                DropdownMenuItem(value: '80mm', child: Text('80mm')),
              ],
              onChanged: (value) {
                if (value == null) {
                  return;
                }
                setState(() {
                  _paperSize = value;
                  _characters.text = value == '58mm' ? '32' : '48';
                });
              },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _characters,
              decoration: const InputDecoration(
                labelText: 'Character per line',
              ),
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _autoCut,
              onChanged: (value) => setState(() => _autoCut = value),
              title: const Text('Auto cut'),
              secondary: const Icon(Icons.content_cut),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _autoReconnect,
              onChanged: (value) => setState(() => _autoReconnect = value),
              title: const Text('Auto reconnect'),
              secondary: const Icon(Icons.link),
            ),
          ],
        ),
        const SizedBox(height: 12),
        InfoCard(
          title: 'Runtime',
          icon: Icons.memory,
          children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _startBridgeOnOpen,
              onChanged: (value) => setState(() => _startBridgeOnOpen = value),
              title: const Text('Start bridge saat app dibuka'),
              secondary: const Icon(Icons.play_circle),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _keepServiceAlive,
              onChanged: (value) => setState(() => _keepServiceAlive = value),
              title: const Text('Foreground notification'),
              secondary: const Icon(Icons.notifications_active),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _startOnBoot,
              onChanged: (value) => setState(() => _startOnBoot = value),
              title: const Text('Start on boot'),
              secondary: const Icon(Icons.power_settings_new),
            ),
          ],
        ),
      ],
    );
  }

  void _load(AppConfig config) {
    _deviceName = TextEditingController(text: config.deviceName);
    _port = TextEditingController(text: config.serverPort.toString());
    _allowedOrigins = TextEditingController(text: config.allowedOrigins);
    _characters = TextEditingController(
      text: config.effectiveCharacterPerLine.toString(),
    );
    _paperSize = config.paperSize;
    _autoCut = config.autoCut;
    _autoReconnect = config.autoReconnect;
    _startBridgeOnOpen = config.startBridgeOnOpen;
    _keepServiceAlive = config.keepServiceAlive;
    _startOnBoot = config.startOnBoot;
  }

  Future<void> _save(BuildContext context) async {
    final port = int.tryParse(_port.text) ?? 9210;
    final characters =
        int.tryParse(_characters.text) ?? (_paperSize == '58mm' ? 32 : 48);
    if (port < 1 || port > 65535) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Port harus 1 sampai 65535.')),
      );
      return;
    }
    if (characters < 24 || characters > 64) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Character per line harus 24 sampai 64.')),
      );
      return;
    }

    await runUiAction(context, () {
      return widget.controller.saveConfig(
        widget.controller.config.copyWith(
          deviceName: _deviceName.text.trim().isEmpty
              ? 'Tablet Kasir'
              : _deviceName.text.trim(),
          serverPort: port,
          allowedOrigins: _allowedOrigins.text.trim().isEmpty
              ? '*'
              : _allowedOrigins.text.trim(),
          paperSize: _paperSize,
          characterPerLine: characters,
          autoCut: _autoCut,
          autoReconnect: _autoReconnect,
          startBridgeOnOpen: _startBridgeOnOpen,
          keepServiceAlive: _keepServiceAlive,
          startOnBoot: _startOnBoot,
        ),
      );
    });
    if (context.mounted) {
      showControllerMessage(context, widget.controller.lastMessage);
    }
  }

  Future<void> _regenerateToken(BuildContext context) async {
    await runUiAction(context, widget.controller.regenerateToken);
    if (context.mounted) {
      showControllerMessage(context, widget.controller.lastMessage);
    }
  }

  Future<void> _copyToken(BuildContext context, String token) async {
    await Clipboard.setData(ClipboardData(text: token));
    if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Token disalin.')));
    }
  }
}
