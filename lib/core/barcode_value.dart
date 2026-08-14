import 'dart:convert';

import 'package:mobile_scanner/mobile_scanner.dart';

String? extractBarcodeValue(Barcode barcode) {
  final raw = barcode.rawValue?.trim();
  if (raw != null && raw.isNotEmpty) return raw;

  final display = barcode.displayValue?.trim();
  if (display != null && display.isNotEmpty) return display;

  final bookmark = barcode.url;
  final url = bookmark?.url.trim();
  if (url != null && url.isNotEmpty) return url;

  final bytes = barcode.rawBytes;
  if (bytes != null && bytes.isNotEmpty) {
    try {
      final decoded = utf8.decode(bytes, allowMalformed: true).trim();
      if (decoded.isNotEmpty) return decoded;
    } catch (_) {}
  }
  return null;
}

String? extractFirstBarcode(Iterable<Barcode> barcodes) {
  for (final barcode in barcodes) {
    final value = extractBarcodeValue(barcode);
    if (value != null && value.isNotEmpty) return value;
  }
  return null;
}
