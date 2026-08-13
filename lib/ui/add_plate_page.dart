import 'package:flutter/material.dart';

import '../data/parking_service.dart';

class AddPlatePage extends StatefulWidget {
  const AddPlatePage({super.key, required this.service});

  final ParkingService service;

  @override
  State<AddPlatePage> createState() => _AddPlatePageState();
}

class _AddPlatePageState extends State<AddPlatePage> {
  final controller = TextEditingController();
  String? error;

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    try {
      await widget.service.addPlate(controller.text);
    } on FormatException catch (e) {
      setState(() => error = e.message);
      return;
    }
    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('添加车牌')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            TextField(
              controller: controller,
              decoration: InputDecoration(
                labelText: '车牌号',
                hintText: '如 京A88888',
                errorText: error,
              ),
              textCapitalization: TextCapitalization.characters,
            ),
            const SizedBox(height: 24),
            FilledButton(onPressed: _save, child: const Text('保存')),
          ],
        ),
      ),
    );
  }
}
