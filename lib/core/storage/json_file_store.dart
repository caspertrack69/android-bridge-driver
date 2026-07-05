import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

import '../constants/bridge_constants.dart';

class JsonFileStore {
  JsonFileStore({Directory? baseDirectory, MethodChannel? channel})
    : _baseDirectoryOverride = baseDirectory,
      _channel =
          channel ?? const MethodChannel(BridgeConstants.platformChannel);

  final Directory? _baseDirectoryOverride;
  final MethodChannel _channel;
  Directory? _resolvedBaseDirectory;

  Future<Map<String, Object?>?> readMap(String fileName) async {
    final file = await _file(fileName);
    if (!await file.exists()) {
      return null;
    }

    final content = await file.readAsString();
    if (content.trim().isEmpty) {
      return null;
    }

    final decoded = jsonDecode(content);
    if (decoded is Map) {
      return Map<String, Object?>.from(decoded);
    }

    return null;
  }

  Future<List<Map<String, Object?>>> readMapList(String fileName) async {
    final file = await _file(fileName);
    if (!await file.exists()) {
      return const [];
    }

    final content = await file.readAsString();
    if (content.trim().isEmpty) {
      return const [];
    }

    final decoded = jsonDecode(content);
    if (decoded is! List) {
      return const [];
    }

    return decoded
        .whereType<Map>()
        .map((item) => Map<String, Object?>.from(item))
        .toList(growable: false);
  }

  Future<void> writeMap(String fileName, Map<String, Object?> value) async {
    final file = await _file(fileName);
    await file.writeAsString(
      const JsonEncoder.withIndent('  ').convert(value),
      flush: true,
    );
  }

  Future<void> writeMapList(
    String fileName,
    List<Map<String, Object?>> value,
  ) async {
    final file = await _file(fileName);
    await file.writeAsString(
      const JsonEncoder.withIndent('  ').convert(value),
      flush: true,
    );
  }

  Future<void> delete(String fileName) async {
    final file = await _file(fileName);
    if (await file.exists()) {
      await file.delete();
    }
  }

  Future<File> _file(String fileName) async {
    final directory = await _baseDirectory();
    if (!await directory.exists()) {
      await directory.create(recursive: true);
    }

    return File('${directory.path}${Platform.pathSeparator}$fileName');
  }

  Future<Directory> _baseDirectory() async {
    if (_baseDirectoryOverride != null) {
      return _baseDirectoryOverride;
    }

    if (_resolvedBaseDirectory != null) {
      return _resolvedBaseDirectory!;
    }

    if (Platform.isAndroid) {
      final path = await _channel.invokeMethod<String>('getAppDataDirectory');
      if (path != null && path.isNotEmpty) {
        _resolvedBaseDirectory = Directory(path);
        return _resolvedBaseDirectory!;
      }
    }

    _resolvedBaseDirectory = Directory(
      '${Directory.systemTemp.path}${Platform.pathSeparator}android_bridge_driver',
    );
    return _resolvedBaseDirectory!;
  }
}
