import 'dart:convert';

import 'package:bridge/models/app_config.dart';
import 'package:bridge/models/receipt_payload.dart';
import 'package:bridge/services/escpos_renderer_service.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_payloads.dart';

void main() {
  test(
    'renders receipt payload into ESC/POS bytes with totals and cut command',
    () {
      final renderer = EscPosRendererService();
      final payload = ReceiptPayload.fromJson(receiptPayload());
      final bytes = renderer.renderReceipt(
        payload,
        AppConfig.defaults(token: 'TOKEN'),
      );
      final printable = ascii.decode(
        bytes.where((byte) => byte == 10 || byte >= 32 && byte <= 126).toList(),
        allowInvalid: true,
      );

      expect(bytes.take(2), [0x1b, 0x40]);
      expect(printable, contains('Nama Toko'));
      expect(printable, contains('INV-20260705-0001'));
      expect(printable, contains('TOTAL'));
      expect(printable, contains('35.000'));
      expect(bytes, containsAllInOrder([0x1d, 0x56, 0x42, 0x00]));
    },
  );
}
