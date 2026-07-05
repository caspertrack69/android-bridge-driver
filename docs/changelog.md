# Changelog

## 2026-07-05

### Added

- Implemented AndroidBridgeDriver Flutter MVP for Android tablet POS direct print.
- Added local HTTP server on `127.0.0.1` with default port `9210`, CORS preflight, private-network header, token authentication, payload size limit, and API endpoints:
  - `GET /status`
  - `GET /printers`
  - `POST /printer/select`
  - `POST /print/test`
  - `POST /print/receipt`
  - `GET /jobs/{job_id}`
  - `POST /jobs/{job_id}/retry`
- Added JSON receipt validation, required `job_id`, supported paper sizes `58mm` and `80mm`, copy limit, and clear error-code responses.
- Added ESC/POS receipt renderer for header, transaction metadata, items, subtotal, discount, tax, service charge, grand total, payment, footer, QR command, cut paper, and cash drawer command.
- Added print queue and persisted job log with statuses `pending`, `printing`, `success`, and `failed`.
- Added idempotency guard to prevent duplicate printing for the same successful, pending, or printing `job_id`; reprint requires retry or `force_reprint`.
- Added local JSON persistence for app configuration and print jobs.
- Added native Android Bluetooth Classic/SPP implementation through Flutter `MethodChannel`.
- Added Bluetooth permission request, paired-device listing, RFCOMM SPP connection, raw byte writing, disconnect, and timeout handling.
- Added foreground notification service for bridge runtime while the app is active.
- Added Flutter UI for dashboard, printer setup, configuration, and print logs.
- Added configuration for device name, token, port, allowed origins, default printer, paper size, character width, auto cut, auto reconnect, start-on-open, foreground notification, and start-on-boot preference.
- Added tests for ESC/POS rendering, queue idempotency, HTTP token/CORS/status/print flow, and widget smoke coverage.

### Changed

- Replaced the default Flutter counter template with the AndroidBridgeDriver app.
- Updated Android app label to `AndroidBridgeDriver`.
- Added Android permissions for local HTTP, Bluetooth Classic/SPP, Android 12+ Bluetooth runtime access, notifications, and foreground service.

### Notes

- Hardware Bluetooth printing still requires validation on a real Android tablet and ESC/POS Bluetooth printer.
- `Start on boot` is stored as a configuration preference for roadmap continuity; boot receiver startup is not enabled in this MVP because the Dart HTTP server must be started from the Flutter runtime.
