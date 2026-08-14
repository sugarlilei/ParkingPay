import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/qr_target.dart';

Future<String> launchLotPay({
  required String qrRaw,
  required String plateNo,
}) async {
  await Clipboard.setData(ClipboardData(text: plateNo));
  final target = parseQr(qrRaw);
  if (!target.canLaunch || target.uri == null) {
    throw const FormatException('这个出场码不是链接，无法自动打开。二维码原文已复制，可到微信里粘贴或重新扫码绑定。');
  }
  final ok = await launchUrl(
    target.uri!,
    mode: LaunchMode.externalApplication,
  );
  if (!ok) {
    throw FormatException('打不开${target.channelLabel}，请确认已安装微信或支付宝。');
  }
  return '车牌 $plateNo 已复制。正在打开${target.channelLabel}缴费页，如需填车牌可直接粘贴。';
}
