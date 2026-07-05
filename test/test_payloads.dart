Map<String, Object?> receiptPayload({
  String jobId = 'INV-20260705-0001',
  bool forceReprint = false,
  String paper = '80mm',
}) {
  return {
    'job_id': jobId,
    'source': 'web-pos',
    'paper': paper,
    'copies': 1,
    'force_reprint': forceReprint,
    'receipt': {
      'business_name': 'Nama Toko',
      'business_address': 'Alamat toko',
      'business_phone': '08123456789',
      'invoice_no': jobId,
      'transaction_date': '2026-07-05 15:30:00',
      'cashier': 'Admin',
      'customer': 'Walk-in Customer',
      'items': [
        {
          'name': 'Produk A',
          'qty': 2,
          'price': 10000,
          'discount': 0,
          'subtotal': 20000,
        },
        {
          'name': 'Produk B',
          'qty': 1,
          'price': 15000,
          'discount': 0,
          'subtotal': 15000,
        },
      ],
      'summary': {
        'subtotal': 35000,
        'discount': 0,
        'tax': 0,
        'service_charge': 0,
        'grand_total': 35000,
        'paid': 50000,
        'change': 15000,
      },
      'payment': {'method': 'Cash', 'status': 'Paid'},
      'footer': 'Terima kasih atas kunjungan Anda',
      'qr': {'enabled': true, 'value': 'https://domain-pos.com/receipt/$jobId'},
    },
  };
}
