import 'package:hive_flutter/hive_flutter.dart';

class BirdCache {
  static bool _initialized = false;
  static Future<void>? _initialization;

  static const String _indexBox = 'bird_index_box';
  static const String _entryPrefix = 'bird:';

  /// Initialize Hive and open boxes. Safe to call multiple times.
  static Future<void> init() {
    if (_initialized) return Future.value();
    return _initialization ??= _initialize();
  }

  static Future<void> _initialize() async {
    await Hive.initFlutter();
    final box = await Hive.openBox(_indexBox);

    // Migrate the previous single-list cache in place. Per-bird keys let page
    // writes update only the birds that changed instead of rewriting an
    // increasingly large 11k-item list after every request.
    final legacy = box.get('index');
    if (legacy is List) {
      final entries = <String, dynamic>{};
      for (final value in legacy) {
        if (value is! Map) continue;
        final bird = Map<String, dynamic>.from(value);
        final key = _keyFor(bird);
        if (key != null) entries[key] = bird;
      }
      if (entries.isNotEmpty) await box.putAll(entries);
      await box.delete('index');
    }
    _initialized = true;
  }

  static Future<List<dynamic>> readIndex() async {
    if (!_initialized) await init();
    final box = Hive.box(_indexBox);
    final birds = <Map<String, dynamic>>[];
    for (final key in box.keys) {
      if (key is! String || !key.startsWith(_entryPrefix)) continue;
      final value = box.get(key);
      if (value is Map) birds.add(Map<String, dynamic>.from(value));
    }
    birds.sort(
      (a, b) => ((a['id'] as num?)?.toInt() ?? 0).compareTo(
        (b['id'] as num?)?.toInt() ?? 0,
      ),
    );
    return birds;
  }

  static Future<void> upsertBirds(Iterable<Map<String, dynamic>> birds) async {
    if (!_initialized) await init();
    final box = Hive.box(_indexBox);
    final entries = <String, dynamic>{};
    for (final bird in birds) {
      final key = _keyFor(bird);
      if (key != null) entries[key] = bird;
    }
    if (entries.isNotEmpty) await box.putAll(entries);
  }

  static String? _keyFor(Map<String, dynamic> bird) {
    final id = bird['id'];
    if (id != null) return '$_entryPrefix$id';
    final speciesCode = bird['speciesCode'] ?? bird['code'];
    return speciesCode == null ? null : '$_entryPrefix$speciesCode';
  }
}
