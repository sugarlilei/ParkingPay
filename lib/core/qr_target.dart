enum PayChannel { wechat, alipay, browser, text }

class QrTarget {
  const QrTarget({
    required this.raw,
    required this.channel,
    this.uri,
  });

  final String raw;
  final PayChannel channel;
  final Uri? uri;

  String get channelLabel {
    switch (channel) {
      case PayChannel.wechat:
        return '微信';
      case PayChannel.alipay:
        return '支付宝';
      case PayChannel.browser:
        return '浏览器缴费页';
      case PayChannel.text:
        return '无法自动打开';
    }
  }

  bool get canLaunch => uri != null;
}

QrTarget parseQr(String raw) {
  final s = raw.trim();
  if (s.isEmpty) {
    return const QrTarget(raw: '', channel: PayChannel.text);
  }

  final lower = s.toLowerCase();
  if (_isWechat(lower)) {
    return QrTarget(raw: s, channel: PayChannel.wechat, uri: _tryParseUri(s));
  }
  if (_isAlipay(lower)) {
    return QrTarget(raw: s, channel: PayChannel.alipay, uri: _tryParseUri(s));
  }

  final uri = _tryParseUri(s);
  if (uri != null && (uri.scheme == 'http' || uri.scheme == 'https')) {
    return QrTarget(raw: s, channel: PayChannel.browser, uri: uri);
  }
  if (uri != null && uri.hasScheme) {
    return QrTarget(raw: s, channel: PayChannel.browser, uri: uri);
  }
  return QrTarget(raw: s, channel: PayChannel.text);
}

bool _isWechat(String lower) {
  return lower.startsWith('weixin://') ||
      lower.startsWith('wxp://') ||
      lower.contains('weixin.qq.com') ||
      lower.contains('wexin.qq.com') ||
      lower.contains('payapp.weixin.qq.com') ||
      lower.contains('wx.tenpay.com') ||
      lower.contains('tenpay.com') ||
      lower.contains('wxaurl.cn') ||
      lower.contains('w.url.cn') ||
      lower.contains('mp.weixin.qq.com');
}

bool _isAlipay(String lower) {
  return lower.startsWith('alipays://') ||
      lower.startsWith('alipay://') ||
      lower.startsWith('alipayqr://') ||
      lower.contains('qr.alipay.com') ||
      lower.contains('d.alipay.com') ||
      lower.contains('t.alipay.com') ||
      lower.contains('render.alipay.com') ||
      lower.contains('maliprod.alipay.com') ||
      lower.contains('mclient.alipay.com') ||
      lower.contains('csz.alipay.com') ||
      lower.contains('tfsimg.alipay.com');
}

Uri? _tryParseUri(String raw) {
  return Uri.tryParse(raw);
}

const plateQueryKeys = [
  'plateNo',
  'plate_no',
  'carNo',
  'car_no',
  'carNum',
  'carNumber',
  'plate',
  'plateNumber',
  'cph',
  'cphm',
  'vehicleNo',
  'carPlate',
  'licensePlate',
];

Map<String, String> _withPlateParams(Map<String, String> source, String plate) {
  final next = <String, String>{};
  var replaced = false;
  for (final entry in source.entries) {
    final isPlateKey = plateQueryKeys.any(
      (key) => key.toLowerCase() == entry.key.toLowerCase(),
    );
    next[entry.key] = isPlateKey ? plate : entry.value;
    if (isPlateKey) replaced = true;
  }
  if (!replaced) {
    next['plateNo'] = plate;
    next['carNo'] = plate;
    next['carNumber'] = plate;
  }
  return next;
}

String _encodeQuery(Map<String, String> params) {
  return Uri(queryParameters: params).query;
}

/// Put the plate into query / hash so the parking pay page can prefill it.
Uri attachPlateToUri(Uri uri, String plate) {
  final scheme = uri.scheme.toLowerCase();
  if ((scheme == 'alipays' || scheme == 'alipay' || scheme == 'alipayqr') &&
      uri.queryParameters['qrcode'] != null) {
    final innerRaw = uri.queryParameters['qrcode']!;
    final inner = Uri.tryParse(innerRaw);
    final q = Map<String, String>.from(uri.queryParameters);
    if (inner != null && inner.hasScheme) {
      q['qrcode'] = attachPlateToUri(inner, plate).toString();
    }
    q['query'] = 'plateNo=$plate&carNo=$plate&carNumber=$plate';
    return uri.replace(queryParameters: q);
  }

  final query = _withPlateParams(uri.queryParameters, plate);
  var fragment = uri.fragment;
  if (fragment.isNotEmpty) {
    if (fragment.contains('?')) {
      final splitAt = fragment.indexOf('?');
      final path = fragment.substring(0, splitAt);
      final fragQuery = Uri.splitQueryString(fragment.substring(splitAt + 1));
      fragment = '$path?${_encodeQuery(_withPlateParams(fragQuery, plate))}';
    } else {
      fragment = '$fragment?${_encodeQuery(_withPlateParams(const {}, plate))}';
    }
  }

  return uri.replace(
    queryParameters: query,
    fragment: fragment.isEmpty ? null : fragment,
  );
}

/// Open a saved QR inside the Alipay app instead of the system browser.
Uri alipayAppUri(Uri source) {
  final scheme = source.scheme.toLowerCase();
  if (scheme == 'alipays' || scheme == 'alipay' || scheme == 'alipayqr') {
    return source;
  }
  return Uri.parse(
    'alipays://platformapi/startapp?saId=10000007&qrcode=${Uri.encodeComponent(source.toString())}&query=${Uri.encodeComponent('plateNo=${source.queryParameters['plateNo'] ?? ''}&carNo=${source.queryParameters['carNo'] ?? ''}&carNumber=${source.queryParameters['carNumber'] ?? ''}')}',
  );
}

Uri alipayQrUri(Uri source) {
  return Uri.parse(
    'alipayqr://platformapi/startapp?saId=10000007&qrcode=${Uri.encodeComponent(source.toString())}',
  );
}

List<Uri> launchCandidates(QrTarget target, PayChannel via, [String? plateNo]) {
  final source = target.uri;
  if (source == null) return const [];
  final prepared = (plateNo == null || plateNo.isEmpty)
      ? source
      : attachPlateToUri(source, plateNo);
  switch (via) {
    case PayChannel.alipay:
      return [alipayAppUri(prepared), alipayQrUri(prepared), prepared];
    case PayChannel.wechat:
      return [prepared];
    case PayChannel.browser:
    case PayChannel.text:
      return [prepared];
  }
}
