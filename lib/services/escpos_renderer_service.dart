import 'dart:convert';
import 'dart:typed_data';

import '../models/app_config.dart';
import '../models/receipt_payload.dart';

class EscPosRendererService {
  Uint8List renderReceipt(ReceiptPayload payload, AppConfig config) {
    final width = _widthFor(payload.paper, config);
    final builder = _EscPosBytesBuilder();

    for (var copy = 0; copy < payload.copies; copy++) {
      builder.reset();
      builder.alignCenter();
      builder.bold(true);
      builder.textLines(_wrapOrSingle(payload.receipt.businessName, width));
      builder.bold(false);
      builder.textLines(_wrapOrSingle(payload.receipt.businessAddress, width));
      if (payload.receipt.businessPhone.isNotEmpty) {
        builder.text('Telp: ${payload.receipt.businessPhone}');
      }

      builder.alignLeft();
      builder.text(_divider(width));
      _writeLabel(builder, 'Invoice', payload.receipt.invoiceNo, width);
      _writeLabel(builder, 'Tanggal', payload.receipt.transactionDate, width);
      _writeLabel(builder, 'Kasir', payload.receipt.cashier, width);
      if (payload.receipt.customer.isNotEmpty) {
        _writeLabel(builder, 'Customer', payload.receipt.customer, width);
      }

      builder.text(_divider(width));
      for (final item in payload.receipt.items) {
        builder.textLines(_wrapOrSingle(item.name, width));
        builder.text(
          _leftRight(
            '  ${_qty(item.qty)} x ${_money(item.price)}',
            _money(item.subtotal),
            width,
          ),
        );
        if (item.discount > 0) {
          builder.text(_leftRight('  Diskon', _money(item.discount), width));
        }
      }

      builder.text(_divider(width));
      builder.text(
        _leftRight('Subtotal', _money(payload.receipt.summary.subtotal), width),
      );
      if (payload.receipt.summary.discount > 0) {
        builder.text(
          _leftRight('Diskon', _money(payload.receipt.summary.discount), width),
        );
      }
      if (payload.receipt.summary.tax > 0) {
        builder.text(
          _leftRight('Pajak', _money(payload.receipt.summary.tax), width),
        );
      }
      if (payload.receipt.summary.serviceCharge > 0) {
        builder.text(
          _leftRight(
            'Service',
            _money(payload.receipt.summary.serviceCharge),
            width,
          ),
        );
      }

      builder.text(_divider(width));
      builder.bold(true);
      builder.text(
        _leftRight('TOTAL', _money(payload.receipt.summary.grandTotal), width),
      );
      builder.bold(false);
      if (payload.receipt.payment.method.isNotEmpty) {
        builder.text(
          _leftRight('Metode', payload.receipt.payment.method, width),
        );
      }
      builder.text(
        _leftRight('Bayar', _money(payload.receipt.summary.paid), width),
      );
      builder.text(
        _leftRight('Kembali', _money(payload.receipt.summary.change), width),
      );
      if (payload.receipt.payment.status.isNotEmpty) {
        builder.text(
          _leftRight('Status', payload.receipt.payment.status, width),
        );
      }

      builder.text(_divider(width));
      if (payload.receipt.footer.isNotEmpty) {
        builder.alignCenter();
        builder.textLines(_wrapOrSingle(payload.receipt.footer, width));
        builder.alignLeft();
      }
      if (payload.receipt.qr.enabled && payload.receipt.qr.value.isNotEmpty) {
        builder.feed(1);
        builder.qr(payload.receipt.qr.value);
      }

      if (payload.openCashDrawer) {
        builder.openCashDrawer();
      }
      builder.feed(4);
      if (config.autoCut) {
        builder.cut();
      }
    }

    return builder.toBytes();
  }

  Uint8List renderTestReceipt({
    required String jobId,
    required String paper,
    required String message,
    required AppConfig config,
  }) {
    return renderReceipt(
      ReceiptPayload.test(jobId: jobId, paper: paper, message: message),
      config,
    );
  }

  int _widthFor(String paper, AppConfig config) {
    if (config.paperSize == paper && config.characterPerLine > 0) {
      return config.characterPerLine;
    }

    return paper == '58mm' ? 32 : 48;
  }

