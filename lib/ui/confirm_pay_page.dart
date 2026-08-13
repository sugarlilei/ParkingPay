import 'package:flutter/material.dart';

import '../data/models.dart';
import '../data/parking_service.dart';

class ConfirmPayPage extends StatelessWidget {
  const ConfirmPayPage({super.key, required this.service, required this.session});
  final ParkingService service;
  final ParkingSession session;
  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
