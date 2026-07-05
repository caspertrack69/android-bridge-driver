enum PrintJobStatus {
  pending,
  printing,
  success,
  failed;

  static PrintJobStatus fromName(String? value) {
    return PrintJobStatus.values.firstWhere(
      (status) => status.name == value,
      orElse: () => PrintJobStatus.pending,
    );
  }
}

class PrintJob {
  const PrintJob({
    required this.jobId,
    required this.source,
    required this.invoiceNo,
    required this.status,
    required this.createdAt,
    required this.attempt,
    required this.payloadJson,
    this.printedAt,
    this.errorCode,
    this.errorMessage,
  });

  final String jobId;
  final String source;
  final String invoiceNo;
  final PrintJobStatus status;
  final DateTime createdAt;
  final DateTime? printedAt;
  final int attempt;
  final String? errorCode;
  final String? errorMessage;
  final Map<String, Object?>? payloadJson;

  bool get canRetry =>
      payloadJson != null &&
      (status == PrintJobStatus.failed || status == PrintJobStatus.success);

  PrintJob copyWith({
    String? jobId,
    String? source,
    String? invoiceNo,
    PrintJobStatus? status,
    DateTime? createdAt,
    DateTime? printedAt,
    int? attempt,
    String? errorCode,
    String? errorMessage,
    Map<String, Object?>? payloadJson,
    bool clearError = false,
  }) {
    return PrintJob(
      jobId: jobId ?? this.jobId,
      source: source ?? this.source,
      invoiceNo: invoiceNo ?? this.invoiceNo,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      printedAt: printedAt ?? this.printedAt,
      attempt: attempt ?? this.attempt,
      errorCode: clearError ? null : errorCode ?? this.errorCode,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      payloadJson: payloadJson ?? this.payloadJson,
    );
  }

  Map<String, Object?> toJson({bool includePayload = true}) {
    return {
      'job_id': jobId,
      'source': source,
      'invoice_no': invoiceNo,
      'status': status.name,
      'created_at': createdAt.toIso8601String(),
      'printed_at': printedAt?.toIso8601String(),
      'attempt': attempt,
      'error_code': errorCode,
      'error_message': errorMessage,
      if (includePayload) 'payload': payloadJson,
    };
  }

  Map<String, Object?> toApiJson({String? message}) {
    final json = <String, Object?>{
      'success':
          status == PrintJobStatus.success ||
          status == PrintJobStatus.pending ||
          status == PrintJobStatus.printing,
      'job_id': jobId,
      'status': status.name,
      'created_at': createdAt.toIso8601String(),
      'printed_at': printedAt?.toIso8601String(),
      'attempt': attempt,
    };
    if (errorCode != null) {
      json['error_code'] = errorCode;
    }
    if (message != null) {
      json['message'] = message;
    }
    if (errorMessage != null) {
      json['message'] = errorMessage;
    }

    return json;
  }

  factory PrintJob.fromJson(Map<String, Object?> json) {
    return PrintJob(
      jobId: _string(json['job_id'], ''),
      source: _string(json['source'], ''),
      invoiceNo: _string(json['invoice_no'], ''),
      status: PrintJobStatus.fromName(_string(json['status'], 'pending')),
      createdAt:
          DateTime.tryParse(_string(json['created_at'], '')) ??
          DateTime.fromMillisecondsSinceEpoch(0),
      printedAt: _parseNullableDate(json['printed_at']),
      attempt: _int(json['attempt'], 0),
      errorCode: _nullableString(json['error_code']),
      errorMessage: _nullableString(json['error_message']),
      payloadJson: _map(json['payload']),
    );
  }

  static DateTime? _parseNullableDate(Object? value) {
    if (value is String && value.isNotEmpty) {
      return DateTime.tryParse(value);
    }

    return null;
  }

  static Map<String, Object?>? _map(Object? value) {
    if (value is Map) {
      return Map<String, Object?>.from(value);
    }

    return null;
  }

  static String _string(Object? value, String fallback) {
    if (value is String) {
      return value;
    }

    return value?.toString() ?? fallback;
  }

  static String? _nullableString(Object? value) {
    if (value is String && value.isNotEmpty) {
      return value;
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

    return fallback;
  }
}

class QueueSnapshot {
  const QueueSnapshot({
    required this.pending,
    required this.printing,
    required this.failed,
    required this.success,
  });

  final int pending;
  final int printing;
  final int failed;
  final int success;

  int get total => pending + printing + failed + success;

  Map<String, int> toJson() {
    return {
      'pending': pending,
      'printing': printing,
      'failed': failed,
      'success': success,
    };
  }
}
