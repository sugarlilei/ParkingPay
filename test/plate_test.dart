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
