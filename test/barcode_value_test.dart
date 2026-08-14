import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:parking_pay/core/barcode_value.dart';

void main() {
  test('prefers rawValue', () {
    expect(
      extractBarcodeValue(const Barcode(rawValue: ' https://a.com ', displayValue: 'x')),
      'https://a.com',
    );
  });

  test('falls back to displayValue', () {
    expect(
      extractBarcodeValue(const Barcode(displayValue: 'weixin://pay')),
      'weixin://pay',
    );
  });

  test('empty barcode is null', () {
    expect(extractBarcodeValue(const Barcode()), isNull);
  });
}
