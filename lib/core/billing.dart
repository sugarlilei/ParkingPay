class Billing {
  static const free = Duration(minutes: 15);
  static const fenPerHour = 600;
  static const capFen = 4000;

  static int amountFen({required DateTime entryAt, required DateTime now}) {
    final parkedMs = now.difference(entryAt).inMilliseconds;
    final billableMs = parkedMs - free.inMilliseconds;
    if (billableMs <= 0) return 0;
    final hours = (billableMs / Duration.millisecondsPerHour).ceil();
    final fen = hours * fenPerHour;
    return fen > capFen ? capFen : fen;
  }
}
