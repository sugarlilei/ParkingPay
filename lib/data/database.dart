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
        version: 3,
        // Tests open `:memory:` per case and leave it open. sqflite's default
        // singleInstance cache would reuse one DB and leak paid sessions.
        singleInstance: false,
        onCreate: (db, version) async {
          await _createV1Tables(db);
          await _createLotsTable(db);
        },
        onUpgrade: (db, oldVersion, newVersion) async {
          if (oldVersion < 2) {
            await _createLotsTable(db);
          }
          if (oldVersion < 3) {
            await _ensureDefaultColumns(db);
          }
        },
      ),
    );
    await _createLotsTable(_db!);
    await _ensureDefaultColumns(_db!);
    return _db!;
  }
}

Future<void> _createV1Tables(Database db) async {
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
}

Future<void> _createLotsTable(DatabaseExecutor db) async {
  await db.execute('''
    CREATE TABLE IF NOT EXISTS parking_lots (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      name TEXT NOT NULL,
      qr_raw TEXT NOT NULL UNIQUE,
      channel TEXT NOT NULL,
      launch_url TEXT,
      created_at TEXT NOT NULL,
      last_used_at TEXT NOT NULL,
      is_default INTEGER NOT NULL DEFAULT 0
    )
  ''');
}

Future<void> _ensureDefaultColumns(Database db) async {
  await _addColumnIfMissing(db, 'plates', 'is_default', 'INTEGER NOT NULL DEFAULT 0');
  await _addColumnIfMissing(db, 'parking_lots', 'is_default', 'INTEGER NOT NULL DEFAULT 0');
}

Future<void> _addColumnIfMissing(
  Database db,
  String table,
  String column,
  String spec,
) async {
  final info = await db.rawQuery('PRAGMA table_info($table)');
  final exists = info.any((row) => row['name'] == column);
  if (!exists) {
    await db.execute('ALTER TABLE $table ADD COLUMN $column $spec');
  }
}

Future<String> defaultDbPath() async {
  final dir = await getDatabasesPath();
  return p.join(dir, 'parking_pay.db');
}
