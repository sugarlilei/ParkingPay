String formatYuan(int fen) {
  return '¥${(fen / 100).toStringAsFixed(2)}';
}
