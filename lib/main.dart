import 'package:flutter/material.dart';

import 'app.dart';
import 'controllers/bridge_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(AndroidBridgeApp(controller: createDefaultBridgeController()));
}
