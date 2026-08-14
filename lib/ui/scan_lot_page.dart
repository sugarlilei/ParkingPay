import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:permission_handler/permission_handler.dart';

import '../core/barcode_value.dart';

class ScanLotPage extends StatefulWidget {
  const ScanLotPage({super.key});

  @override
  State<ScanLotPage> createState() => _ScanLotPageState();
}

class _ScanLotPageState extends State<ScanLotPage> {
  PermissionStatus? cameraStatus;
  bool handled = false;
  String? hint;

  @override
  void initState() {
    super.initState();
    _askCamera();
  }

  Future<void> _askCamera() async {
    final status = await Permission.camera.request();
    if (!mounted) return;
    setState(() => cameraStatus = status);
  }

  void _onDetect(BarcodeCapture capture) {
    if (handled) return;
    final value = extractFirstBarcode(capture.barcodes);
    if (value == null) return;
    handled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Navigator.of(context).pop(value);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(title: const Text('扫描出场码')),
      body: _body(),
    );
  }

  Widget _body() {
    if (cameraStatus == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (!cameraStatus!.isGranted) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text('需要相机权限才能扫出场码'),
            const SizedBox(height: 16),
            FilledButton(onPressed: _askCamera, child: const Text('授予相机权限')),
            const SizedBox(height: 8),
            TextButton(
              onPressed: openAppSettings,
              child: const Text('去系统设置打开相机'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, ''),
              child: const Text('改用粘贴链接'),
            ),
          ],
        ),
      );
    }

    return Stack(
      children: [
        MobileScanner(
          onDetect: _onDetect,
          errorBuilder: (context, error, child) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  '相机打不开：${error.errorCode.name}\n请关掉其他占用相机的应用后再试。',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          },
        ),
        Align(
          alignment: Alignment.bottomCenter,
          child: Container(
            width: double.infinity,
            color: const Color(0xCC0F172A),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  '把出场缴费二维码放进框内，保持稳定一两秒',
                  textAlign: TextAlign.center,
                ),
                if (hint != null) Text(hint!, textAlign: TextAlign.center),
                TextButton(
                  onPressed: () => Navigator.pop(context, ''),
                  child: const Text('扫不到？改用粘贴链接'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
