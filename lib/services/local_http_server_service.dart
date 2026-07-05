import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../core/constants/bridge_constants.dart';
import '../core/errors/bridge_error_code.dart';
import '../core/errors/bridge_exception.dart';
import '../models/app_config.dart';
import '../models/print_job.dart';
import '../models/printer_device.dart';

typedef StatusProvider = Future<Map<String, Object?>> Function();
typedef PrintersProvider = Future<List<PrinterDevice>> Function();
typedef PrinterSelector =
    Future<Map<String, Object?>> Function(Map<String, Object?> payload);
typedef PrintSubmitter =
    Future<PrintJob> Function(Map<String, Object?> payload);
typedef TestPrintSubmitter =
    Future<PrintJob> Function(Map<String, Object?> payload);
typedef JobProvider = PrintJob? Function(String jobId);
typedef JobRetry = Future<PrintJob> Function(String jobId);

class LocalHttpServerService {
  LocalHttpServerService({
    required AppConfig Function() configProvider,
    required StatusProvider statusProvider,
    required PrintersProvider printersProvider,
    required PrinterSelector printerSelector,
    required PrintSubmitter receiptSubmitter,
    required TestPrintSubmitter testPrintSubmitter,
    required JobProvider jobProvider,
    required JobRetry jobRetry,
  }) : _configProvider = configProvider,
       _statusProvider = statusProvider,
       _printersProvider = printersProvider,
       _printerSelector = printerSelector,
       _receiptSubmitter = receiptSubmitter,
       _testPrintSubmitter = testPrintSubmitter,
       _jobProvider = jobProvider,
       _jobRetry = jobRetry;

  final AppConfig Function() _configProvider;
  final StatusProvider _statusProvider;
  final PrintersProvider _printersProvider;
  final PrinterSelector _printerSelector;
  final PrintSubmitter _receiptSubmitter;
  final TestPrintSubmitter _testPrintSubmitter;
  final JobProvider _jobProvider;
  final JobRetry _jobRetry;
  HttpServer? _server;
  StreamSubscription<HttpRequest>? _subscription;

  bool get isRunning => _server != null;

  int? get boundPort => _server?.port;

  String get baseUrl =>
      'http://127.0.0.1:${boundPort ?? _configProvider().serverPort}';

  Future<void> start() async {
    if (_server != null) {
      return;
    }

    final config = _configProvider();
    _server = await HttpServer.bind(
      InternetAddress.loopbackIPv4,
      config.serverPort,
      shared: true,
    );
    _subscription = _server!.listen(_handleRequest);
  }

  Future<void> stop() async {
    await _subscription?.cancel();
    _subscription = null;
    await _server?.close(force: true);
    _server = null;
  }

  Future<void> restart() async {
    await stop();
    await start();
  }

  Future<void> _handleRequest(HttpRequest request) async {
    final config = _configProvider();
    final corsAllowed = _writeCorsHeaders(request, config);
    if (!corsAllowed) {
      _sendJson(
        request,
        403,
        const BridgeException(
          BridgeErrorCode.unauthorized,
          'Origin tidak diizinkan mengakses bridge.',
          statusCode: 403,
        ).toJson(),
      );
      return;
    }

    if (request.method == 'OPTIONS') {
      request.response.statusCode = HttpStatus.noContent;
      await request.response.close();
      return;
    }

    try {
      _authorize(request, config);
      await _route(request);
    } on BridgeException catch (error) {
      _sendJson(request, error.statusCode, error.toJson());
    } catch (error) {
      _sendJson(
        request,
        HttpStatus.internalServerError,
        BridgeException(
          BridgeErrorCode.unknownError,
          'Bridge gagal memproses request: $error',
          statusCode: 500,
        ).toJson(),
      );
    }
  }

