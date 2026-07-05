class BridgeErrorCode {
  const BridgeErrorCode._();

  static const bridgeNotRunning = 'BRIDGE_NOT_RUNNING';
  static const unauthorized = 'UNAUTHORIZED';
  static const invalidPayload = 'INVALID_PAYLOAD';
  static const printerNotSelected = 'PRINTER_NOT_SELECTED';
  static const printerDisconnected = 'PRINTER_DISCONNECTED';
  static const printerConnectTimeout = 'PRINTER_CONNECT_TIMEOUT';
  static const printTimeout = 'PRINT_TIMEOUT';
  static const printFailed = 'PRINT_FAILED';
  static const duplicateJob = 'DUPLICATE_JOB';
  static const unsupportedPaperSize = 'UNSUPPORTED_PAPER_SIZE';
  static const unsupportedPrinter = 'UNSUPPORTED_PRINTER';
  static const permissionRequired = 'PERMISSION_REQUIRED';
  static const unknownError = 'UNKNOWN_ERROR';
}
