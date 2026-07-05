class BridgeConstants {
  const BridgeConstants._();

  static const driverName = 'AndroidBridgeDriver';
  static const defaultPort = 9210;
  static const defaultPaperSize = '80mm';
  static const defaultDeviceName = 'Tablet Kasir';
  static const maxPayloadBytes = 64 * 1024;
  static const bluetoothConnectTimeout = Duration(seconds: 8);
  static const printTimeout = Duration(seconds: 15);
  static const autoReconnectAttempts = 3;
  static const platformChannel = 'android_bridge_driver/platform';
  static const bluetoothClassicType = 'bluetooth_classic';
}
