import 'package:flutter/material.dart';
import '../data/parking_service.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key, required this.service});
  final ParkingService service;
  @override
  Widget build(BuildContext context) {
    return const Scaffold(body: Center(child: Text('ParkingPay')));
  }
}
