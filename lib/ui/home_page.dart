import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';

import '../core/image_qr.dart';
import '../core/qr_target.dart';
import '../data/models.dart';
import '../data/parking_service.dart';
import 'add_plate_page.dart';
import 'bind_lot_page.dart';
import 'paste_qr_page.dart';
import 'pay_launcher.dart';
import 'scan_lot_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.service});

  final ParkingService service;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  List<PlateRecord> plates = [];
  List<ParkingLot> lots = [];
  String? selected;
  int? selectedLotId;
  String? error;
  String? hint;
  bool loading = true;
  bool paying = false;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    final plateList = await widget.service.plates.list();
    final lotList = await widget.service.lots.list();
    setState(() {
      plates = plateList;
      lots = lotList;
      if (selected == null || plateList.every((p) => p.plateNo != selected)) {
        selected = plateList
            .cast<PlateRecord?>()
            .firstWhere((p) => p!.isDefault, orElse: () => null)
            ?.plateNo ??
            (plateList.isEmpty ? null : plateList.first.plateNo);
      }
      if (selectedLotId == null || lots.every((l) => l.id != selectedLotId)) {
        selectedLotId = lots
            .cast<ParkingLot?>()
            .firstWhere((l) => l!.isDefault, orElse: () => null)
            ?.id ??
            (lots.isEmpty ? null : lots.first.id);
      }
      loading = false;
    });
  }

  Future<void> _addPlate() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AddPlatePage(service: widget.service),
      ),
    );
    await _reload();
  }

  Future<void> _bindFromScan() async {
    try {
      final raw = await Navigator.of(context).push<String>(
        MaterialPageRoute(builder: (_) => const ScanLotPage()),
      );
      if (!mounted) return;
      if (raw == null) return;
      if (raw.isEmpty) {
        await _bindFromPaste();
        return;
      }
      await _openBind(raw);
    } catch (e) {
      if (!mounted) return;
      setState(() => error = '扫码失败：$e');
    }
  }

  Future<void> _bindFromAlbum() async {
    try {
      final photos = await Permission.photos.request();
      if (!photos.isGranted && !photos.isLimited) {
        await Permission.storage.request();
      }
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 2000,
        maxHeight: 2000,
        imageQuality: 95,
      );
      if (picked == null) return;
      if (!mounted) return;
      showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => const Center(child: CircularProgressIndicator()),
      );
      final value = await decodeQrFromFile(picked.path);
      if (mounted) Navigator.of(context).pop();
      if (value == null || value.isEmpty) {
        setState(() => error = '照片里没有识别到二维码。请拍清楚整个码，或改用「粘贴出场码链接」。');
        return;
      }
      await _openBind(value);
    } catch (e) {
      if (!mounted) return;
      setState(() => error = '相册识码失败：$e');
    }
  }

  Future<void> _bindFromPaste() async {
    final raw = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const PasteQrPage()),
    );
    if (!mounted || raw == null || raw.isEmpty) return;
    await _openBind(raw);
  }

  Future<void> _openBind(String qrRaw) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => BindLotPage(service: widget.service, qrRaw: qrRaw),
      ),
    );
    await _reload();
  }

  Future<void> _showBindSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF1E293B),
      builder: (ctx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.qr_code_scanner),
                title: const Text('扫出场码'),
                subtitle: const Text('第一次到这个停车场时扫出口缴费码'),
                onTap: () {
                  Navigator.pop(ctx);
                  _bindFromScan();
                },
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_outlined),
                title: const Text('从相册选码'),
                subtitle: const Text('用以前拍下来的出场码照片'),
                onTap: () {
                  Navigator.pop(ctx);
                  _bindFromAlbum();
                },
              ),
              ListTile(
                leading: const Icon(Icons.link),
                title: const Text('粘贴出场码链接'),
                subtitle: const Text('扫码失败时用这个，把微信打开的缴费页链接贴进来'),
                onTap: () {
                  Navigator.pop(ctx);
                  _bindFromPaste();
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _confirmAndPay(ParkingLot lot, PayChannel via) async {
    if (selected == null) {
      setState(() {
        error = '请先选择或添加车牌';
        hint = null;
      });
      return;
    }
    final channelLabel = via == PayChannel.alipay ? '支付宝' : '微信';
    final ok = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: const Color(0xFF1E293B),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('确认缴费', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 4),
                const Text(
                  '车牌和停车场分开带上，互不覆盖。',
                  style: TextStyle(color: Color(0xFF94A3B8)),
                ),
                const SizedBox(height: 14),
                _kvRow('车牌', selected!),
                const SizedBox(height: 8),
                _kvRow('停车场', lot.name),
                const SizedBox(height: 8),
                _kvRow('打开', channelLabel),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        child: const Text('取消'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FilledButton(
                        onPressed: () => Navigator.pop(ctx, true),
                        child: Text('打开$channelLabel'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
    if (ok == true) await _pay(lot, via);
  }

  Future<void> _pay(ParkingLot lot, PayChannel via) async {
    if (selected == null) {
      setState(() {
        error = '请先选择或添加车牌';
        hint = null;
      });
      return;
    }
    setState(() {
      error = null;
      hint = null;
      paying = true;
    });
    try {
      await widget.service.plates.touch(selected!, widget.service.clock.now());
      await widget.service.lots.touch(lot.id, widget.service.clock.now());
      final message = await launchLotPay(
        qrRaw: lot.qrRaw,
        plateNo: selected!,
        via: via,
      );
      if (!mounted) return;
      setState(() => hint = message);
    } on FormatException catch (e) {
      setState(() => error = e.message);
    } catch (e) {
      setState(() => error = '打开缴费页失败：$e');
    } finally {
      if (mounted) setState(() => paying = false);
      await _reload();
    }
  }

  Future<void> _deletePlate(PlateRecord plate) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('删除车牌'),
        content: Text('确定删除 ${plate.plateNo} ？'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('删除')),
        ],
      ),
    );
    if (ok != true) return;
    await widget.service.deletePlate(plate.plateNo);
    if (selected == plate.plateNo) selected = null;
    await _reload();
  }

  Future<void> _makeDefaultPlate(PlateRecord plate) async {
    await widget.service.setDefaultPlate(plate.plateNo);
    setState(() => selected = plate.plateNo);
    await _reload();
  }

  Future<void> _makeDefaultLot(ParkingLot lot) async {
    await widget.service.setDefaultLot(lot.id);
    setState(() => selectedLotId = lot.id);
    await _reload();
  }

  PlateRecord? get _defaultPlate {
    for (final plate in plates) {
      if (plate.isDefault) return plate;
    }
    return null;
  }

  ParkingLot? get _defaultLot {
    for (final lot in lots) {
      if (lot.isDefault) return lot;
    }
    return null;
  }

  Widget _quickPayCard() {
    final plate = _defaultPlate!;
    final lot = _defaultLot!;
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Material(
        color: const Color(0xFF0C4A6E),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('默认缴费', style: TextStyle(color: Color(0xFF7DD3FC))),
              const SizedBox(height: 10),
              _kvRow('车牌', plate.plateNo),
              const SizedBox(height: 6),
              _kvRow('停车场', lot.name),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: FilledButton(
                      onPressed: paying ? null : () => _confirmAndPay(lot, PayChannel.alipay),
                      child: const Text('支付宝缴费'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: paying ? null : () => _confirmAndPay(lot, PayChannel.wechat),
                      child: const Text('微信缴费'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _deleteLot(ParkingLot lot) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('删除停车场'),
        content: Text('删除「${lot.name}」后，下次需要重新扫码绑定。'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('删除')),
        ],
      ),
    );
    if (ok != true) return;
    await widget.service.lots.delete(lot.id);
    await _reload();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('ParkingPay')),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(20),
              children: [
                if (_defaultPlate != null && _defaultLot != null) _quickPayCard(),
                Text('我的车牌', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 4),
                const Text(
                  '车牌和停车场互相独立。点星星设为默认，打开 App 会自动选中。',
                  style: TextStyle(color: Color(0xFF94A3B8)),
                ),
                const SizedBox(height: 8),
                if (plates.isEmpty) const Text('还没有车牌，先添加一辆'),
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
                        subtitle: p.isDefault ? const Text('默认车牌') : null,
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: '设为默认车牌',
                              icon: Icon(
                                p.isDefault ? Icons.star : Icons.star_border,
                                color: p.isDefault ? const Color(0xFFFBBF24) : null,
                              ),
                              onPressed: () => _makeDefaultPlate(p),
                            ),
                            IconButton(
                              tooltip: '删除车牌',
                              icon: const Icon(Icons.delete_outline),
                              onPressed: () => _deletePlate(p),
                            ),
                          ],
                        ),
                        onTap: () => setState(() => selected = p.plateNo),
                      ),
                    ),
                  );
                }),
                TextButton(onPressed: _addPlate, child: const Text('+ 添加车牌')),
                const SizedBox(height: 16),
                Text('常用停车场', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 4),
                const Text(
                  '第一次绑定出场码。以后点「支付宝缴费」或「微信缴费」。车牌右侧垃圾桶可删除。',
                  style: TextStyle(color: Color(0xFF94A3B8)),
                ),
                const SizedBox(height: 12),
                if (lots.isEmpty)
                  const Text('还没有绑定停车场。到公司、小区或商场出口时先绑定一次。'),
                ...lots.map(_lotCard),
                TextButton(
                  onPressed: _showBindSheet,
                  child: const Text('+ 绑定停车场'),
                ),
                if (error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      error!,
                      style: const TextStyle(color: Color(0xFFF87171)),
                    ),
                  ),
                if (hint != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      hint!,
                      style: const TextStyle(color: Color(0xFF7DD3FC)),
                    ),
                  ),
              ],
            ),
    );
  }

  Widget _kvRow(String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 64,
          child: Text(label, style: const TextStyle(color: Color(0xFF94A3B8))),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }

  Widget _lotCard(ParkingLot lot) {
    final channel = PayChannel.values.firstWhere(
      (c) => c.name == lot.channel,
      orElse: () => PayChannel.text,
    );
    final selected = lot.id == selectedLotId;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: const Color(0xFF1E293B),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: selected ? const Color(0xFF38BDF8) : Colors.transparent,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() => selectedLotId = lot.id),
                      child: Text(
                        lot.name,
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: '设为默认停车场',
                    icon: Icon(
                      lot.isDefault ? Icons.star : Icons.star_border,
                      color: lot.isDefault ? const Color(0xFFFBBF24) : null,
                    ),
                    onPressed: () => _makeDefaultLot(lot),
                  ),
                  IconButton(
                    tooltip: '删除停车场',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => _deleteLot(lot),
                  ),
                ],
              ),
              Text(
                '已绑定 · ${QrTarget(
                  raw: lot.qrRaw,
                  channel: channel,
                  uri: lot.launchUrl == null ? null : Uri.tryParse(lot.launchUrl!),
                ).channelLabel}',
                style: const TextStyle(color: Color(0xFF94A3B8)),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: FilledButton(
                      onPressed: paying ? null : () => _confirmAndPay(lot, PayChannel.alipay),
                      child: const Text('支付宝缴费'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: paying ? null : () => _confirmAndPay(lot, PayChannel.wechat),
                      child: const Text('微信缴费'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
