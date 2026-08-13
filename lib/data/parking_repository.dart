import 'package:sqflite/sqflite.dart';

import 'models.dart';

class ParkingRepository {
  ParkingRepository(this._db);
  final DatabaseExecutor _db;

  Future<ParkingSession?> latestForPlate(String plateNo) async {
    final rows = await _db.query(
      'parking_sessions',
      where: 'plate_no = ?',
      whereArgs: [plateNo],
      orderBy: 'id DESC',
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return _fromRow(rows.first);
  }

  Future<ParkingSession?> byId(int id) async {
    final rows = await _db.query(
      'parking_sessions',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return _fromRow(rows.first);
  }

  Future<ParkingSession> insertInLot({
    required String plateNo,
    required String lotId,
    required String lotName,
    required DateTime entryAt,
  }) async {
    final id = await _db.insert('parking_sessions', {
      'plate_no': plateNo,
      'lot_id': lotId,
      'lot_name': lotName,
      'entry_at': entryAt.toIso8601String(),
      'status': sessionStatusToDb(SessionStatus.inLot),
    });
    return ParkingSession(
      id: id,
      plateNo: plateNo,
      lotId: lotId,
      lotName: lotName,
      entryAt: entryAt,
      status: SessionStatus.inLot,
    );
  }

  Future<void> updateEntryAt(int id, DateTime entryAt) async {
    await _db.update(
      'parking_sessions',
      {'entry_at': entryAt.toIso8601String()},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> markPaid({
    required int id,
    required DateTime paidAt,
    required DateTime exitDeadlineAt,
  }) async {
    await _db.update(
      'parking_sessions',
      {
        'status': sessionStatusToDb(SessionStatus.paid),
        'paid_at': paidAt.toIso8601String(),
        'exit_deadline_at': exitDeadlineAt.toIso8601String(),
      },
      where: 'id = ? AND status = ?',
      whereArgs: [id, sessionStatusToDb(SessionStatus.inLot)],
    );
  }

  ParkingSession _fromRow(Map<String, Object?> row) {
    return ParkingSession(
      id: row['id'] as int,
      plateNo: row['plate_no'] as String,
      lotId: row['lot_id'] as String,
      lotName: row['lot_name'] as String,
      entryAt: DateTime.parse(row['entry_at'] as String),
      status: sessionStatusFromDb(row['status'] as String),
      paidAt: row['paid_at'] == null
          ? null
          : DateTime.parse(row['paid_at'] as String),
      exitDeadlineAt: row['exit_deadline_at'] == null
          ? null
          : DateTime.parse(row['exit_deadline_at'] as String),
    );
  }
}
