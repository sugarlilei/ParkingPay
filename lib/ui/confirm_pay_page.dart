import 'package:flutter/material.dart';

import '../core/money.dart';
import '../data/models.dart';
import '../data/parking_service.dart';
import 'voucher_page.dart';

class ConfirmPayPage extends StatefulWidget {
  const ConfirmPayPage({
    super.key,
    required this.service,
    required this.session,
    required this.amountFen,
  });

  final ParkingService service;
  final ParkingSession session;
  final int amountFen;

  @override
  State<ConfirmPayPage> createState() => _ConfirmPayPageState();
}

class _ConfirmPayPageState extends State<ConfirmPayPage> {
  bool paying = false;

  Future<void> _confirm() async {
    if (paying) return;
    setState(() => paying = true);
    final voucher = await widget.service.pay(widget.session.id);
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (_) => VoucherPage(session: voucher.session),
      ),
      (route) => route.isFirst,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('确认支付')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              formatYuan(widget.amountFen),
              style: const TextStyle(fontSize: 36, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 16),
            const ListTile(
              title: Text('演示钱包'),
              subtitle: Text('余额充足'),
            ),
            const Text('本地模拟支付，不扣真钱'),
            const Spacer(),
            FilledButton(
              onPressed: paying ? null : _confirm,
              child: Text(paying ? '支付中...' : '确认支付'),
            ),
          ],
        ),
      ),
    );
  }
}