  Future<void> _route(HttpRequest request) async {
    final segments = request.uri.pathSegments;
    final method = request.method;

    if (method == 'GET' && _matches(segments, ['status'])) {
      _sendJson(request, 200, await _statusProvider());
      return;
    }

    if (method == 'GET' && _matches(segments, ['printers'])) {
      final printers = await _printersProvider();
      _sendJson(request, 200, {
        'success': true,
        'printers': printers.map((printer) => printer.toJson()).toList(),
      });
      return;
    }

    if (method == 'POST' && _matches(segments, ['printer', 'select'])) {
      _sendJson(request, 200, await _printerSelector(await _readJson(request)));
      return;
    }

    if (method == 'POST' && _matches(segments, ['print', 'test'])) {
      final job = await _testPrintSubmitter(await _readJson(request));
      _sendJson(
        request,
        job.status == PrintJobStatus.success ? 200 : 400,
        _jobResponse(job),
      );
      return;
    }

    if (method == 'POST' && _matches(segments, ['print', 'receipt'])) {
      final job = await _receiptSubmitter(await _readJson(request));
      final statusCode =
          job.status == PrintJobStatus.success ||
              job.status == PrintJobStatus.pending ||
              job.status == PrintJobStatus.printing
          ? 200
          : 400;
      _sendJson(request, statusCode, _jobResponse(job));
      return;
    }

    if (method == 'GET' && segments.length == 2 && segments.first == 'jobs') {
      final job = _jobProvider(segments[1]);
      if (job == null) {
        throw const BridgeException(
          BridgeErrorCode.invalidPayload,
          'Job cetak tidak ditemukan.',
          statusCode: 404,
        );
      }
      _sendJson(request, 200, {'success': true, ...job.toApiJson()});
      return;
    }

    if (method == 'POST' &&
        segments.length == 3 &&
        segments.first == 'jobs' &&
        segments.last == 'retry') {
      final job = await _jobRetry(segments[1]);
      _sendJson(request, job.status == PrintJobStatus.success ? 200 : 400, {
        ..._jobResponse(job),
        'status': job.status == PrintJobStatus.pending
            ? 'queued'
            : job.status.name,
      });
      return;
    }

    throw const BridgeException(
      BridgeErrorCode.invalidPayload,
      'Endpoint bridge tidak ditemukan.',
      statusCode: 404,
    );
  }

  Map<String, Object?> _jobResponse(PrintJob job) {
    final success =
        job.status == PrintJobStatus.success ||
        job.status == PrintJobStatus.pending ||
        job.status == PrintJobStatus.printing;
    return {
      'success': success,
      'job_id': job.jobId,
      'status': job.status.name,
      if (success)
        'message': job.jobId.startsWith('TEST-')
            ? 'Test print berhasil'
            : 'Struk berhasil dicetak',
      if (!success) 'error_code': job.errorCode ?? BridgeErrorCode.printFailed,
      if (!success) 'message': job.errorMessage ?? 'Cetak gagal.',
    };
  }

  Future<Map<String, Object?>> _readJson(HttpRequest request) async {
    final builder = BytesBuilder(copy: false);
    var received = 0;

    await for (final chunk in request) {
      received += chunk.length;
      if (received > BridgeConstants.maxPayloadBytes) {
        throw BridgeException.invalidPayload(
          'Payload melebihi batas ${BridgeConstants.maxPayloadBytes} bytes.',
          statusCode: 413,
        );
      }
      builder.add(chunk);
    }

    if (received == 0) {
      return const {};
    }

    final decoded = jsonDecode(utf8.decode(builder.toBytes()));
    if (decoded is! Map) {
      throw BridgeException.invalidPayload('Payload JSON wajib berupa object.');
    }

    return Map<String, Object?>.from(decoded);
  }

  void _authorize(HttpRequest request, AppConfig config) {
    final token = request.headers.value('X-Bridge-Token');
    if (token == null || token != config.bridgeToken) {
      throw BridgeException.unauthorized();
    }
  }

  bool _writeCorsHeaders(HttpRequest request, AppConfig config) {
    final origin = request.headers.value('Origin');
    final allowedOrigin = _allowedOrigin(origin, config);
    if (allowedOrigin == null) {
      return false;
    }

    request.response.headers
      ..set('Access-Control-Allow-Origin', allowedOrigin)
      ..set('Vary', 'Origin')
      ..set('Access-Control-Allow-Methods', 'GET, POST, OPTIONS')
      ..set(
        'Access-Control-Allow-Headers',
        'Content-Type, X-Bridge-Token, X-Requested-With',
      )
      ..set('Access-Control-Allow-Private-Network', 'true')
      ..set('Access-Control-Max-Age', '600');
    return true;
  }

  String? _allowedOrigin(String? origin, AppConfig config) {
    final allowList = config.allowedOriginList;
    if (allowList.isEmpty || allowList.contains('*')) {
      return '*';
    }

    if (origin != null && allowList.contains(origin)) {
      return origin;
    }

    if (origin == null) {
      return allowList.first;
    }

    return null;
  }

  bool _matches(List<String> actual, List<String> expected) {
    if (actual.length != expected.length) {
      return false;
    }

    for (var i = 0; i < actual.length; i++) {
      if (actual[i] != expected[i]) {
        return false;
      }
    }

    return true;
  }

  void _sendJson(
    HttpRequest request,
    int statusCode,
    Map<String, Object?> payload,
  ) {
    request.response.statusCode = statusCode;
    request.response.headers.contentType = ContentType.json;
    request.response.write(jsonEncode(payload));
    unawaited(request.response.close());
  }
}
