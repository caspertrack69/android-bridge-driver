import 'bridge_error_code.dart';

class BridgeException implements Exception {
  const BridgeException(this.errorCode, this.message, {this.statusCode = 400});

  final String errorCode;
  final String message;
  final int statusCode;

  Map<String, Object?> toJson({String? jobId, String? status}) {
    final json = <String, Object?>{
      'success': false,
      'error_code': errorCode,
      'message': message,
    };
    if (jobId != null) {
      json['job_id'] = jobId;
    }
    if (status != null) {
      json['status'] = status;
    }

    return json;
  }

  @override
  String toString() => '$errorCode: $message';

  static BridgeException unauthorized() {
    return const BridgeException(
      BridgeErrorCode.unauthorized,
      'Token bridge tidak valid.',
      statusCode: 401,
    );
  }

  static BridgeException invalidPayload(
    String message, {
    int statusCode = 400,
  }) {
    return BridgeException(
      BridgeErrorCode.invalidPayload,
      message,
      statusCode: statusCode,
    );
  }
}
