# ParkingPay Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 做出可安装的安卓 APK：打开 App，选车牌查费，本地模拟支付后给出 15 分钟出场凭证。

**Architecture:** 纯本地 Flutter 应用，无后端。领域规则（车牌、计费）是无依赖 Dart 函数；SQLite 存车牌/在场会话/订单；`ParkingService` 封装查询、超时重开、支付事务。页面只调用 service，不写 SQL。

**Tech Stack:** Flutter（安卓）、sqflite、sqflite_common_ffi（测试）、path。

**Spec:** `docs/superpowers/specs/2026-08-13-parkingpay-design.md`

---

## File map

| Path | Responsibility |
|------|----------------|
| `lib/core/clock.dart` | 可注入的当前时间，便于测试和冷启动重置 |
| `lib/core/plate.dart` | 车牌规范化与校验 |
| `lib/core/billing.dart` | 按时长计算应付分 |
| `lib/core/money.dart` | 分 → `¥12.00` |
| `lib/data/models.dart` | `Plate` / `ParkingSession` / `ParkingOrder` / `QueryOutcome` |
| `lib/data/database.dart` | 打开库、建表 |
| `lib/data/plate_repository.dart` | 车牌 CRUD、默认选中 |
| `lib/data/parking_repository.dart` | 在场会话读写 |
| `lib/data/order_repository.dart` | 订单写入与计数 |
| `lib/data/seed.dart` | 首次启动演示数据 + 冷启动重置京A88888 |
| `lib/data/parking_service.dart` | 查询/支付用例 |
| `lib/ui/theme.dart` | 深色主题、主色青蓝 |
| `lib/ui/home_page.dart` | 选车牌、查询 |
| `lib/ui/add_plate_page.dart` | 添加车牌 |
| `lib/ui/fee_page.dart` | 费用详情 |
| `lib/ui/message_page.dart` | 不在场 / 无需缴费 |
| `lib/ui/confirm_pay_page.dart` | 确认模拟支付 |
| `lib/ui/voucher_page.dart` | 出场凭证 |
| `lib/app.dart` | MaterialApp、依赖组装 |
| `lib/main.dart` | 入口 |
| `test/plate_test.dart` | 车牌用例 |
| `test/billing_test.dart` | 计费用例 |
| `test/parking_service_test.dart` | 查询、支付、超时、不重复扣款 |
| `README.md` | 构建与安装 |

---

### Task 1: 创建 Flutter 安卓工程

**Files:**
- Create: Flutter 脚手架（`lib/main.dart` 等由 `flutter create` 生成）
- Modify: `pubspec.yaml`（依赖）
- Modify: `.gitignore`（合并 Flutter 忽略项，保留 `.superpowers/`）

- [ ] **Step 1: 确认 Flutter 可用**

Run:

```bash
flutter --version
flutter doctor
```

Expected: Flutter SDK 已安装，Android toolchain 可用（至少 cmdline-tools + 一个 platform）。若 `flutter` 不在 PATH，先安装 Flutter 稳定版并配好 Android SDK，再继续，不要改用其他框架。

- [ ] **Step 2: 在已有仓库根目录生成工程**

Working directory: `C:\Users\lilei1\ParkingPay`

```bash
flutter create --org com.parkingpay --project-name parking_pay --platforms android .
```

Expected: 生成 `lib/`、`android/`、`pubspec.yaml`、`test/`。已有 `docs/`、`.gitignore` 必须保留。

- [ ] **Step 3: 加入依赖**

`pubspec.yaml` 的 `dependencies` / `dev_dependencies` 改为：

```yaml
dependencies:
  flutter:
    sdk: flutter
  sqflite: ^2.4.1
  path: ^1.9.0
  cupertino_icons: ^1.0.8

dev_dependencies:
  flutter_test:
    sdk: flutter
  flutter_lints: ^5.0.0
  sqflite_common_ffi: ^2.3.4
```

Run:

```bash
flutter pub get
```

Expected: 成功，无版本冲突。

- [ ] **Step 4: 应用显示名**

修改 `android/app/src/main/AndroidManifest.xml` 里 `android:label` 为 `ParkingPay`。

修改 `android/app/src/main/res/values/styles.xml` 无需改逻辑；确认 `applicationId` 为 `com.parkingpay.parking_pay`。

