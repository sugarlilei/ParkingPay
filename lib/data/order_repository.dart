import 'package:sqflite/sqflite.dart';

class OrderRepository {
  OrderRepository(this._db);
  final DatabaseExecutor _db;

  Future<int> insert({
    required int sessionId,
    required String plateNo,
    required int amountFen,
    required DateTime paidAt,
    required DateTime exitDeadlineAt,
  }) {
    return _db.insert('orders', {
      'session_id': sessionId,
      'plate_no': plateNo,
      'amount_fen': amountFen,
      'paid_at': paidAt.toIso8601String(),
      'exit_deadline_at': exitDeadlineAt.toIso8601String(),
    });
  }

  Future<int> countForSession(int sessionId) async {
    final result = await _db.rawQuery(
      'SELECT COUNT(*) AS c FROM orders WHERE session_id = ?',
      [sessionId],
    );
    return Sqflite.firstIntValue(result) ?? 0;
  }

  Future<int> countAll() async {
    final result = await _db.rawQuery('SELECT COUNT(*) AS c FROM orders');
    return Sqflite.firstIntValue(result) ?? 0;
  }
}
