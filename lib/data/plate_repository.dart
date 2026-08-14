import 'package:sqflite/sqflite.dart';

import 'models.dart';

class PlateRepository {
  PlateRepository(this._db);
  final DatabaseExecutor _db;

  Future<List<PlateRecord>> list() async {
    final rows = await _db.query('plates', orderBy: 'last_used_at DESC');
    return rows.map(_fromRow).toList();
  }

  Future<PlateRecord> add(String plateNo, DateTime now) async {
    final iso = now.toIso8601String();
    final id = await _db.insert('plates', {
      'plate_no': plateNo,
      'created_at': iso,
      'last_used_at': iso,
    });
    return PlateRecord(id: id, plateNo: plateNo, createdAt: now, lastUsedAt: now);
  }

  Future<void> delete(String plateNo) async {
    await _db.delete('plates', where: 'plate_no = ?', whereArgs: [plateNo]);
  }

  Future<void> touch(String plateNo, DateTime now) async {
    await _db.update(
      'plates',
      {'last_used_at': now.toIso8601String()},
      where: 'plate_no = ?',
      whereArgs: [plateNo],
    );
  }

  PlateRecord _fromRow(Map<String, Object?> row) {
    return PlateRecord(
      id: row['id'] as int,
      plateNo: row['plate_no'] as String,
      createdAt: DateTime.parse(row['created_at'] as String),
      lastUsedAt: DateTime.parse(row['last_used_at'] as String),
    );
  }
}
