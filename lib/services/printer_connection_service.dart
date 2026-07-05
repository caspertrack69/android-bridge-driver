import 'package:flutter/services.dart';

import '../core/constants/bridge_constants.dart';
import '../core/errors/bridge_error_code.dart';
import '../core/errors/bridge_exception.dart';
import '../models/printer_device.dart';

abstract class PrinterConnectionService {
  Future<bool> requestBluetoothPermissions();

  Future<List<PrinterDevice>> listPairedPrinters();

  Future<PrinterDevice> connect(PrinterDevice printer);

  Future<void> disconnect();

  Future<bool> isConnected();

  Future<PrinterDevice?> connectedPrinter();

  Future<void> writeBytes(Uint8List bytes);

  Future<void> startForegroundService();

  Future<void> stopForegroundService();
}

class NativePrinterConnectionService implements PrinterConnectionService {
  NativePrinterConnectionService({MethodChannel? channel})
    : _channel =
          channel ?? const MethodChannel(BridgeConstants.platformChannel);

  final MethodChannel _channel;

  @override
  Future<bool> requestBluetoothPermissions() async {
    return await _invoke<bool>('requestBluetoothPermissions') ?? false;
  }

  @override
  Future<List<PrinterDevice>> listPairedPrinters() async {
    final result =
        await _invoke<List<dynamic>>('listPairedPrinters') ?? const [];
    return result
        .whereType<Map>()
        .map((item) => PrinterDevice.fromJson(item))
        .toList(growable: false);
  }

  @override
  Future<PrinterDevice> connect(PrinterDevice printer) async {
    final result = await _invoke<Map<dynamic, dynamic>>('connectPrinter', {
      'address': printer.address,
    });
    if (result == null) {
      throw const BridgeException(
        BridgeErrorCode.printerDisconnected,
        'Printer tidak mengembalikan status koneksi.',
      );
    }

    return PrinterDevice.fromJson(result);
  }

  @override
  Future<void> disconnect() async {
    await _invoke<void>('disconnectPrinter');
  }

  @override
  Future<bool> isConnected() async {
    return await _invoke<bool>('isPrinterConnected') ?? false;
  }

  @override
  Future<PrinterDevice?> connectedPrinter() async {
    final result = await _invoke<Map<dynamic, dynamic>>('connectedPrinter');
    if (result == null) {
      return null;
    }

    return PrinterDevice.fromJson(result);
  }

  @override
  Future<void> writeBytes(Uint8List bytes) async {
    await _invoke<void>('writePrinterBytes', bytes);
  }

  @override
  Future<void> startForegroundService() async {
    await _invoke<void>('startForegroundService');
  }

  @override
  Future<void> stopForegroundService() async {
    await _invoke<void>('stopForegroundService');
  }

  Future<T?> _invoke<T>(String method, [Object? arguments]) async {
    try {
      return await _channel.invokeMethod<T>(method, arguments);
    } on PlatformException catch (error) {
      throw BridgeException(
        _mapPlatformCode(error.code),
        error.message ?? 'Operasi native gagal.',
        statusCode: error.code == BridgeErrorCode.permissionRequired
            ? 403
            : 400,
      );
    }
  }

  String _mapPlatformCode(String code) {
    switch (code) {
      case BridgeErrorCode.permissionRequired:
      case BridgeErrorCode.printerConnectTimeout:
      case BridgeErrorCode.printerDisconnected:
      case BridgeErrorCode.printTimeout:
      case BridgeErrorCode.unsupportedPrinter:
      case BridgeErrorCode.printFailed:
        return code;
      default:
        return BridgeErrorCode.printFailed;
    }
  }
}
