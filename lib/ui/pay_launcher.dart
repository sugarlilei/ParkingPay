import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/qr_target.dart';

Future<String> launchLotPay({
  required String qrRaw,
  required String plateNo,
  required PayChannel via,
}) async {
  await Clipboard.setData(ClipboardData(text: plateNo));
  final target = parseQr(qrRaw);
  final uris = launchCandidates(target, via, plateNo);
  if (uris.isEmpty) {
    throw const FormatException('这个出场码不是链接，无法自动打开。请重新绑定，或改用粘贴链接。');
  }

  Object? lastError;
  for (final uri in uris) {
    try {
      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (ok) {
        final app = via == PayChannel.alipay ? '支付宝' : via == PayChannel.wechat ? '微信' : '缴费页';
        return '已带上车牌 $plateNo 打开$app。若页面没自动填上，可直接粘贴。';
      }
    } catch (e) {
      lastError = e;
    }
  }
  throw FormatException(
    '打不开${via == PayChannel.alipay ? '支付宝' : via == PayChannel.wechat ? '微信' : '缴费页'}。请确认已安装对应 App。${lastError == null ? '' : ' ($lastError)'}',
  );
}
