import 'package:flutter/material.dart';

import '../data/models.dart';
import '../data/parking_service.dart';
import 'add_plate_page.dart';
import 'fee_page.dart';
import 'message_page.dart';
import 'voucher_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.service});

  final ParkingService service;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  List<PlateRecord> plates = [];
  String? selected;
  String? error;
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    final list = await widget.service.plates.list();
    setState(() {
      plates = list;
      selected = list.isEmpty ? null : list.first.plateNo;
      loading = false;
    });
  }

  Future<void> _query() async {
    if (selected == null) {
      setState(() => error = '请先选择或添加车牌');
      return;
    }
    setState(() => error = null);
    try {
      final outcome = await widget.service.query(selected!);
      if (!mounted) return;
      switch (outcome) {
        case NotInLot():
          await Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => const MessagePage(
                title: '查询结果',
                message: '未查询到在场记录',
              ),
            ),
          );
        case NoPaymentNeeded():
          await Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => const MessagePage(
                title: '查询结果',
                message: '当前无需缴费',
              ),
            ),
          );
        case NeedPay():
          await Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => FeePage(service: widget.service, outcome: outcome),
            ),
          );
        case ShowVoucher():
          await Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => VoucherPage(session: outcome.session),
            ),
          );
      }
      await _reload();
    } on FormatException catch (e) {
      setState(() => error = e.message);
    }
  }

  Future<void> _addPlate() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AddPlatePage(service: widget.service),
      ),
    );
    await _reload();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('ParkingPay')),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('选择车牌缴费', style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 12),
                  if (plates.isEmpty)
                    const Text('还没有车牌，先添加一辆'),
                  ...plates.map((p) {
                    final active = p.plateNo == selected;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Material(
                        color: active
                            ? const Color(0xFF334155)
                            : const Color(0xFF1E293B),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: BorderSide(
                            color: active
                                ? const Color(0xFF38BDF8)
                                : Colors.transparent,
                          ),
                        ),
                        child: ListTile(
                          title: Text(p.plateNo),
                          onTap: () => setState(() => selected = p.plateNo),
                        ),
                      ),
                    );
                  }),
                  TextButton(onPressed: _addPlate, child: const Text('+ 添加车牌')),
                  if (error != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        error!,
                        style: const TextStyle(color: Color(0xFFF87171)),
                      ),
                    ),
                  const Spacer(),
                  FilledButton(onPressed: _query, child: const Text('查询待缴费用')),
                ],
              ),
            ),
    );
  }
}
