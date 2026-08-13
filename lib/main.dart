import 'package:flutter/material.dart';

import 'app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final service = await createService();
  runApp(ParkingPayApp(service: service));
}
