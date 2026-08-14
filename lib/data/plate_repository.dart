import 'package:sqflite/sqflite.dart';

import 'models.dart';

class PlateRepository {
  PlateRepository(this._db);
  final DatabaseExecutor _db;

  Future<List<PlateRecord>> list() async {
    final rows = await _db.query(
      'plates',
      orderBy: 'is_default DESC, last_used_at DESC',
    );
    return rows.map(_fromRow).toList();
  }

  Future<PlateRecord> add(String plateNo, DateTime now) async {
    final existing = await list();
    final isDefault = existing.isEmpty;
    final iso = now.toIso8601String();
    final id = await _db.insert('plates', {
      'plate_no': plateNo,
      'created_at': iso,
      'last_used_at': iso,
      'is_default': isDefault ? 1 : 0,
    });
    return PlateRecord(
      id: id,
      plateNo: plateNo,
      createdAt: now,
      lastUsedAt: now,
      isDefault: isDefault,
    );
  }

  Future<void> setDefault(String plateNo) async {
    await _db.update('plates', {'is_default': 0});
    await _db.update(
      'plates',
      {'is_default': 1},
      where: 'plate_no = ?',
      whereArgs: [plateNo],
    );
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
      isDefault: (row['is_default'] as int? ?? 0) == 1,
    );
  }
}
