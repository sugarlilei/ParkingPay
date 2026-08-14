import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';

import 'core/clock.dart';
import 'data/database.dart';
import 'data/lot_repository.dart';
import 'data/order_repository.dart';
import 'data/parking_repository.dart';
import 'data/parking_service.dart';
import 'data/plate_repository.dart';
import 'data/seed.dart';
import 'ui/home_page.dart';
import 'ui/theme.dart';

class ParkingPayApp extends StatelessWidget {
  const ParkingPayApp({super.key, required this.service});

  final ParkingService service;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ParkingPay',
      theme: buildTheme(),
      home: HomePage(service: service),
    );
  }
}

Future<ParkingService> createService() async {
  final db = await AppDatabase(
    factory: databaseFactory,
    path: await defaultDbPath(),
  ).open();
  final clock = AppClock();
  final plates = PlateRepository(db);
  final parking = ParkingRepository(db);
  await seedIfEmpty(plates: plates, parking: parking, clock: clock);
  await resetDemoSessionIfUnpaid(parking: parking, clock: clock);
  return ParkingService(
    db: db,
    clock: clock,
    plates: plates,
    parking: parking,
    orders: OrderRepository(db),
    lots: LotRepository(db),
  );
}