- [ ] **Step 5: 提交**

```bash
git add pubspec.yaml android lib test analysis_options.yaml .gitignore README.md
git commit -m "chore: bootstrap Flutter Android project"
```

---

### Task 2: 车牌规范化与校验

**Files:**
- Create: `lib/core/plate.dart`
- Test: `test/plate_test.dart`

- [ ] **Step 1: 写失败测试**

创建 `test/plate_test.dart`：

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:parking_pay/core/plate.dart';

void main() {
  test('accepts normal 7-char plate', () {
    expect(Plate.tryNormalize('京A88888'), '京A88888');
  });

  test('accepts new-energy 8-char plate', () {
    expect(Plate.tryNormalize('京AD12345'), '京AD12345');
  });

  test('strips spaces and dots and uppercases latin', () {
    expect(Plate.tryNormalize('沪 b·12345'), '沪B12345');
  });

  test('rejects missing digits', () {
    expect(Plate.tryNormalize('京A8888'), isNull);
  });

  test('rejects unknown province', () {
    expect(Plate.tryNormalize('哈A88888'), isNull);
  });

  test('rejects empty', () {
    expect(Plate.tryNormalize(''), isNull);
  });
}
```

- [ ] **Step 2: 跑测试，确认失败**

```bash
flutter test test/plate_test.dart
```

Expected: FAIL，提示 `plate.dart` 不存在或 `Plate` 未定义。

- [ ] **Step 3: 最小实现**

创建 `lib/core/plate.dart`：

```dart
class Plate {
  static const provinces = '京津沪渝冀豫云辽黑湘皖鲁新苏浙赣鄂桂甘晋蒙陕吉闽贵粤川青藏宁琼';

  static String? tryNormalize(String raw) {
    final s = raw
        .trim()
        .replaceAll(RegExp(r'[\s·.\-]'), '')
        .toUpperCase();
    if (s.length != 7 && s.length != 8) return null;
    if (!provinces.contains(s.substring(0, 1))) return null;
    if (!RegExp(r'^[A-Z]$').hasMatch(s.substring(1, 2))) return null;
    final rest = s.substring(2);
    if (!RegExp(r'^[A-Z0-9]+$').hasMatch(rest)) return null;
    if (s.length == 7 && rest.length != 5) return null;
    if (s.length == 8 && rest.length != 6) return null;
    return s;
  }
}
```

- [ ] **Step 4: 跑测试，确认通过**

```bash
flutter test test/plate_test.dart
```

Expected: PASS，6 tests.

- [ ] **Step 5: 提交**

```bash
git add lib/core/plate.dart test/plate_test.dart
git commit -m "feat: validate and normalize Chinese plates"
```

---

### Task 3: 计费

**Files:**
- Create: `lib/core/billing.dart`
- Create: `lib/core/money.dart`
- Test: `test/billing_test.dart`

- [ ] **Step 1: 写失败测试**

创建 `test/billing_test.dart`：

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:parking_pay/core/billing.dart';
import 'package:parking_pay/core/money.dart';

void main() {
  final entry = DateTime(2026, 8, 13, 10, 0);

  test('10 minutes is free', () {
    expect(
      Billing.amountFen(entryAt: entry, now: entry.add(const Duration(minutes: 10))),
      0,
    );
  });

  test('15 minutes is free', () {
    expect(
      Billing.amountFen(entryAt: entry, now: entry.add(const Duration(minutes: 15))),
      0,
    );
  });

  test('16 minutes bills one hour', () {
    expect(
      Billing.amountFen(entryAt: entry, now: entry.add(const Duration(minutes: 16))),
      600,
    );
  });

  test('2 hours 10 minutes bills two hours', () {
    expect(
      Billing.amountFen(
        entryAt: entry,
        now: entry.add(const Duration(hours: 2, minutes: 10)),
      ),
      1200,
    );
  });

  test('long stay is capped at 4000 fen', () {
    expect(
      Billing.amountFen(entryAt: entry, now: entry.add(const Duration(hours: 8))),
      4000,
    );
  });

  test('formats fen as yuan', () {
    expect(formatYuan(1200), '¥12.00');
    expect(formatYuan(0), '¥0.00');
  });
}
```

