import 'dart:async';

import 'package:chirp/services/bird_api.dart';

import '../models/bird.dart';
import 'bird_cache.dart';

typedef BirdPageFetcher = Future<BirdPage> Function({int limit, int? cursor});
typedef BirdSearcher =
    Future<List<Bird>> Function({required String query, int limit});
typedef ScientificNameFetcher = Future<Bird?> Function(String scientificName);
typedef SpeciesCodeFetcher = Future<Bird?> Function(String speciesCode);

class BirdRepository {
  static final BirdRepository _instance = BirdRepository._internal();

  factory BirdRepository() => _instance;

  BirdRepository._internal()
    : _fetchPage = BirdApiService.fetchBirdsPage,
      _searchRemote = BirdApiService.searchBirds,
      _fetchByScientificName = BirdApiService.fetchBirdByScientificName,
      _fetchBySpeciesCode = BirdApiService.fetchBirdBySpeciesCode,
      _usePersistentCache = true;

  /// Creates an isolated repository for unit tests without touching Hive.
  BirdRepository.forTesting({
    required BirdPageFetcher fetchPage,
    required BirdSearcher searchBirds,
    ScientificNameFetcher? fetchByScientificName,
    SpeciesCodeFetcher? fetchBySpeciesCode,
  }) : _fetchPage = fetchPage,
       _searchRemote = searchBirds,
       _fetchByScientificName = fetchByScientificName ?? _missingScientificName,
       _fetchBySpeciesCode = fetchBySpeciesCode ?? _missingSpeciesCode,
       _usePersistentCache = false;

  final BirdPageFetcher _fetchPage;
  final BirdSearcher _searchRemote;
  final ScientificNameFetcher _fetchByScientificName;
  final SpeciesCodeFetcher _fetchBySpeciesCode;
  final bool _usePersistentCache;

  final Map<int, Bird> _loadedById = {};
  final List<int> _loadedOrder = [];
  final Map<String, Bird> _byScientificName = {};
  final Map<String, Bird> _detailsBySpeciesCode = {};

  final StreamController<List<Bird>> _birdsStreamController =
      StreamController<List<Bird>>.broadcast();

  Future<List<Bird>>? _pageLoadFuture;
  Future<void>? _cacheLoadFuture;
  Completer<List<Bird>>? _loadAllCompleter;
  bool _allLoaded = false;
  bool _backgroundLoaderRunning = false;
  int? _nextCursor;

  Stream<List<Bird>> get birdsStream => _birdsStreamController.stream;
  List<Bird> get loadedBirds => List.unmodifiable(_currentBirds);
  bool get hasMore => !_allLoaded;
  int? get nextCursor => _nextCursor;

  List<Bird> get _currentBirds =>
      _loadedOrder.map((id) => _loadedById[id]!).toList(growable: false);

  Future<void> loadCachedIndex() {
    if (!_usePersistentCache) return Future.value();
    return _cacheLoadFuture ??= _loadCachedIndex();
  }

  Future<void> _loadCachedIndex() async {
    await BirdCache.init();
    final cached = await BirdCache.readIndex();
    final birds = <Bird>[];
    for (final value in cached) {
      if (value is! Map) continue;
      final map = Map<String, dynamic>.from(value);
      try {
        birds.add(Bird.fromJson(map));
      } catch (_) {
        birds.add(Bird.simpleFromMap(map));
      }
    }
    if (_mergeLoaded(birds)) _emitSnapshot();
  }

  Future<List<Bird>> fetchNextPage({int limit = 50}) async {
    if (_allLoaded) return const [];
    final activeLoad = _pageLoadFuture;
    if (activeLoad != null) return activeLoad;

    final load = _fetchAndMergePage(limit);
    _pageLoadFuture = load;
    try {
      return await load;
    } finally {
      if (identical(_pageLoadFuture, load)) _pageLoadFuture = null;
    }
  }

