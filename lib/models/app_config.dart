import 'dart:convert';
import 'dart:math';

import '../core/constants/bridge_constants.dart';

class AppConfig {
  const AppConfig({
    required this.deviceName,
    required this.bridgeToken,
    required this.serverPort,
    required this.allowedOrigins,
    required this.selectedPrinterName,
    required this.selectedPrinterAddress,
    required this.selectedPrinterType,
    required this.paperSize,
    required this.characterPerLine,
    required this.autoCut,
    required this.autoReconnect,
    required this.startBridgeOnOpen,
    required this.keepServiceAlive,
    required this.startOnBoot,
  });

  final String deviceName;
  final String bridgeToken;
  final int serverPort;
  final String allowedOrigins;
  final String? selectedPrinterName;
  final String? selectedPrinterAddress;
  final String? selectedPrinterType;
  final String paperSize;
  final int characterPerLine;
  final bool autoCut;
  final bool autoReconnect;
  final bool startBridgeOnOpen;
  final bool keepServiceAlive;
  final bool startOnBoot;

  bool get hasSelectedPrinter =>
      selectedPrinterAddress != null && selectedPrinterAddress!.isNotEmpty;

  int get effectiveCharacterPerLine {
    if (characterPerLine > 0) {
      return characterPerLine;
    }

    return paperSize == '58mm' ? 32 : 48;
  }

  List<String> get allowedOriginList {
    return allowedOrigins
        .split(',')
        .map((origin) => origin.trim())
        .where((origin) => origin.isNotEmpty)
        .toList(growable: false);
  }

  String get baseUrl => 'http://127.0.0.1:$serverPort';

  AppConfig copyWith({
    String? deviceName,
    String? bridgeToken,
    int? serverPort,
    String? allowedOrigins,
    String? selectedPrinterName,
    String? selectedPrinterAddress,
    String? selectedPrinterType,
    String? paperSize,
    int? characterPerLine,
    bool? autoCut,
    bool? autoReconnect,
    bool? startBridgeOnOpen,
    bool? keepServiceAlive,
    bool? startOnBoot,
    bool clearPrinter = false,
  }) {
    return AppConfig(
      deviceName: deviceName ?? this.deviceName,
      bridgeToken: bridgeToken ?? this.bridgeToken,
      serverPort: serverPort ?? this.serverPort,
      allowedOrigins: allowedOrigins ?? this.allowedOrigins,
      selectedPrinterName: clearPrinter
          ? null
          : selectedPrinterName ?? this.selectedPrinterName,
      selectedPrinterAddress: clearPrinter
          ? null
          : selectedPrinterAddress ?? this.selectedPrinterAddress,
      selectedPrinterType: clearPrinter
          ? null
          : selectedPrinterType ?? this.selectedPrinterType,
      paperSize: paperSize ?? this.paperSize,
      characterPerLine: characterPerLine ?? this.characterPerLine,
      autoCut: autoCut ?? this.autoCut,
      autoReconnect: autoReconnect ?? this.autoReconnect,
      startBridgeOnOpen: startBridgeOnOpen ?? this.startBridgeOnOpen,
      keepServiceAlive: keepServiceAlive ?? this.keepServiceAlive,
      startOnBoot: startOnBoot ?? this.startOnBoot,
    );
  }

  Map<String, Object?> toJson() {
    return {
      'device_name': deviceName,
      'bridge_token': bridgeToken,
      'server_port': serverPort,
      'allowed_origins': allowedOrigins,
      'selected_printer_name': selectedPrinterName,
      'selected_printer_address': selectedPrinterAddress,
      'selected_printer_type': selectedPrinterType,
      'paper_size': paperSize,
      'character_per_line': characterPerLine,
      'auto_cut': autoCut,
      'auto_reconnect': autoReconnect,
      'start_bridge_on_open': startBridgeOnOpen,
      'keep_service_alive': keepServiceAlive,
      'start_on_boot': startOnBoot,
    };
  }

  factory AppConfig.fromJson(Map<String, Object?> json) {
    final paperSize = _string(
      json['paper_size'],
      BridgeConstants.defaultPaperSize,
    );
    final defaultCharacters = paperSize == '58mm' ? 32 : 48;

    return AppConfig(
      deviceName: _string(
        json['device_name'],
        BridgeConstants.defaultDeviceName,
      ),
      bridgeToken: _string(json['bridge_token'], generateToken()),
      serverPort: _int(json['server_port'], BridgeConstants.defaultPort),
      allowedOrigins: _string(json['allowed_origins'], '*'),
      selectedPrinterName: _nullableString(json['selected_printer_name']),
      selectedPrinterAddress: _nullableString(json['selected_printer_address']),
      selectedPrinterType: _nullableString(json['selected_printer_type']),
      paperSize: paperSize == '58mm' ? '58mm' : '80mm',
      characterPerLine: _int(json['character_per_line'], defaultCharacters),
      autoCut: _bool(json['auto_cut'], true),
      autoReconnect: _bool(json['auto_reconnect'], true),
      startBridgeOnOpen: _bool(json['start_bridge_on_open'], true),
      keepServiceAlive: _bool(json['keep_service_alive'], true),
      startOnBoot: _bool(json['start_on_boot'], false),
    );
  }

  factory AppConfig.defaults({String? token}) {
    return AppConfig(
      deviceName: BridgeConstants.defaultDeviceName,
      bridgeToken: token ?? generateToken(),
      serverPort: BridgeConstants.defaultPort,
      allowedOrigins: '*',
      selectedPrinterName: null,
      selectedPrinterAddress: null,
      selectedPrinterType: null,
      paperSize: BridgeConstants.defaultPaperSize,
      characterPerLine: 48,
      autoCut: true,
      autoReconnect: true,
      startBridgeOnOpen: true,
      keepServiceAlive: true,
      startOnBoot: false,
    );
  }

  static String generateToken() {
    final bytes = List<int>.generate(24, (_) => Random.secure().nextInt(256));
    return base64Url.encode(bytes).replaceAll('=', '');
  }

  static String _string(Object? value, String fallback) {
    if (value is String && value.trim().isNotEmpty) {
      return value.trim();
    }

    return fallback;
  }

  static String? _nullableString(Object? value) {
    if (value is String && value.trim().isNotEmpty) {
      return value.trim();
    }

    return null;
  }

  static int _int(Object? value, int fallback) {
    if (value is int) {
      return value;
    }

    if (value is num) {
      return value.toInt();
    }

    if (value is String) {
      return int.tryParse(value) ?? fallback;
    }

    return fallback;
  }

  static bool _bool(Object? value, bool fallback) {
    if (value is bool) {
      return value;
    }

    if (value is String) {
      return value == 'true';
    }

    return fallback;
  }
}