- [ ] **Step 2: 跑测试，确认失败**

```bash
flutter test test/billing_test.dart
```

Expected: FAIL，`billing.dart` / `Billing` 未定义。

- [ ] **Step 3: 最小实现**

创建 `lib/core/billing.dart`：

```dart
class Billing {
  static const free = Duration(minutes: 15);
  static const fenPerHour = 600;
  static const capFen = 4000;

  static int amountFen({required DateTime entryAt, required DateTime now}) {
    final parkedMs = now.difference(entryAt).inMilliseconds;
    final billableMs = parkedMs - free.inMilliseconds;
    if (billableMs <= 0) return 0;
    final hours = (billableMs / Duration.millisecondsPerHour).ceil();
    final fen = hours * fenPerHour;
    return fen > capFen ? capFen : fen;
  }
}
```

创建 `lib/core/money.dart`：

```dart
String formatYuan(int fen) {
  return '¥${(fen / 100).toStringAsFixed(2)}';
}
```

- [ ] **Step 4: 跑测试，确认通过**

```bash
flutter test test/billing_test.dart
```

Expected: PASS。

- [ ] **Step 5: 提交**

```bash
git add lib/core/billing.dart lib/core/money.dart test/billing_test.dart
git commit -m "feat: compute parking fees in fen"
```

---

### Task 4: 数据库、模型、仓库

**Files:**
- Create: `lib/core/clock.dart`
- Create: `lib/data/models.dart`
- Create: `lib/data/database.dart`
- Create: `lib/data/plate_repository.dart`
- Create: `lib/data/parking_repository.dart`
- Create: `lib/data/order_repository.dart`

- [ ] **Step 1: 时钟与模型**

创建 `lib/core/clock.dart`：

```dart
class AppClock {
  AppClock([DateTime Function()? nowFn]) : _nowFn = nowFn ?? DateTime.now;

  final DateTime Function() _nowFn;

  DateTime now() => _nowFn();
}
```

创建 `lib/data/models.dart`：

```dart
enum SessionStatus { inLot, paid }

SessionStatus sessionStatusFromDb(String raw) {
  switch (raw) {
    case 'paid':
      return SessionStatus.paid;
    case 'in_lot':
    default:
      return SessionStatus.inLot;
  }
}

String sessionStatusToDb(SessionStatus status) {
  switch (status) {
    case SessionStatus.paid:
      return 'paid';
    case SessionStatus.inLot:
      return 'in_lot';
  }
}

class PlateRecord {
  PlateRecord({
    required this.id,
    required this.plateNo,
    required this.createdAt,
    required this.lastUsedAt,
  });

  final int id;
  final String plateNo;
  final DateTime createdAt;
  final DateTime lastUsedAt;
}

class ParkingSession {
  ParkingSession({
    required this.id,
    required this.plateNo,
    required this.lotId,
    required this.lotName,
    required this.entryAt,
    required this.status,
    this.paidAt,
    this.exitDeadlineAt,
  });

  final int id;
  final String plateNo;
  final String lotId;
  final String lotName;
  final DateTime entryAt;
  final SessionStatus status;
  final DateTime? paidAt;
  final DateTime? exitDeadlineAt;
}

class ParkingOrder {
  ParkingOrder({
    required this.id,
    required this.sessionId,
    required this.plateNo,
    required this.amountFen,
    required this.paidAt,
    required this.exitDeadlineAt,
  });

  final int id;
  final int sessionId;
  final String plateNo;
  final int amountFen;
  final DateTime paidAt;
  final DateTime exitDeadlineAt;
}

sealed class QueryOutcome {}

class NotInLot extends QueryOutcome {}

class NoPaymentNeeded extends QueryOutcome {
  NoPaymentNeeded(this.session);
  final ParkingSession session;
}

class NeedPay extends QueryOutcome {
  NeedPay(this.session, this.amountFen);
  final ParkingSession session;
  final int amountFen;
}

class ShowVoucher extends QueryOutcome {
  ShowVoucher(this.session);
  final ParkingSession session;
}
```

- [ ] **Step 2: 打开 SQLite 并建表**

创建 `lib/data/database.dart`：

```dart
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
```

- [ ] **Step 3: 三个仓库**

创建 `lib/data/plate_repository.dart`：