  Future<List<Bird>> _fetchAndMergePage(int limit) async {
    final page = await _fetchPage(limit: limit, cursor: _nextCursor);

    // Advance the cursor before slower local persistence work.
    _nextCursor = page.nextCursor;
    if (_nextCursor == null) _allLoaded = true;

    if (_mergeLoaded(page.items)) _emitSnapshot();

    if (_usePersistentCache && page.items.isNotEmpty) {
      try {
        await BirdCache.upsertBirds(page.items.map((bird) => bird.toJson()));
      } catch (_) {
        // A cache failure must never make network data unavailable to the UI.
      }
    }
    return page.items;
  }

  bool _mergeLoaded(Iterable<Bird> birds) {
    var changed = false;
    for (final bird in birds) {
      if (!_loadedById.containsKey(bird.id)) {
        _loadedOrder.add(bird.id);
      }
      if (!identical(_loadedById[bird.id], bird)) changed = true;
      _loadedById[bird.id] = bird;
      _byScientificName[bird.scientificName] = bird;
    }
    return changed;
  }

  void _emitSnapshot() {
    if (!_birdsStreamController.isClosed) {
      _birdsStreamController.add(_currentBirds);
    }
  }

  void startBackgroundLoad({
    int pageSize = 100,
    Duration betweenPages = const Duration(seconds: 1),
  }) {
    if (_backgroundLoaderRunning) return;
    _backgroundLoaderRunning = true;
    () async {
      try {
        await loadCachedIndex();
        while (!_allLoaded) {
          await fetchNextPage(limit: pageSize);
          await Future<void>.delayed(betweenPages);
        }
      } finally {
        _backgroundLoaderRunning = false;
      }
    }();
  }

  /// Compatibility path for features that genuinely require every bird.
  Future<List<Bird>> getBirds({int pageSize = 200}) async {
    if (_allLoaded) return loadedBirds;
    if (_loadAllCompleter != null) return _loadAllCompleter!.future;

    final completer = Completer<List<Bird>>();
    _loadAllCompleter = completer;
    try {
      await loadCachedIndex();
      while (!_allLoaded) {
        await fetchNextPage(limit: pageSize);
      }
      completer.complete(loadedBirds);
      return loadedBirds;
    } catch (error, stackTrace) {
      completer.completeError(error, stackTrace);
      rethrow;
    } finally {
      _loadAllCompleter = null;
    }
  }

  Future<Bird?> getBirdBySpeciesCodeAsync(String code) async {
    final cached = _detailsBySpeciesCode[code];
    if (cached != null) return cached;

    final bird = await _fetchBySpeciesCode(code);
    if (bird != null) {
      _detailsBySpeciesCode[bird.speciesCode] = bird;
      _byScientificName[bird.scientificName] = bird;
    }
    return bird;
  }

  Bird getBirdByScientificName(String scientificName) {
    final bird = _byScientificName[scientificName];
    if (bird == null) {
      throw Exception("Bird '$scientificName' is not cached.");
    }
    return bird;
  }

  Future<Bird?> getBirdByScientificNameAsync(String scientificName) async {
    for (final bird in _detailsBySpeciesCode.values) {
      if (bird.scientificName == scientificName) return bird;
    }

    final bird = await _fetchByScientificName(scientificName);
    if (bird != null) {
      _detailsBySpeciesCode[bird.speciesCode] = bird;
      _byScientificName[bird.scientificName] = bird;
    }
    return bird;
  }

  /// Always asks the backend for non-empty queries so results cover the full
  /// database, not just whichever catalogue pages are currently in memory.
  Future<List<Bird>> searchBirds(String query, {int limit = 50}) async {
    final normalized = query.trim();
    if (normalized.isEmpty) return loadedBirds;

    final remote = await _searchRemote(query: normalized, limit: limit);
    for (final bird in remote) {
      _byScientificName[bird.scientificName] = bird;
    }
    return remote;
  }

  void clearCache() {
    _loadedById.clear();
    _loadedOrder.clear();
    _byScientificName.clear();
    _detailsBySpeciesCode.clear();
    _pageLoadFuture = null;
    _cacheLoadFuture = null;
    _loadAllCompleter = null;
    _allLoaded = false;
    _nextCursor = null;
  }

  static Future<Bird?> _missingScientificName(String _) async => null;
  static Future<Bird?> _missingSpeciesCode(String _) async => null;
}
