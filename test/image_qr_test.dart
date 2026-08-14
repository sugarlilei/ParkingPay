import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:parking_pay/core/image_qr.dart';
import 'package:qr/qr.dart';

void main() {
  test('zxing decodes a generated parking pay qr image', () {
    const payload = 'https://park.example.com/pay?lot=office';
    final qr = QrCode(
      payload: QrPayload.fromString(payload),
      errorCorrectLevel: QrErrorCorrectLevel.medium,
    );
    final qrImage = QrImage(qr);
    const scale = 10;
    final image = img.Image(
      width: qrImage.moduleCount * scale,
      height: qrImage.moduleCount * scale,
    );
    img.fill(image, color: img.ColorRgb8(255, 255, 255));
    for (var y = 0; y < qrImage.moduleCount; y++) {
      for (var x = 0; x < qrImage.moduleCount; x++) {
        if (!qrImage.isDark(y, x)) continue;
        img.fillRect(
          image,
          x1: x * scale,
          y1: y * scale,
          x2: (x + 1) * scale - 1,
          y2: (y + 1) * scale - 1,
          color: img.ColorRgb8(0, 0, 0),
        );
      }
    }

    expect(decodeQrWithZxing(img.encodePng(image)), payload);
  });
}