```dart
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
```

创建 `lib/data/parking_repository.dart`：

```dart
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
```

创建 `lib/data/order_repository.dart`：

```dart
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
```

- [ ] **Step 4: 提交**

```bash
git add lib/core/clock.dart lib/data
git commit -m "feat: add local sqlite schema and repositories"
```

本任务不强制单独测试；下一任务用 ffi 内存库覆盖读写。

---

### Task 5: ParkingService（查询、支付、超时、种子）

**Files:**
- Create: `lib/data/seed.dart`
- Create: `lib/data/parking_service.dart`
- Test: `test/parking_service_test.dart`

- [ ] **Step 1: 写失败测试**

创建 `test/parking_service_test.dart`：

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:parking_pay/core/clock.dart';
import 'package:parking_pay/data/database.dart';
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
}
```

- [ ] **Step 2: 跑测试，确认失败**

```bash
flutter test test/parking_service_test.dart
```

Expected: FAIL，`parking_service.dart` 或 `seed.dart` 不存在。

- [ ] **Step 3: 实现种子与服务**

创建 `lib/data/seed.dart`：

```dart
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
```

创建 `lib/data/parking_service.dart`：

```dart
import 'package:sqflite/sqflite.dart';

import '../core/billing.dart';
import '../core/clock.dart';
import '../core/plate.dart';
import 'models.dart';
import 'order_repository.dart';
import 'parking_repository.dart';
import 'plate_repository.dart';

class ParkingService {
  ParkingService({
    required this.db,
    required this.clock,
    required this.plates,
    required this.parking,
    required this.orders,
  });

  final Database db;
  final AppClock clock;
  final PlateRepository plates;
  final ParkingRepository parking;
  final OrderRepository orders;

  Future<void> addPlate(String raw) async {
    final plateNo = Plate.tryNormalize(raw);
    if (plateNo == null) {
      throw const FormatException('请输入正确的车牌号');
    }
    await plates.add(plateNo, clock.now());
  }

  Future<QueryOutcome> query(String rawPlate) async {
    final plateNo = Plate.tryNormalize(rawPlate);
    if (plateNo == null) {
      throw const FormatException('请输入正确的车牌号');
    }
    await plates.touch(plateNo, clock.now());
    var session = await parking.latestForPlate(plateNo);
    if (session == null) return NotInLot();

    final now = clock.now();
    if (session.status == SessionStatus.paid) {
      final deadline = session.exitDeadlineAt;
      if (deadline != null && !now.isAfter(deadline)) {
        return ShowVoucher(session);
      }
      session = await parking.insertInLot(
        plateNo: session.plateNo,
        lotId: session.lotId,
        lotName: session.lotName,
        entryAt: deadline ?? now,
      );
    }

    final amount = Billing.amountFen(entryAt: session.entryAt, now: now);
    if (amount == 0) return NoPaymentNeeded(session);
    return NeedPay(session, amount);
  }

  Future<ShowVoucher> pay(int sessionId) async {
    final now = clock.now();
    return db.transaction((txn) async {
      final sessions = ParkingRepository(txn);
      final orderRepo = OrderRepository(txn);
      final existing = await sessions.byId(sessionId);
      if (existing == null) {
        throw StateError('session missing');
      }
      if (existing.status == SessionStatus.paid ||
          await orderRepo.countForSession(sessionId) > 0) {
        return ShowVoucher(existing);
      }
      final amount = Billing.amountFen(entryAt: existing.entryAt, now: now);
      if (amount == 0) {
        throw StateError('当前无需缴费');
      }
      final deadline = now.add(const Duration(minutes: 15));
      await orderRepo.insert(
        sessionId: sessionId,
        plateNo: existing.plateNo,
        amountFen: amount,
        paidAt: now,
        exitDeadlineAt: deadline,
      );
      await sessions.markPaid(
        id: sessionId,
        paidAt: now,
        exitDeadlineAt: deadline,
      );
      final paid = await sessions.byId(sessionId);
      return ShowVoucher(paid!);
    });
  }
}
```

- [ ] **Step 4: 跑测试，确认通过**

```bash
flutter test test/parking_service_test.dart
```

Expected: PASS。若 ffi 在 Windows 报错，确认 `sqfliteFfiInit()` 在 `openDatabase` 之前调用。

- [ ] **Step 5: 跑全部测试**

```bash
flutter test
```

Expected: plate + billing + parking_service 全绿。删除 `flutter create` 自带的 `test/widget_test.dart`（仍测试默认计数器会失败）。

- [ ] **Step 6: 提交**

```bash
git add lib/data/seed.dart lib/data/parking_service.dart lib/data/plate_repository.dart lib/data/parking_repository.dart lib/data/order_repository.dart test/parking_service_test.dart
git add -u test/widget_test.dart
git commit -m "feat: query, pay, and overtime parking sessions"
```

---

### Task 6: 主题、入口、依赖组装

**Files:**
- Create: `lib/ui/theme.dart`
- Create: `lib/app.dart`
- Modify: `lib/main.dart`

- [ ] **Step 1: 主题**

创建 `lib/ui/theme.dart`：

```dart
import 'package:flutter/material.dart';

