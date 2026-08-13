import 'package:flutter/material.dart';

import '../data/models.dart';

class VoucherPage extends StatelessWidget {
  const VoucherPage({super.key, required this.session});

  final ParkingSession session;

  String _fmt(DateTime? dt) {
    if (dt == null) return '--';
    two(int n) => n.toString().padLeft(2, '0');
    return '${dt.year}-${two(dt.month)}-${two(dt.day)} ${two(dt.hour)}:${two(dt.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('出场凭证')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Icon(Icons.check_circle, size: 64, color: Color(0xFF38BDF8)),
            const SizedBox(height: 12),
            const Text(
              '缴费成功',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 16),
            const Text(
              '请在 15 分钟内离场，超时将重新计费',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF1E293B),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  Text(session.plateNo, style: const TextStyle(fontSize: 20)),
                  const SizedBox(height: 8),
                  Text('有效至 ${_fmt(session.exitDeadlineAt)}'),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
