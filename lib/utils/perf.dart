class Perf {
  static late final DateTime _start;
  static void start() => _start = DateTime.now();
  static int elapsedMs() => DateTime.now().difference(_start).inMilliseconds;
}
