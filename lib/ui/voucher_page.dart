import 'package:flutter/material.dart';

import '../data/models.dart';

class VoucherPage extends StatelessWidget {
  const VoucherPage({super.key, required this.session});
  final ParkingSession session;
  @override
  Widget build(BuildContext context) =>
      Scaffold(appBar: AppBar(title: const Text('出场凭证')));
}