  void _writeLabel(
    _EscPosBytesBuilder builder,
    String label,
    String value,
    int width,
  ) {
    if (value.isEmpty) {
      return;
    }

    builder.text(_leftRight('$label :', value, width));
  }

  List<String> _wrapOrSingle(String text, int width) {
    if (text.trim().isEmpty) {
      return const [];
    }

    return _wrap(text.trim(), width);
  }

  List<String> _wrap(String text, int width) {
    final words = text.split(RegExp(r'\s+'));
    final lines = <String>[];
    var current = '';

    for (final word in words) {
      if (word.length > width) {
        if (current.isNotEmpty) {
          lines.add(current);
          current = '';
        }
        for (var i = 0; i < word.length; i += width) {
          lines.add(word.substring(i, (i + width).clamp(0, word.length)));
        }
        continue;
      }

      final next = current.isEmpty ? word : '$current $word';
      if (next.length > width) {
        lines.add(current);
        current = word;
      } else {
        current = next;
      }
    }

    if (current.isNotEmpty) {
      lines.add(current);
    }

    return lines;
  }

  String _leftRight(String left, String right, int width) {
    final cleanLeft = left.length > width ? left.substring(0, width) : left;
    final maxRight = width - cleanLeft.length - 1;
    final cleanRight = maxRight <= 0
        ? ''
        : right.length > maxRight
        ? right.substring(right.length - maxRight)
        : right;
    final spaces = width - cleanLeft.length - cleanRight.length;
    return '$cleanLeft${' ' * spaces}$cleanRight';
  }

  String _divider(int width) => '-' * width;

  String _money(num value) {
    final rounded = value.round().abs().toString();
    final buffer = StringBuffer();
    for (var i = 0; i < rounded.length; i++) {
      final indexFromEnd = rounded.length - i;
      buffer.write(rounded[i]);
      if (indexFromEnd > 1 && indexFromEnd % 3 == 1) {
        buffer.write('.');
      }
    }

    final formatted = buffer.toString();
    return value < 0 ? '-$formatted' : formatted;
  }

  String _qty(num value) {
    if (value == value.roundToDouble()) {
      return value.toInt().toString();
    }

    return value.toString();
  }
}

class _EscPosBytesBuilder {
  final BytesBuilder _bytes = BytesBuilder(copy: false);

  Uint8List toBytes() => _bytes.toBytes();

  void reset() => _bytes.add(const [0x1b, 0x40]);

  void alignLeft() => _bytes.add(const [0x1b, 0x61, 0x00]);

  void alignCenter() => _bytes.add(const [0x1b, 0x61, 0x01]);

  void bold(bool enabled) => _bytes.add([0x1b, 0x45, enabled ? 0x01 : 0x00]);

  void textLines(List<String> lines) {
    for (final line in lines) {
      text(line);
    }
  }

  void text(String value) {
    final sanitized = value.runes
        .map<int>((rune) => rune >= 32 && rune <= 126 ? rune : 63)
        .toList(growable: false);
    _bytes.add(ascii.encode(String.fromCharCodes(sanitized)));
    _bytes.add(const [0x0a]);
  }

  void feed(int lines) {
    for (var i = 0; i < lines; i++) {
      _bytes.add(const [0x0a]);
    }
  }

  void cut() => _bytes.add(const [0x1d, 0x56, 0x42, 0x00]);

  void openCashDrawer() => _bytes.add(const [0x1b, 0x70, 0x00, 0x19, 0xfa]);

  void qr(String value) {
    final data = ascii.encode(
      String.fromCharCodes(value.runes.map((rune) => rune <= 126 ? rune : 63)),
    );
    _bytes.add(const [0x1d, 0x28, 0x6b, 0x04, 0x00, 0x31, 0x41, 0x32, 0x00]);
    _bytes.add(const [0x1d, 0x28, 0x6b, 0x03, 0x00, 0x31, 0x43, 0x05]);
    _bytes.add(const [0x1d, 0x28, 0x6b, 0x03, 0x00, 0x31, 0x45, 0x31]);
    final storeLength = data.length + 3;
    _bytes.add([
      0x1d,
      0x28,
      0x6b,
      storeLength & 0xff,
      (storeLength >> 8) & 0xff,
      0x31,
      0x50,
      0x30,
    ]);
    _bytes.add(data);
    _bytes.add(const [0x1d, 0x28, 0x6b, 0x03, 0x00, 0x31, 0x51, 0x30]);
  }
}