ThemeData buildTheme() {
  const seed = Color(0xFF38BDF8);
  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: ColorScheme.fromSeed(
      seedColor: seed,
      brightness: Brightness.dark,
    ),
    scaffoldBackgroundColor: const Color(0xFF0F172A),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: seed,
        foregroundColor: const Color(0xFF0F172A),
        minimumSize: const Size.fromHeight(48),
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
      ),
    ),
  );
}
```

- [ ] **Step 2: App 组装**

创建 `lib/app.dart`：

```dart
import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';

import 'core/clock.dart';
import 'data/database.dart';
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
  );
}
```

- [ ] **Step 3: main**

替换 `lib/main.dart`：

```dart
import 'package:flutter/material.dart';

import 'app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final service = await createService();
  runApp(ParkingPayApp(service: service));
}
```

此时 `HomePage` 还不存在，先写一个占位，下一任务替换：

```dart
class HomePage extends StatelessWidget {
  const HomePage({super.key, required this.service});
  final ParkingService service;
  @override
  Widget build(BuildContext context) {
    return const Scaffold(body: Center(child: Text('ParkingPay')));
  }
}
```

把占位置于 `lib/ui/home_page.dart`，以便 `app.dart` 能编译。

- [ ] **Step 4: 分析确认可编译**

```bash
flutter analyze lib
```

Expected: 无 error。

- [ ] **Step 5: 提交**

```bash
git add lib/main.dart lib/app.dart lib/ui/theme.dart lib/ui/home_page.dart
git commit -m "feat: wire dark theme and app startup"
```

---

### Task 7: 首页与添加车牌

**Files:**
- Modify: `lib/ui/home_page.dart`
- Create: `lib/ui/add_plate_page.dart`
- Create: `lib/ui/message_page.dart`

- [ ] **Step 1: 添加车牌页**

创建 `lib/ui/add_plate_page.dart`：

```dart
import 'package:flutter/material.dart';

import '../data/parking_service.dart';

class AddPlatePage extends StatefulWidget {
  const AddPlatePage({super.key, required this.service});

  final ParkingService service;

  @override
  State<AddPlatePage> createState() => _AddPlatePageState();
}

class _AddPlatePageState extends State<AddPlatePage> {
  final controller = TextEditingController();
  String? error;

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    try {
      await widget.service.addPlate(controller.text);
    } on FormatException catch (e) {
      setState(() => error = e.message);
      return;
    }
    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('添加车牌')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            TextField(
              controller: controller,
              decoration: InputDecoration(
                labelText: '车牌号',
                hintText: '如 京A88888',
                errorText: error,
              ),
              textCapitalization: TextCapitalization.characters,
            ),
            const SizedBox(height: 24),
            FilledButton(onPressed: _save, child: const Text('保存')),
          ],
        ),
      ),
    );
  }
}
```

`AddPlatePage` 通过 `service.addPlate` 保存，非法车牌显示「请输入正确的车牌号」。

- [ ] **Step 2: 消息页**

创建 `lib/ui/message_page.dart`：

```dart
import 'package:flutter/material.dart';

class MessagePage extends StatelessWidget {
  const MessagePage({super.key, required this.title, required this.message});

  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(message, style: Theme.of(context).textTheme.titleMedium),
        ),
      ),
    );
  }
}
```

- [ ] **Step 3: 首页**

替换 `lib/ui/home_page.dart`：

```dart
import 'package:flutter/material.dart';

