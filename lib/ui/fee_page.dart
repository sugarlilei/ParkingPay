import 'package:flutter/material.dart';

import '../data/models.dart';
import '../data/parking_service.dart';

class FeePage extends StatelessWidget {
  const FeePage({super.key, required this.service, required this.outcome});
  final ParkingService service;
  final NeedPay outcome;
  @override
  Widget build(BuildContext context) =>
      Scaffold(appBar: AppBar(title: Text(outcome.session.plateNo)));
}
