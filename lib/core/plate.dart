class Plate {
  static const provinces = '京津沪渝冀豫云辽黑湘皖鲁新苏浙赣鄂桂甘晋蒙陕吉闽贵粤川青藏宁琼';

  static String? tryNormalize(String raw) {
    final s = raw
        .trim()
        .replaceAll(RegExp(r'[\s·.\-]'), '')
        .toUpperCase();
    if (s.length != 7 && s.length != 8) return null;
    if (!provinces.contains(s.substring(0, 1))) return null;
    if (!RegExp(r'^[A-Z]$').hasMatch(s.substring(1, 2))) return null;
    final rest = s.substring(2);
    if (!RegExp(r'^[A-Z0-9]+$').hasMatch(rest)) return null;
    if (s.length == 7 && rest.length != 5) return null;
    if (s.length == 8 && rest.length != 6) return null;
    return s;
  }
}
