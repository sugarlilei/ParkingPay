import '../core/clock.dart';
import 'models.dart';
import 'parking_repository.dart';
import 'plate_repository.dart';

const demoLotId = 'wanda';
const demoLotName = '万达广场停车场';
const demoInLotPlate = '京A88888';
const demoNotInLotPlate = '沪B12345';
const demoParked = Duration(hours: 2, minutes: 10);

Future<void> seedIfEmpty({
  required PlateRepository plates,
  required ParkingRepository parking,
  required AppClock clock,
}) async {
  if ((await plates.list()).isNotEmpty) return;
  final now = clock.now();
  await plates.add(demoInLotPlate, now);
  await plates.add(demoNotInLotPlate, now);
  await parking.insertInLot(
    plateNo: demoInLotPlate,
    lotId: demoLotId,
    lotName: demoLotName,
    entryAt: now.subtract(demoParked),
  );
}

Future<void> resetDemoSessionIfUnpaid({
  required ParkingRepository parking,
  required AppClock clock,
}) async {
  final session = await parking.latestForPlate(demoInLotPlate);
  if (session == null || session.status != SessionStatus.inLot) return;
  await parking.updateEntryAt(session.id, clock.now().subtract(demoParked));
}
