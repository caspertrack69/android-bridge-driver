import 'dart:typed_data';

import 'package:bridge/models/printer_device.dart';
import 'package:bridge/services/printer_connection_service.dart';

class FakePrinterConnectionService implements PrinterConnectionService {
  FakePrinterConnectionService({
    this.connected = true,
    List<PrinterDevice>? printers,
  }) : printers =
           printers ??
           const [
             PrinterDevice(
               name: 'Thermal Printer',
               address: '00:11:22:33:44:55',
               type: 'bluetooth_classic',
               paired: true,
               selected: true,
               connected: true,
             ),
           ];

  bool connected;
  final List<PrinterDevice> printers;
  final List<Uint8List> writes = [];
  bool permissionGranted = true;
  bool foregroundStarted = false;

  @override
  Future<PrinterDevice?> connectedPrinter() async {
    if (!connected) {
      return null;
    }
    return printers.first.copyWith(connected: true, selected: true);
  }

  @override
  Future<PrinterDevice> connect(PrinterDevice printer) async {
    connected = true;
    return printer.copyWith(connected: true, selected: true);
  }

  @override
  Future<void> disconnect() async {
    connected = false;
  }

  @override
  Future<bool> isConnected() async => connected;

  @override
  Future<List<PrinterDevice>> listPairedPrinters() async => printers;

  @override
  Future<bool> requestBluetoothPermissions() async => permissionGranted;

  @override
  Future<void> startForegroundService() async {
    foregroundStarted = true;
  }

  @override
  Future<void> stopForegroundService() async {
    foregroundStarted = false;
  }

  @override
  Future<void> writeBytes(Uint8List bytes) async {
    if (!connected) {
      throw StateError('Printer disconnected');
    }
    writes.add(bytes);
  }
}
