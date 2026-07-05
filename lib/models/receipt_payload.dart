import '../core/errors/bridge_error_code.dart';
import '../core/errors/bridge_exception.dart';

class ReceiptPayload {
  const ReceiptPayload({
    required this.jobId,
    required this.source,
    required this.paper,
    required this.copies,
    required this.forceReprint,
    required this.openCashDrawer,
    required this.receipt,
    required this.originalJson,
  });

  final String jobId;
  final String source;
  final String paper;
  final int copies;
  final bool forceReprint;
  final bool openCashDrawer;
  final ReceiptData receipt;
  final Map<String, Object?> originalJson;

  factory ReceiptPayload.fromJson(Map<String, Object?> json) {
    final jobId = _requiredString(json['job_id'], 'job_id');
    final paper = _string(json['paper'], '80mm');
    if (paper != '58mm' && paper != '80mm') {
      throw const BridgeException(
        BridgeErrorCode.unsupportedPaperSize,
        'Ukuran kertas hanya mendukung 58mm atau 80mm.',
      );
    }

    final receiptValue = json['receipt'];
    if (receiptValue is! Map) {
      throw BridgeException.invalidPayload(
        'Field receipt wajib berupa object.',
      );
    }

    final copies = _int(json['copies'], 1);
    if (copies < 1 || copies > 3) {
      throw BridgeException.invalidPayload(
        'Field copies harus bernilai 1 sampai 3.',
      );
    }

    return ReceiptPayload(
      jobId: jobId,
      source: _string(json['source'], 'web-pos'),
      paper: paper,
      copies: copies,
      forceReprint: _bool(json['force_reprint'], false),
      openCashDrawer: _bool(json['open_cash_drawer'], false),
      receipt: ReceiptData.fromJson(Map<String, Object?>.from(receiptValue)),
      originalJson: Map<String, Object?>.from(json),
    );
  }

  factory ReceiptPayload.test({
    required String jobId,
    required String paper,
    required String message,
  }) {
    final json = <String, Object?>{
      'job_id': jobId,
      'source': 'android-bridge-driver',
      'paper': paper,
      'copies': 1,
      'receipt': {
        'business_name': 'AndroidBridgeDriver',
        'business_address': 'Local POS Print Bridge',
        'business_phone': '',
        'invoice_no': jobId,
        'transaction_date': DateTime.now().toIso8601String(),
        'cashier': 'Setup',
        'customer': '',
        'items': [
          {'name': message, 'qty': 1, 'price': 0, 'discount': 0, 'subtotal': 0},
        ],
        'summary': {
          'subtotal': 0,
          'discount': 0,
          'tax': 0,
          'service_charge': 0,
          'grand_total': 0,
          'paid': 0,
          'change': 0,
        },
        'payment': {'method': 'Test', 'status': 'Ready'},
        'footer': 'Test print berhasil jika teks ini keluar',
      },
    };

    return ReceiptPayload.fromJson(json);
  }

  static String _requiredString(Object? value, String field) {
    final result = _string(value, '');
    if (result.isEmpty) {
      throw BridgeException.invalidPayload('Field $field wajib diisi.');
    }

    return result;
  }

  static String _string(Object? value, String fallback) {
    if (value is String) {
      return value.trim();
    }

    if (value != null) {
      return value.toString();
    }

    return fallback;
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
      return value.toLowerCase() == 'true';
    }

    return fallback;
  }
}

class ReceiptData {
  const ReceiptData({
    required this.businessName,
    required this.businessAddress,
    required this.businessPhone,
    required this.invoiceNo,
    required this.transactionDate,
    required this.cashier,
    required this.customer,
    required this.items,
    required this.summary,
    required this.payment,
    required this.footer,
    required this.qr,
  });

  final String businessName;
  final String businessAddress;
  final String businessPhone;
  final String invoiceNo;
  final String transactionDate;
  final String cashier;
  final String customer;
  final List<ReceiptItem> items;
  final ReceiptSummary summary;
  final ReceiptPayment payment;
  final String footer;
  final ReceiptQr qr;

