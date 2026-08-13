import 'package:flutter/material.dart';

import '../core/billing.dart';
import '../core/money.dart';
import '../data/models.dart';
import '../data/parking_service.dart';
import 'confirm_pay_page.dart';
import 'message_page.dart';

class FeePage extends StatelessWidget {
  const FeePage({super.key, required this.service, required this.outcome});

  final ParkingService service;
  final NeedPay outcome;

  String _fmt(DateTime dt) {
    two(int n) => n.toString().padLeft(2, '0');
    return '${dt.year}-${two(dt.month)}-${two(dt.day)} ${two(dt.hour)}:${two(dt.minute)}';
  }

  String _duration(DateTime entry, DateTime now) {
    final d = now.difference(entry);
    final h = d.inHours;
    final m = d.inMinutes.remainder(60);
    return '$h 小时 $m 分';
  }

  Future<void> _pay(BuildContext context) async {
    final now = service.clock.now();
    final amount = Billing.amountFen(
      entryAt: outcome.session.entryAt,
      now: now,
    );
    if (amount == 0) {
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => const MessagePage(
            title: '查询结果',
            message: '当前无需缴费',
          ),
        ),
      );
      return;
    }
    if (!context.mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ConfirmPayPage(
          service: service,
          session: outcome.session,
          amountFen: amount,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = outcome.session;
    final now = service.clock.now();
    return Scaffold(
      appBar: AppBar(title: const Text('待缴费用')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(session.lotName, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Text(session.plateNo, style: Theme.of(context).textTheme.headlineMedium),
            const SizedBox(height: 16),
            Text('入场 ${_fmt(session.entryAt)}'),
            Text('已停 ${_duration(session.entryAt, now)}'),
            const SizedBox(height: 24),
            Text(
              formatYuan(outcome.amountFen),
              style: const TextStyle(
                fontSize: 40,
                fontWeight: FontWeight.w800,
                color: Color(0xFF38BDF8),
              ),
            ),
            const Text('含 15 分钟免费'),
            const Spacer(),
            FilledButton(
              onPressed: () => _pay(context),
              child: const Text('立即缴费'),
            ),
          ],
        ),
      ),
    );
  }
}
