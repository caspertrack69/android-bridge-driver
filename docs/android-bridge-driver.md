# AndroidBridgeDriver Developer Notes

## Install And Build

1. Run `flutter pub get`.
2. Build a debug APK with `flutter build apk --debug`.
3. Install `build/app/outputs/flutter-apk/app-debug.apk` on the Android tablet.
4. Pair the Bluetooth thermal printer from Android system settings.
5. Open AndroidBridgeDriver, grant Bluetooth permission, scan paired printers, select the printer, then run Test Print.

Release build:

```powershell
flutter build apk --release
```

The current Gradle config still signs release with the debug signing config, matching the generated Flutter template. Replace it with a real keystore before production distribution.

## Local API

Default base URL:

```text
http://127.0.0.1:9210
```

Every non-OPTIONS request must include:

```http
X-Bridge-Token: LOCAL_DEVICE_TOKEN
Content-Type: application/json
```

Implemented endpoints:

```text
GET  /status
GET  /printers
POST /printer/select
POST /print/test
POST /print/receipt
GET  /jobs/{job_id}
POST /jobs/{job_id}/retry
```

The server binds only to `127.0.0.1` by default. It does not expose a LAN listener.

## Receipt Payload

```json
{
  "job_id": "INV-20260705-0001",
  "source": "web-pos",
  "paper": "80mm",
  "copies": 1,
  "force_reprint": false,
  "receipt": {
    "business_name": "Nama Toko",
    "business_address": "Alamat toko",
    "business_phone": "08123456789",
    "invoice_no": "INV-20260705-0001",
    "transaction_date": "2026-07-05 15:30:00",
    "cashier": "Admin",
    "customer": "Walk-in Customer",
    "items": [
      {
        "name": "Produk A",
        "qty": 2,
        "price": 10000,
        "discount": 0,
        "subtotal": 20000
      }
    ],
    "summary": {
      "subtotal": 20000,
      "discount": 0,
      "tax": 0,
      "service_charge": 0,
      "grand_total": 20000,
      "paid": 50000,
      "change": 30000
    },
    "payment": {
      "method": "Cash",
      "status": "Paid"
    },
    "footer": "Terima kasih atas kunjungan Anda",
    "qr": {
      "enabled": true,
      "value": "https://domain-pos.com/receipt/INV-20260705-0001"
    }
  }
}
```

## POS JavaScript Example

```javascript
const AndroidBridgeDriver = {
  baseUrl: 'http://127.0.0.1:9210',
  token: 'LOCAL_DEVICE_TOKEN',

  async status() {
    const response = await fetch(`${this.baseUrl}/status`, {
      method: 'GET',
      headers: {
        'X-Bridge-Token': this.token
      }
    });

    return response.json();
  },

  async printReceipt(payload) {
    const response = await fetch(`${this.baseUrl}/print/receipt`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        'X-Bridge-Token': this.token
      },
      body: JSON.stringify(payload)
    });

    const result = await response.json();
    if (!result.success) {
      throw new Error(result.message || 'Gagal mencetak struk');
    }

    return result;
  },

  async testPrint() {
    const response = await fetch(`${this.baseUrl}/print/test`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        'X-Bridge-Token': this.token
      },
      body: JSON.stringify({
        paper: '80mm',
        message: 'Test print from POS Web'
      })
    });

    return response.json();
  }
};
```

## Testing Checklist

- Install APK on Android tablet.
- Pair printer through Android Bluetooth settings.
- Grant Bluetooth permission in AndroidBridgeDriver.
- Scan paired printers.
- Select default printer.
- Run Test Print from the app.
- Open hosted POS in Chrome Android.
- Run POS Test Connection against `http://127.0.0.1:9210/status`.
- Run POS Test Print.
- Print 58mm receipt.
- Print 80mm receipt.
- Print long item names.
- Print many items.
- Print receipt with discount, tax, and service charge.
- Print receipt with QR enabled.
- Send duplicate `job_id` and verify no second print.
- Retry a job from the app log.
- Test wrong token, missing `job_id`, unsupported paper, printer off, Bluetooth off, and rapid repeated print clicks.

## Troubleshooting

- `UNAUTHORIZED`: token in POS does not match the token shown in app configuration.
- `PRINTER_NOT_SELECTED`: choose a paired printer in Printer Setup.
- `PRINTER_DISCONNECTED`: turn on printer, verify Android pairing, and run Scan Paired again.
- `PRINTER_CONNECT_TIMEOUT`: printer is out of range, busy, paired to another device, or not accepting SPP.
- `PRINT_TIMEOUT`: printer accepted connection but did not finish the write in time.
- Browser CORS/preflight fails: check Allowed origin. Use `*` for development and exact hosted POS origins for production.
- HTTPS POS cannot call localhost in a specific browser: use browser fallback print or a future WebView/custom URI mode.

## Printer Compatibility Notes

Primary target:

- Bluetooth Classic/SPP ESC/POS thermal printers.
- 58mm printers with 32 chars per line.
- 80mm printers with 48 chars per line.

Known limits:

- BLE-only printers are not implemented in this MVP.
- USB OTG and LAN port 9100 printers are roadmap items.
- Logo/image printing is not implemented yet.
- QR commands use common ESC/POS sequences; some low-cost firmware may require profile-specific tuning.
