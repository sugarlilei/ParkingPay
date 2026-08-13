import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

class AppDatabase {
  AppDatabase({required this.factory, required this.path});

  final DatabaseFactory factory;
  final String path;

  Database? _db;

  Future<Database> open() async {
    if (_db != null) return _db!;
    _db = await factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 1,
        // Tests open `:memory:` per case and leave it open. sqflite's default
        // singleInstance cache would reuse one DB and leak paid sessions.
        singleInstance: false,
        onCreate: (db, version) async {
          await db.execute('''
            CREATE TABLE plates (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              plate_no TEXT NOT NULL UNIQUE,
              created_at TEXT NOT NULL,
              last_used_at TEXT NOT NULL
            )
          ''');
          await db.execute('''
            CREATE TABLE parking_sessions (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              plate_no TEXT NOT NULL,
              lot_id TEXT NOT NULL,
              lot_name TEXT NOT NULL,
              entry_at TEXT NOT NULL,
              status TEXT NOT NULL,
              paid_at TEXT,
              exit_deadline_at TEXT
            )
          ''');
          await db.execute('''
            CREATE TABLE orders (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              session_id INTEGER NOT NULL,
              plate_no TEXT NOT NULL,
              amount_fen INTEGER NOT NULL,
              paid_at TEXT NOT NULL,
              exit_deadline_at TEXT NOT NULL
            )
          ''');
        },
      ),
    );
    return _db!;
  }
}

Future<String> defaultDbPath() async {
  final dir = await getDatabasesPath();
  return p.join(dir, 'parking_pay.db');
}