  factory ReceiptData.fromJson(Map<String, Object?> json) {
    final itemsValue = json['items'];
    if (itemsValue is! List || itemsValue.isEmpty) {
      throw BridgeException.invalidPayload(
        'Field receipt.items wajib berisi item.',
      );
    }

    return ReceiptData(
      businessName: ReceiptPayload._string(json['business_name'], ''),
      businessAddress: ReceiptPayload._string(json['business_address'], ''),
      businessPhone: ReceiptPayload._string(json['business_phone'], ''),
      invoiceNo: ReceiptPayload._string(json['invoice_no'], ''),
      transactionDate: ReceiptPayload._string(json['transaction_date'], ''),
      cashier: ReceiptPayload._string(json['cashier'], ''),
      customer: ReceiptPayload._string(json['customer'], ''),
      items: itemsValue
          .whereType<Map>()
          .map((item) => ReceiptItem.fromJson(Map<String, Object?>.from(item)))
          .toList(growable: false),
      summary: ReceiptSummary.fromJson(
        Map<String, Object?>.from((json['summary'] as Map?) ?? const {}),
      ),
      payment: ReceiptPayment.fromJson(
        Map<String, Object?>.from((json['payment'] as Map?) ?? const {}),
      ),
      footer: ReceiptPayload._string(json['footer'], ''),
      qr: ReceiptQr.fromJson(
        Map<String, Object?>.from((json['qr'] as Map?) ?? const {}),
      ),
    );
  }
}

class ReceiptItem {
  const ReceiptItem({
    required this.name,
    required this.qty,
    required this.price,
    required this.discount,
    required this.subtotal,
  });

  final String name;
  final num qty;
  final num price;
  final num discount;
  final num subtotal;

  factory ReceiptItem.fromJson(Map<String, Object?> json) {
    return ReceiptItem(
      name: ReceiptPayload._requiredString(
        json['name'],
        'receipt.items[].name',
      ),
      qty: _number(json['qty']),
      price: _number(json['price']),
      discount: _number(json['discount']),
      subtotal: _number(json['subtotal']),
    );
  }

  static num _number(Object? value) {
    if (value is num) {
      return value;
    }

    if (value is String) {
      return num.tryParse(value) ?? 0;
    }

    return 0;
  }
}

class ReceiptSummary {
  const ReceiptSummary({
    required this.subtotal,
    required this.discount,
    required this.tax,
    required this.serviceCharge,
    required this.grandTotal,
    required this.paid,
    required this.change,
  });

  final num subtotal;
  final num discount;
  final num tax;
  final num serviceCharge;
  final num grandTotal;
  final num paid;
  final num change;

  factory ReceiptSummary.fromJson(Map<String, Object?> json) {
    return ReceiptSummary(
      subtotal: ReceiptItem._number(json['subtotal']),
      discount: ReceiptItem._number(json['discount']),
      tax: ReceiptItem._number(json['tax']),
      serviceCharge: ReceiptItem._number(json['service_charge']),
      grandTotal: ReceiptItem._number(json['grand_total']),
      paid: ReceiptItem._number(json['paid']),
      change: ReceiptItem._number(json['change']),
    );
  }
}

class ReceiptPayment {
  const ReceiptPayment({required this.method, required this.status});

  final String method;
  final String status;

  factory ReceiptPayment.fromJson(Map<String, Object?> json) {
    return ReceiptPayment(
      method: ReceiptPayload._string(json['method'], ''),
      status: ReceiptPayload._string(json['status'], ''),
    );
  }
}

class ReceiptQr {
  const ReceiptQr({required this.enabled, required this.value});

  final bool enabled;
  final String value;

  factory ReceiptQr.fromJson(Map<String, Object?> json) {
    return ReceiptQr(
      enabled: ReceiptPayload._bool(json['enabled'], false),
      value: ReceiptPayload._string(json['value'], ''),
    );
  }
}
