import 'package:flutter/material.dart';

class PasteQrPage extends StatefulWidget {
  const PasteQrPage({super.key});

  @override
  State<PasteQrPage> createState() => _PasteQrPageState();
}

class _PasteQrPageState extends State<PasteQrPage> {
  final controller = TextEditingController();
  String? error;

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  void _ok() {
    final text = controller.text.trim();
    if (text.isEmpty) {
      setState(() => error = '请粘贴出场码里的链接或内容');
      return;
    }
    Navigator.of(context).pop(text);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('粘贴出场码')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              '如果扫码失败：用微信扫一次出场码，把打开的页面链接复制过来；或把二维码内容粘贴到这里。',
            ),
            const SizedBox(height: 16),
            TextField(
              controller: controller,
              minLines: 3,
              maxLines: 6,
              decoration: InputDecoration(
                hintText: 'https://...',
                errorText: error,
              ),
            ),
            const Spacer(),
            FilledButton(onPressed: _ok, child: const Text('下一步')),
          ],
        ),
      ),
    );
  }
}
