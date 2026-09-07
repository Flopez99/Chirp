import 'dart:async';

import 'package:chirp/models/bird.dart';
import 'package:chirp/services/bird_api.dart';
import 'package:chirp/utils/bird_repository.dart';
import 'package:flutter_test/flutter_test.dart';

Bird bird(int id, {String? name}) => Bird(
  id: id,
  name: name ?? 'Bird $id',
  scientificName: 'Scientific $id',
  speciesCode: 'code$id',
  commonlySeen: false,
  rarity: 'Common',
  endangered: false,
  conservationStatus: 'Least Concern',
);

void main() {
  test('search always queries the full remote catalogue', () async {
    var searchCalls = 0;
    final repository = BirdRepository.forTesting(
      fetchPage:
          ({int limit = 50, int? cursor}) async => BirdPage(
            items: List.generate(12, (index) => bird(index)),
            nextCursor: null,
          ),
      searchBirds: ({required String query, int limit = 50}) async {
        searchCalls++;
        return [bird(99, name: 'Remote result')];
      },
    );

    await repository.fetchNextPage();
    final results = await repository.searchBirds('Bird');

    expect(searchCalls, 1);
    expect(results.single.name, 'Remote result');
  });

  test('overlapping pages are merged without duplicate birds', () async {
    final repository = BirdRepository.forTesting(
      fetchPage: ({int limit = 50, int? cursor}) async {
        if (cursor == null) {
          return BirdPage(items: [bird(1), bird(2)], nextCursor: 2);
        }
        return BirdPage(items: [bird(2), bird(3)], nextCursor: null);
      },
      searchBirds: ({required String query, int limit = 50}) async => const [],
    );

    await repository.fetchNextPage();
    await repository.fetchNextPage();

    expect(repository.loadedBirds.map((item) => item.id), [1, 2, 3]);
    expect(repository.hasMore, isFalse);
  });

  test('concurrent page requests share one network operation', () async {
    final response = Completer<BirdPage>();
    var pageCalls = 0;
    final repository = BirdRepository.forTesting(
      fetchPage: ({int limit = 50, int? cursor}) {
        pageCalls++;
        return response.future;
      },
      searchBirds: ({required String query, int limit = 50}) async => const [],
    );

    final first = repository.fetchNextPage();
    final second = repository.fetchNextPage();
    response.complete(BirdPage(items: [bird(1)], nextCursor: null));

    await Future.wait([first, second]);
    expect(pageCalls, 1);
    expect(repository.loadedBirds.single.id, 1);
  });

  test('cache JSON round-trip preserves searchable identity fields', () {
    final original = bird(42, name: 'Northern Cardinal');
    final restored = Bird.fromJson(original.toJson());

    expect(restored.id, original.id);
    expect(restored.name, original.name);
    expect(restored.speciesCode, original.speciesCode);
    expect(restored.scientificName, original.scientificName);
  });
}
