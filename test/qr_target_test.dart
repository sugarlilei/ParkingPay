import 'package:flutter_test/flutter_test.dart';
import 'package:parking_pay/core/qr_target.dart';

void main() {
  test('classifies wechat https qr', () {
    final t = parseQr('https://mp.weixin.qq.com/mp/pay?lot=1');
    expect(t.channel, PayChannel.wechat);
    expect(t.canLaunch, isTrue);
  });

  test('classifies weixin scheme', () {
    final t = parseQr('weixin://dl/business/?t=abc');
    expect(t.channel, PayChannel.wechat);
  });

  test('classifies alipay qr', () {
    final t = parseQr('https://qr.alipay.com/fkx123');
    expect(t.channel, PayChannel.alipay);
    expect(t.canLaunch, isTrue);
  });

  test('classifies generic https as browser', () {
    final t = parseQr('https://park.example.com/pay?id=9');
    expect(t.channel, PayChannel.browser);
    expect(t.uri?.host, 'park.example.com');
  });

  test('plain text cannot launch', () {
    final t = parseQr('ABC123');
    expect(t.channel, PayChannel.text);
    expect(t.canLaunch, isFalse);
  });

  test('alipay app uri wraps https qr', () {
    final source = Uri.parse('https://qr.alipay.com/fkx123');
    final uri = alipayAppUri(source);
    expect(uri.scheme, 'alipays');
    expect(uri.host, 'platformapi');
    expect(uri.queryParameters['saId'], '10000007');
    expect(uri.queryParameters['qrcode'], source.toString());
  });

  test('alipay candidates prefer app scheme', () {
    final target = parseQr('https://qr.alipay.com/fkx123');
    final uris = launchCandidates(target, PayChannel.alipay);
    expect(uris.first.scheme, 'alipays');
    expect(uris.last.scheme, 'https');
  });
}
