import 'package:flutter_test/flutter_test.dart';
import 'package:parking_pay/core/clock.dart';
import 'package:parking_pay/data/database.dart';
import 'package:parking_pay/data/lot_repository.dart';
import 'package:parking_pay/data/models.dart';
import 'package:parking_pay/data/order_repository.dart';
import 'package:parking_pay/data/parking_repository.dart';
import 'package:parking_pay/data/parking_service.dart';
import 'package:parking_pay/data/plate_repository.dart';
import 'package:parking_pay/data/seed.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<ParkingService> buildService(
  DateTime Function() nowFn, {
  Database? existing,
}) async {
  sqfliteFfiInit();
  final raw = existing ??
      await AppDatabase(
        factory: databaseFactoryFfi,
        path: inMemoryDatabasePath,
      ).open();
  final clock = AppClock(nowFn);
  final plates = PlateRepository(raw);
  final parking = ParkingRepository(raw);
  await seedIfEmpty(plates: plates, parking: parking, clock: clock);
  await resetDemoSessionIfUnpaid(parking: parking, clock: clock);
  return ParkingService(
    db: raw,
    clock: clock,
    plates: plates,
    parking: parking,
    orders: OrderRepository(raw),
    lots: LotRepository(raw),
  );
}

void main() {
  final now = DateTime(2026, 8, 13, 16, 30);

  test('cold seed: 京A88888 needs 12 yuan', () async {
    final service = await buildService(() => now);
    final outcome = await service.query('京A88888');
    expect(outcome, isA<NeedPay>());
    final pay = outcome as NeedPay;
    expect(pay.amountFen, 1200);
    expect(pay.session.lotName, '万达广场停车场');
  });

  test('沪B12345 is not in lot', () async {
    final service = await buildService(() => now);
    expect(await service.query('沪B12345'), isA<NotInLot>());
  });

  test('pay then query returns voucher without new order', () async {
    final service = await buildService(() => now);
    final first = await service.query('京A88888') as NeedPay;
    final paid = await service.pay(first.session.id);
    expect(paid.session.status, SessionStatus.paid);
    expect(await service.orders.countForSession(first.session.id), 1);

    final again = await service.query('京A88888');
    expect(again, isA<ShowVoucher>());
    expect(await service.orders.countForSession(first.session.id), 1);
  });

  test('double pay writes only one order', () async {
    final service = await buildService(() => now);
    final first = await service.query('京A88888') as NeedPay;
    await service.pay(first.session.id);
    await service.pay(first.session.id);
    expect(await service.orders.countForSession(first.session.id), 1);
  });

  test('overtime creates a new session that can be billed', () async {
    var current = now;
    sqfliteFfiInit();
    final db = await AppDatabase(
      factory: databaseFactoryFfi,
      path: inMemoryDatabasePath,
    ).open();
    final service = await buildService(() => current, existing: db);

    final first = await service.query('京A88888') as NeedPay;
    await service.pay(first.session.id);
    current = now.add(const Duration(minutes: 16));
    final overtime = await service.query('京A88888');
    expect(overtime, isA<NoPaymentNeeded>());
    final next = overtime as NoPaymentNeeded;
    expect(next.session.id, isNot(first.session.id));

    current = next.session.entryAt.add(const Duration(minutes: 16));
    final billed = await service.query('京A88888') as NeedPay;
    expect(billed.amountFen, 600);
  });

  test('bind lot stores wechat qr once', () async {
    final service = await buildService(() => now);
    final lot = await service.bindLot(
      name: '公司',
      qrRaw: 'https://mp.weixin.qq.com/mp/pay?lot=office',
    );
    expect(lot.name, '公司');
    expect(lot.channel, 'wechat');
    expect(
      () => service.bindLot(
        name: '公司2',
        qrRaw: 'https://mp.weixin.qq.com/mp/pay?lot=office',
      ),
      throwsA(isA<FormatException>()),
    );
    expect((await service.lots.list()).length, 1);
  });

  test('delete plate removes it from list', () async {
    final service = await buildService(() => now);
    await service.addPlate('粤B12345');
    await service.deletePlate('粤B12345');
    final plates = await service.plates.list();
    expect(plates.any((p) => p.plateNo == '粤B12345'), isFalse);
  });

  test('plate and lot defaults are independent', () async {
    final service = await buildService(() => now);
    await service.addPlate('粤B12345');
    await service.addPlate('浙A00001');
    await service.setDefaultPlate('浙A00001');
    final lotA = await service.bindLot(
      name: '公司',
      qrRaw: 'https://park.example.com/a',
    );
    final lotB = await service.bindLot(
      name: '小区',
      qrRaw: 'https://park.example.com/b',
    );
    expect(lotA.isDefault, isTrue);
    expect(lotB.isDefault, isFalse);
    await service.setDefaultLot(lotB.id);
    final plates = await service.plates.list();
    final lots = await service.lots.list();
    expect(plates.firstWhere((p) => p.plateNo == '浙A00001').isDefault, isTrue);
    expect(plates.firstWhere((p) => p.plateNo == '粤B12345').isDefault, isFalse);
    expect(lots.firstWhere((l) => l.id == lotB.id).isDefault, isTrue);
    expect(lots.firstWhere((l) => l.id == lotA.id).isDefault, isFalse);
  });
}