import '../data/models.dart';
import '../data/parking_service.dart';
import 'add_plate_page.dart';
import 'confirm_pay_page.dart';
import 'fee_page.dart';
import 'message_page.dart';
import 'voucher_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.service});

  final ParkingService service;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  List<PlateRecord> plates = [];
  String? selected;
  String? error;
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    final list = await widget.service.plates.list();
    setState(() {
      plates = list;
      selected = list.isEmpty ? null : list.first.plateNo;
      loading = false;
    });
  }

  Future<void> _query() async {
    if (selected == null) {
      setState(() => error = '请先选择或添加车牌');
      return;
    }
    setState(() => error = null);
    try {
      final outcome = await widget.service.query(selected!);
      if (!mounted) return;
      switch (outcome) {
        case NotInLot():
          await Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => const MessagePage(
                title: '查询结果',
                message: '未查询到在场记录',
              ),
            ),
          );
        case NoPaymentNeeded():
          await Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => const MessagePage(
                title: '查询结果',
                message: '当前无需缴费',
              ),
            ),
          );
        case NeedPay():
          await Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => FeePage(service: widget.service, outcome: outcome),
            ),
          );
        case ShowVoucher():
          await Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => VoucherPage(session: outcome.session),
            ),
          );
      }
      await _reload();
    } on FormatException catch (e) {
      setState(() => error = e.message);
    }
  }

  Future<void> _addPlate() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AddPlatePage(service: widget.service),
      ),
    );
    await _reload();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('ParkingPay')),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('选择车牌缴费', style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 12),
                  if (plates.isEmpty)
                    const Text('还没有车牌，先添加一辆'),
                  ...plates.map((p) {
                    final active = p.plateNo == selected;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Material(
                        color: active
                            ? const Color(0xFF334155)
                            : const Color(0xFF1E293B),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: BorderSide(
                            color: active
                                ? const Color(0xFF38BDF8)
                                : Colors.transparent,
                          ),
                        ),
                        child: ListTile(
                          title: Text(p.plateNo),
                          onTap: () => setState(() => selected = p.plateNo),
                        ),
                      ),
                    );
                  }),
                  TextButton(onPressed: _addPlate, child: const Text('+ 添加车牌')),
                  if (error != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        error!,
                        style: const TextStyle(color: Color(0xFFF87171)),
                      ),
                    ),
                  const Spacer(),
                  FilledButton(onPressed: _query, child: const Text('查询待缴费用')),
                ],
              ),
            ),
    );
  }
}
```

`FeePage` / `VoucherPage` / `ConfirmPayPage` 下一任务才写。本任务先在同文件底部放三个占位 Stateful/Stateless widget，或本任务只提交首页能列出车牌、点查询对沪B12345 进 MessagePage。为让工程能分析通过，占位如下，下一任务整文件替换：

```dart
class FeePage extends StatelessWidget {
  const FeePage({super.key, required this.service, required this.outcome});
  final ParkingService service;
  final NeedPay outcome;
  @override
  Widget build(BuildContext context) =>
      Scaffold(appBar: AppBar(title: Text(outcome.session.plateNo)));
}

class VoucherPage extends StatelessWidget {
  const VoucherPage({super.key, required this.session});
  final ParkingSession session;
  @override
  Widget build(BuildContext context) =>
      Scaffold(appBar: AppBar(title: const Text('出场凭证')));
}

class ConfirmPayPage extends StatelessWidget {
  const ConfirmPayPage({super.key, required this.service, required this.session});
  final ParkingService service;
  final ParkingSession session;
  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
```

占位置于各自最终路径，避免 home 引用还不存在的文件：本任务创建 `fee_page.dart` / `voucher_page.dart` / `confirm_pay_page.dart` 的占位实现。

- [ ] **Step 4: 分析**

```bash
flutter analyze lib
flutter test
```

Expected: 无 error，已有测试仍绿。

- [ ] **Step 5: 提交**

```bash
git add lib/ui lib/data/parking_service.dart
git commit -m "feat: add home plate picker and add-plate form"
```

---

### Task 8: 费用、确认支付、凭证

**Files:**
- Modify: `lib/ui/fee_page.dart`
- Modify: `lib/ui/confirm_pay_page.dart`
- Modify: `lib/ui/voucher_page.dart`

- [ ] **Step 1: 费用页**

替换 `lib/ui/fee_page.dart`：

```dart
import 'package:flutter/material.dart';

import '../core/billing.dart';
import '../core/money.dart';
import '../data/models.dart';
import '../data/parking_service.dart';
import 'confirm_pay_page.dart';
import 'message_page.dart';

class FeePage extends StatelessWidget {
  const FeePage({super.key, required this.service, required this.outcome});

