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
