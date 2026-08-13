class AppClock {
  AppClock([DateTime Function()? nowFn]) : _nowFn = nowFn ?? DateTime.now;

  final DateTime Function() _nowFn;

  DateTime now() => _nowFn();
}
