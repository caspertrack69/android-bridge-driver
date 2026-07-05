# AndroidBridgeDriver

Flutter Android app that exposes a local POS print bridge at `127.0.0.1`.

The app receives receipt JSON from a hosted web POS, validates the local bridge token, converts the receipt to ESC/POS bytes, and sends it to a paired Bluetooth Classic/SPP thermal printer.

## Quick Start

```powershell
flutter pub get
flutter test
flutter build apk --debug
```

Install `build/app/outputs/flutter-apk/app-debug.apk` on an Android tablet, pair the printer in Android Bluetooth settings, open AndroidBridgeDriver, grant Bluetooth permission, select the printer, then run Test Print.

## Docs

- [Implementation notes](docs/android-bridge-driver.md)
- [Changelog](docs/changelog.md)
- [Original brief](docs/brieft.md)
