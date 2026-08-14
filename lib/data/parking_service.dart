import 'package:sqflite/sqflite.dart';

import '../core/billing.dart';
import '../core/clock.dart';
import '../core/plate.dart';
import '../core/qr_target.dart';
import 'lot_repository.dart';
import 'models.dart';
import 'order_repository.dart';
import 'parking_repository.dart';
import 'plate_repository.dart';

class ParkingService {
  ParkingService({
    required this.db,
    required this.clock,
    required this.plates,
    required this.parking,
    required this.orders,
    required this.lots,
  });

  final Database db;
  final AppClock clock;
  final PlateRepository plates;
  final ParkingRepository parking;
  final OrderRepository orders;
  final LotRepository lots;

  Future<void> addPlate(String raw) async {
    final plateNo = Plate.tryNormalize(raw);
    if (plateNo == null) {
      throw const FormatException('请输入正确的车牌号');
    }
    await plates.add(plateNo, clock.now());
  }

  Future<void> deletePlate(String plateNo) async {
    await plates.delete(plateNo);
  }

  Future<void> setDefaultPlate(String plateNo) async {
    await plates.setDefault(plateNo);
  }

  Future<void> setDefaultLot(int lotId) async {
    await lots.setDefault(lotId);
  }

  Future<ParkingLot> bindLot({
    required String name,
    required String qrRaw,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw const FormatException('请填写停车场名称');
    }
    final target = parseQr(qrRaw);
    if (target.raw.isEmpty) {
      throw const FormatException('没有识别到二维码');
    }
    final existing = await lots.byQr(target.raw);
    if (existing != null) {
      throw FormatException('这个出场码已经绑定为「${existing.name}」');
    }
    return lots.add(
      name: trimmed,
      qrRaw: target.raw,
      channel: target.channel.name,
      launchUrl: target.uri?.toString(),
      now: clock.now(),
    );
  }

  Future<QueryOutcome> query(String rawPlate) async {
    final plateNo = Plate.tryNormalize(rawPlate);
    if (plateNo == null) {
      throw const FormatException('请输入正确的车牌号');
    }
    await plates.touch(plateNo, clock.now());
    var session = await parking.latestForPlate(plateNo);
    if (session == null) return NotInLot();

    final now = clock.now();
    if (session.status == SessionStatus.paid) {
      final deadline = session.exitDeadlineAt;
      if (deadline != null && !now.isAfter(deadline)) {
        return ShowVoucher(session);
      }
      session = await parking.insertInLot(
        plateNo: session.plateNo,
        lotId: session.lotId,
        lotName: session.lotName,
        entryAt: deadline ?? now,
      );
    }

    final amount = Billing.amountFen(entryAt: session.entryAt, now: now);
    if (amount == 0) return NoPaymentNeeded(session);
    return NeedPay(session, amount);
  }

  Future<ShowVoucher> pay(int sessionId) async {
    final now = clock.now();
    return db.transaction((txn) async {
      final sessions = ParkingRepository(txn);
      final orderRepo = OrderRepository(txn);
      final existing = await sessions.byId(sessionId);
      if (existing == null) {
        throw StateError('session missing');
      }
      if (existing.status == SessionStatus.paid ||
          await orderRepo.countForSession(sessionId) > 0) {
        return ShowVoucher(existing);
      }
      final amount = Billing.amountFen(entryAt: existing.entryAt, now: now);
      if (amount == 0) {
        throw StateError('当前无需缴费');
      }
      final deadline = now.add(const Duration(minutes: 15));
      await orderRepo.insert(
        sessionId: sessionId,
        plateNo: existing.plateNo,
        amountFen: amount,
        paidAt: now,
        exitDeadlineAt: deadline,
      );
      await sessions.markPaid(
        id: sessionId,
        paidAt: now,
        exitDeadlineAt: deadline,
      );
      final paid = await sessions.byId(sessionId);
      return ShowVoucher(paid!);
    });
  }
}