  final ParkingService service;
  final NeedPay outcome;

  String _fmt(DateTime dt) {
    two(int n) => n.toString().padLeft(2, '0');
    return '${dt.year}-${two(dt.month)}-${two(dt.day)} ${two(dt.hour)}:${two(dt.minute)}';
  }

  String _duration(DateTime entry, DateTime now) {
    final d = now.difference(entry);
    final h = d.inHours;
    final m = d.inMinutes.remainder(60);
    return '$h 小时 $m 分';
  }

  Future<void> _pay(BuildContext context) async {
    final now = service.clock.now();
    final amount = Billing.amountFen(
      entryAt: outcome.session.entryAt,
      now: now,
    );
    if (amount == 0) {
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => const MessagePage(
            title: '查询结果',
            message: '当前无需缴费',
          ),
        ),
      );
      return;
    }
    if (!context.mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ConfirmPayPage(
          service: service,
          session: outcome.session,
          amountFen: amount,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = outcome.session;
    final now = service.clock.now();
    return Scaffold(
      appBar: AppBar(title: const Text('待缴费用')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(session.lotName, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Text(session.plateNo, style: Theme.of(context).textTheme.headlineMedium),
            const SizedBox(height: 16),
            Text('入场 ${_fmt(session.entryAt)}'),
            Text('已停 ${_duration(session.entryAt, now)}'),
            const SizedBox(height: 24),
            Text(
              formatYuan(outcome.amountFen),
              style: const TextStyle(
                fontSize: 40,
                fontWeight: FontWeight.w800,
                color: Color(0xFF38BDF8),
              ),
            ),
            const Text('含 15 分钟免费'),
            const Spacer(),
            FilledButton(
              onPressed: () => _pay(context),
              child: const Text('立即缴费'),
            ),
          ],
        ),
      ),
    );
  }
}
```

- [ ] **Step 2: 确认支付页**

替换 `lib/ui/confirm_pay_page.dart`：

```dart
import 'package:flutter/material.dart';

import '../core/money.dart';
import '../data/models.dart';
import '../data/parking_service.dart';
import 'voucher_page.dart';

class ConfirmPayPage extends StatefulWidget {
  const ConfirmPayPage({
    super.key,
    required this.service,
    required this.session,
    required this.amountFen,
  });

  final ParkingService service;
  final ParkingSession session;
  final int amountFen;

  @override
  State<ConfirmPayPage> createState() => _ConfirmPayPageState();
}

class _ConfirmPayPageState extends State<ConfirmPayPage> {
  bool paying = false;

  Future<void> _confirm() async {
    if (paying) return;
    setState(() => paying = true);
    final voucher = await widget.service.pay(widget.session.id);
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (_) => VoucherPage(session: voucher.session),
      ),
      (route) => route.isFirst,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('确认支付')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              formatYuan(widget.amountFen),
              style: const TextStyle(fontSize: 36, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 16),
            const ListTile(
              title: Text('演示钱包'),
              subtitle: Text('余额充足'),
            ),
            const Text('本地模拟支付，不扣真钱'),
            const Spacer(),
            FilledButton(
              onPressed: paying ? null : _confirm,
              child: Text(paying ? '支付中...' : '确认支付'),
            ),
          ],
        ),
      ),
    );
  }
}
```

- [ ] **Step 3: 凭证页**

替换 `lib/ui/voucher_page.dart`：

```dart
import 'package:flutter/material.dart';

import '../data/models.dart';

class VoucherPage extends StatelessWidget {
  const VoucherPage({super.key, required this.session});

  final ParkingSession session;

