import 'dart:io';
import 'dart:typed_data';

import 'package:google_mlkit_barcode_scanning/google_mlkit_barcode_scanning.dart'
    as mlkit;
import 'package:image/image.dart' as img;
import 'package:zxing2/qrcode.dart';

/// Decode a QR from a photo. Tries on-device ML Kit, then ZXing at several sizes.
Future<String?> decodeQrFromFile(String path) async {
  final fromMlkit = await _decodeWithMlKit(path);
  if (fromMlkit != null) return fromMlkit;

  final bytes = await File(path).readAsBytes();
  return decodeQrWithZxing(bytes);
}

String? decodeQrWithZxing(Uint8List bytes) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) return null;
  img.Image image = img.bakeOrientation(decoded);

  for (final width in <int?>[null, 1600, 1200, 800, 400]) {
    final candidate = width == null || image.width <= width
        ? image
        : img.copyResize(image, width: width);
    final text = _zxingRead(candidate) ?? _zxingRead(img.invert(candidate.clone()));
    if (text != null && text.trim().isNotEmpty) return text.trim();
  }
  return null;
}

Future<String?> _decodeWithMlKit(String path) async {
  final scanner = mlkit.BarcodeScanner(
    formats: [mlkit.BarcodeFormat.qrCode, mlkit.BarcodeFormat.all],
  );
  try {
    final barcodes = await scanner.processImage(
      mlkit.InputImage.fromFilePath(path),
    );
    for (final barcode in barcodes) {
      final raw = barcode.rawValue?.trim();
      if (raw != null && raw.isNotEmpty) return raw;
      final display = barcode.displayValue?.trim();
      if (display != null && display.isNotEmpty) return display;
    }
  } catch (_) {
    return null;
  } finally {
    await scanner.close();
  }
  return null;
}

String? _zxingRead(img.Image image) {
  final rgba = image.convert(numChannels: 4);
  final pixels = Int32List(rgba.width * rgba.height);
  var i = 0;
  for (final pixel in rgba) {
    final a = pixel.a.toInt();
    final r = pixel.r.toInt();
    final g = pixel.g.toInt();
    final b = pixel.b.toInt();
    pixels[i++] = (a << 24) | (r << 16) | (g << 8) | b;
  }
  final source = RGBLuminanceSource(rgba.width, rgba.height, pixels);
  final hints = DecodeHints()
    ..put(DecodeHintType.tryHarder)
    ..put(DecodeHintType.possibleFormats, [BarcodeFormat.qrCode]);
  try {
    final result = QRCodeReader().decode(
      BinaryBitmap(HybridBinarizer(source)),
      hints: hints,
    );
    return result.text;
  } catch (_) {
    return null;
  }
}
