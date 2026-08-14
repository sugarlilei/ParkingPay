import 'package:flutter/material.dart';

import '../core/qr_target.dart';
import '../data/parking_service.dart';

class BindLotPage extends StatefulWidget {
  const BindLotPage({
    super.key,
    required this.service,
    required this.qrRaw,
  });

  final ParkingService service;
  final String qrRaw;

  @override
  State<BindLotPage> createState() => _BindLotPageState();
}

class _BindLotPageState extends State<BindLotPage> {
  final controller = TextEditingController();
  String? error;
  bool saving = false;

  late final QrTarget target;

  @override
  void initState() {
    super.initState();
    target = parseQr(widget.qrRaw);
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      saving = true;
      error = null;
    });
    try {
      await widget.service.bindLot(name: controller.text, qrRaw: widget.qrRaw);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on FormatException catch (e) {
      setState(() {
        error = e.message;
        saving = false;
      });
    } catch (e) {
      setState(() {
        error = '保存失败：$e';
        saving = false;
      });
    }
  }

  void _useName(String name) {
    controller.text = name;
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('绑定停车场')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('识别结果：${target.channelLabel}'),
            const SizedBox(height: 8),
            Text(
              target.uri?.toString() ?? target.raw,
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Color(0xFF94A3B8)),
            ),
            const SizedBox(height: 20),
            TextField(
              controller: controller,
              decoration: InputDecoration(
                labelText: '停车场名称',
                hintText: '例如 公司 / 小区 / 万达',
                errorText: error,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: [
                ActionChip(label: const Text('公司'), onPressed: () => _useName('公司')),
                ActionChip(label: const Text('小区'), onPressed: () => _useName('小区')),
                ActionChip(label: const Text('商场'), onPressed: () => _useName('商场')),
              ],
            ),
            const Spacer(),
            FilledButton(
              onPressed: saving ? null : _save,
              child: Text(saving ? '保存中...' : '保存，下次直接缴费'),
            ),
          ],
        ),
      ),
    );
  }
}