  String _fmt(DateTime? dt) {
    if (dt == null) return '--';
    two(int n) => n.toString().padLeft(2, '0');
    return '${dt.year}-${two(dt.month)}-${two(dt.day)} ${two(dt.hour)}:${two(dt.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('出场凭证')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Icon(Icons.check_circle, size: 64, color: Color(0xFF38BDF8)),
            const SizedBox(height: 12),
            const Text(
              '缴费成功',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 16),
            const Text(
              '请在 15 分钟内离场，超时将重新计费',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF1E293B),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  Text(session.plateNo, style: const TextStyle(fontSize: 20)),
                  const SizedBox(height: 8),
                  Text('有效至 ${_fmt(session.exitDeadlineAt)}'),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
```

- [ ] **Step 4: 分析与测试**

```bash
flutter analyze lib
flutter test
```

Expected: 无 error，单测全绿。

- [ ] **Step 5: 提交**

```bash
git add lib/ui/fee_page.dart lib/ui/confirm_pay_page.dart lib/ui/voucher_page.dart
git commit -m "feat: add fee, mock pay, and exit voucher screens"
```

---

### Task 9: README 与可安装 APK

**Files:**
- Modify: `README.md`
- Create: `build/app/outputs/flutter-apk/app-release.apk`（构建产物，不提交）

- [ ] **Step 1: 写 README**

替换根目录 `README.md`：

```markdown
# ParkingPay

本地模拟停车缴费。打开 App，选车牌查费，演示钱包支付后给出 15 分钟出场凭证。不连接真实停车场，不扣真钱。

## 演示账号

- `京A88888`：万达广场在场，冷启动立刻查询为 ¥12.00
- `沪B12345`：不在场

## 构建安卓 APK

```bash
flutter pub get
flutter test
flutter build apk --release
```

产物：`build/app/outputs/flutter-apk/app-release.apk`

传到手机后直接安装，或：

```bash
adb install -r build/app/outputs/flutter-apk/app-release.apk
```

## 手工验收

1. 打开可见两辆演示车牌
2. 查京A88888，金额 ¥12.00
3. 支付后出现 15 分钟凭证
4. 马上再查不重复扣款
5. 查沪B12345 提示未查询到在场记录
6. 能添加自己的车牌
```

- [ ] **Step 2: 全量测试**

```bash
flutter test
```

Expected: 全部 PASS。

- [ ] **Step 3: 打 release APK**

若未配置签名，使用 Flutter 默认 debug 签名的 release（仅本机安装）：

```bash
flutter build apk --release
```

Expected: 生成 `build/app/outputs/flutter-apk/app-release.apk`。

- [ ] **Step 4: 提交文档（不要提交 APK 和 build/）**

```bash
git add README.md
git commit -m "docs: add build and install instructions"
```

---

## Self-review

**Spec coverage**

| Spec section | Task |
|--------------|------|
| 2.1 选车牌查费支付凭证 | 7, 8 |
| 2.1 演示数据 | 5 seed |
| 2.2 不做的功能 | 未列入任何任务 |
| 3 四步流程 + 不在场文案 | 7, 8 |
| 4 三模块 + SQLite | 4, 5 |
| 5 三张表字段 | 4 |
| 6 车牌规则与错误文案 | 2, 7 |
| 7 计费与京A88888 冷启动 | 3, 5 reset |
| 8 查询/支付/不重复扣 | 5 |
| 9 演示两辆车 | 5 |
| 10 深色 UI 文案 | 6, 8 |
| 11 异常表 | 5, 7, 8 |
| 12 Flutter + sqflite + APK | 1, 9 |
| 13.1 自动测试 | 2, 3, 5 |
| 13.2 / 14 真机 | 9 |

**Type names locked:** `Plate.tryNormalize`, `Billing.amountFen`, `formatYuan`, `AppClock`, `PlateRecord`, `ParkingSession`, `SessionStatus.inLot/paid`, `QueryOutcome` (`NotInLot`, `NoPaymentNeeded`, `NeedPay`, `ShowVoucher`), `ParkingService.query/pay/addPlate`, `seedIfEmpty`, `resetDemoSessionIfUnpaid`.

**Placeholder scan:** 无 TBD。仓库一律使用 `DatabaseExecutor`。`ParkingService` 含 `query` / `pay` / `addPlate`。
