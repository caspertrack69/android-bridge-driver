import 'package:flutter/material.dart';

import 'controllers/bridge_controller.dart';
import 'features/dashboard/dashboard_page.dart';
import 'features/print_logs/print_logs_page.dart';
import 'features/printer_setup/printer_setup_page.dart';
import 'features/settings/settings_page.dart';

class AndroidBridgeApp extends StatefulWidget {
  const AndroidBridgeApp({required this.controller, super.key});

  final BridgeController controller;

  @override
  State<AndroidBridgeApp> createState() => _AndroidBridgeAppState();
}

class _AndroidBridgeAppState extends State<AndroidBridgeApp> {
  @override
  void initState() {
    super.initState();
    widget.controller.initialize();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'AndroidBridgeDriver',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xff0f766e),
          brightness: Brightness.light,
        ),
        cardTheme: const CardThemeData(
          elevation: 0,
          margin: EdgeInsets.zero,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(8)),
            side: BorderSide(color: Color(0xffd7dee2)),
          ),
        ),
      ),
      home: BridgeHome(controller: widget.controller),
    );
  }
}

class BridgeHome extends StatefulWidget {
  const BridgeHome({required this.controller, super.key});

  final BridgeController controller;

  @override
  State<BridgeHome> createState() => _BridgeHomeState();
}

class _BridgeHomeState extends State<BridgeHome> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        if (!widget.controller.initialized) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        final pages = [
          DashboardPage(
            controller: widget.controller,
            onOpenSettings: () => _setIndex(2),
          ),
          PrinterSetupPage(controller: widget.controller),
          SettingsPage(controller: widget.controller),
          PrintLogsPage(controller: widget.controller),
        ];

        return Scaffold(
          appBar: AppBar(
            title: const Text('AndroidBridgeDriver'),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: _BridgeStatusChip(
                  running: widget.controller.bridgeRunning,
                ),
              ),
            ],
          ),
          body: LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth >= 840) {
                return Row(
                  children: [
                    NavigationRail(
                      selectedIndex: _index,
                      onDestinationSelected: _setIndex,
                      labelType: NavigationRailLabelType.all,
                      destinations: const [
                        NavigationRailDestination(
                          icon: Icon(Icons.dashboard_outlined),
                          selectedIcon: Icon(Icons.dashboard),
                          label: Text('Dashboard'),
                        ),
                        NavigationRailDestination(
                          icon: Icon(Icons.print_outlined),
                          selectedIcon: Icon(Icons.print),
                          label: Text('Printer'),
                        ),
                        NavigationRailDestination(
                          icon: Icon(Icons.settings_outlined),
                          selectedIcon: Icon(Icons.settings),
                          label: Text('Config'),
                        ),
                        NavigationRailDestination(
                          icon: Icon(Icons.receipt_long_outlined),
                          selectedIcon: Icon(Icons.receipt_long),
                          label: Text('Logs'),
                        ),
                      ],
                    ),
                    const VerticalDivider(width: 1),
                    Expanded(child: pages[_index]),
                  ],
                );
              }

              return pages[_index];
            },
          ),
          bottomNavigationBar: MediaQuery.sizeOf(context).width >= 840
              ? null
              : NavigationBar(
                  selectedIndex: _index,
                  onDestinationSelected: _setIndex,
                  destinations: const [
                    NavigationDestination(
                      icon: Icon(Icons.dashboard_outlined),
                      selectedIcon: Icon(Icons.dashboard),
                      label: 'Dashboard',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.print_outlined),
                      selectedIcon: Icon(Icons.print),
                      label: 'Printer',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.settings_outlined),
                      selectedIcon: Icon(Icons.settings),
                      label: 'Config',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.receipt_long_outlined),
                      selectedIcon: Icon(Icons.receipt_long),
                      label: 'Logs',
                    ),
                  ],
                ),
        );
      },
    );
  }

  void _setIndex(int value) {
    setState(() => _index = value);
  }
}

class _BridgeStatusChip extends StatelessWidget {
  const _BridgeStatusChip({required this.running});

  final bool running;

  @override
  Widget build(BuildContext context) {
    final color = running ? Colors.green.shade700 : Colors.red.shade700;
    return Tooltip(
      message: running ? 'Bridge aktif' : 'Bridge berhenti',
      child: Chip(
        avatar: Icon(
          running ? Icons.lan : Icons.lan_outlined,
          color: color,
          size: 18,
        ),
        label: Text(running ? 'Aktif' : 'Stop'),
        side: BorderSide(color: color.withValues(alpha: 0.45)),
      ),
    );
  }
}
