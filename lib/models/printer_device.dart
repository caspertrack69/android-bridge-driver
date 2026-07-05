import '../core/constants/bridge_constants.dart';

class PrinterDevice {
  const PrinterDevice({
    required this.name,
    required this.address,
    required this.type,
    required this.paired,
    required this.selected,
    required this.connected,
  });

  final String name;
  final String address;
  final String type;
  final bool paired;
  final bool selected;
  final bool connected;

  PrinterDevice copyWith({
    String? name,
    String? address,
    String? type,
    bool? paired,
    bool? selected,
    bool? connected,
  }) {
    return PrinterDevice(
      name: name ?? this.name,
      address: address ?? this.address,
      type: type ?? this.type,
      paired: paired ?? this.paired,
      selected: selected ?? this.selected,
      connected: connected ?? this.connected,
    );
  }

  Map<String, Object?> toJson() {
    return {
      'name': name,
      'address': address,
      'type': type,
      'paired': paired,
      'selected': selected,
      'connected': connected,
    };
  }

  factory PrinterDevice.fromJson(Map<Object?, Object?> json) {
    return PrinterDevice(
      name: _string(json['name'], 'Bluetooth Printer'),
      address: _string(json['address'], ''),
      type: _string(json['type'], BridgeConstants.bluetoothClassicType),
      paired: _bool(json['paired'], true),
      selected: _bool(json['selected'], false),
      connected: _bool(json['connected'], false),
    );
  }

  static String _string(Object? value, String fallback) {
    if (value is String && value.isNotEmpty) {
      return value;
    }

    return fallback;
  }

  static bool _bool(Object? value, bool fallback) {
    if (value is bool) {
      return value;
    }

    return fallback;
  }
}
