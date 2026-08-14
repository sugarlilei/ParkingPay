import 'package:sqflite/sqflite.dart';

import 'models.dart';

class LotRepository {
  LotRepository(this._db);
  final DatabaseExecutor _db;

  Future<List<ParkingLot>> list() async {
    final rows = await _db.query(
      'parking_lots',
      orderBy: 'is_default DESC, last_used_at DESC',
    );
    return rows.map(_fromRow).toList();
  }

  Future<ParkingLot> add({
    required String name,
    required String qrRaw,
    required String channel,
    String? launchUrl,
    required DateTime now,
  }) async {
    final existing = await list();
    final isDefault = existing.isEmpty;
    final iso = now.toIso8601String();
    final id = await _db.insert('parking_lots', {
      'name': name,
      'qr_raw': qrRaw,
      'channel': channel,
      'launch_url': launchUrl,
      'created_at': iso,
      'last_used_at': iso,
      'is_default': isDefault ? 1 : 0,
    });
    return ParkingLot(
      id: id,
      name: name,
      qrRaw: qrRaw,
      channel: channel,
      launchUrl: launchUrl,
      createdAt: now,
      lastUsedAt: now,
      isDefault: isDefault,
    );
  }

  Future<void> setDefault(int id) async {
    await _db.update('parking_lots', {'is_default': 0});
    await _db.update(
      'parking_lots',
      {'is_default': 1},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> touch(int id, DateTime now) async {
    await _db.update(
      'parking_lots',
      {'last_used_at': now.toIso8601String()},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> delete(int id) async {
    await _db.delete('parking_lots', where: 'id = ?', whereArgs: [id]);
  }

  Future<ParkingLot?> byQr(String qrRaw) async {
    final rows = await _db.query(
      'parking_lots',
      where: 'qr_raw = ?',
      whereArgs: [qrRaw],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return _fromRow(rows.first);
  }

  ParkingLot _fromRow(Map<String, Object?> row) {
    return ParkingLot(
      id: row['id'] as int,
      name: row['name'] as String,
      qrRaw: row['qr_raw'] as String,
      channel: row['channel'] as String,
      launchUrl: row['launch_url'] as String?,
      createdAt: DateTime.parse(row['created_at'] as String),
      lastUsedAt: DateTime.parse(row['last_used_at'] as String),
      isDefault: (row['is_default'] as int? ?? 0) == 1,
    );
  }
}
