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

  test('injects only plateNo and keeps lot params', () {
    final uri = attachPlateToUri(
      Uri.parse('https://park.example.com/pay?lot=9&parkName=公司地下'),
      '京A88888',
    );
    expect(uri.queryParameters['lot'], '9');
    expect(uri.queryParameters['parkName'], '公司地下');
    expect(uri.queryParameters['plateNo'], '京A88888');
    expect(uri.queryParameters.containsKey('carNo'), isFalse);
    expect(uri.queryParameters.containsKey('carNumber'), isFalse);
  });

  test('replaces existing plate query key', () {
    final uri = attachPlateToUri(
      Uri.parse('https://park.example.com/pay?carNumber=旧车'),
      '京A88888',
    );
    expect(uri.queryParameters['carNumber'], '京A88888');
    expect(uri.queryParameters.containsKey('plateNo'), isFalse);
  });

  test('injects plate into hash router without dropping parkId', () {
    final uri = attachPlateToUri(
      Uri.parse('https://park.example.com/h5/#/pay?parkId=3'),
      '沪B12345',
    );
    expect(uri.fragment.contains('parkId=3'), isTrue);
    expect(
      uri.fragment.contains('plateNo=%E6%B2%AAB12345') ||
          uri.fragment.contains('plateNo=沪B12345'),
      isTrue,
    );
    expect(uri.fragment.contains('carNo='), isFalse);
    expect(uri.fragment.contains('carNumber='), isFalse);
  });

  test('does not append plate onto a hash that has no query', () {
    final uri = attachPlateToUri(
      Uri.parse('https://park.example.com/h5/#/lot/company'),
      '京A88888',
    );
    expect(uri.fragment, '/lot/company');
    expect(uri.queryParameters['plateNo'], '京A88888');
  });

  test('alipay launch url carries plate in qrcode only', () {
    final target = parseQr('https://park.example.com/pay?lot=9');
    final launched = launchCandidates(target, PayChannel.alipay, '京A88888').first;
    expect(launched.queryParameters['qrcode'], contains('plateNo='));
    expect(launched.queryParameters['qrcode'], contains('A88888'));
    expect(launched.queryParameters['qrcode'], contains('lot=9'));
    expect(launched.queryParameters['qrcode'], isNot(contains('carNo=')));
    expect(launched.queryParameters.containsKey('query'), isFalse);
  });

  test('alipay wrapper does not overwrite mini-program query', () {
    final wrapped = Uri.parse(
      'alipays://platformapi/startapp?saId=10000007&qrcode=${Uri.encodeComponent('https://park.example.com/pay?lot=9')}&query=parkId%3D9',
    );
    final uri = attachPlateToUri(wrapped, '京A88888');
    expect(uri.queryParameters['query'], 'parkId=9');
    expect(uri.queryParameters['qrcode'], contains('plateNo='));
    expect(uri.queryParameters['qrcode'], contains('lot=9'));
  });
}
