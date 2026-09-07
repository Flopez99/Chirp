import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../models/bird.dart';
import 'bird_detail_page.dart'; // Create this next
import '../utils/bird_repository.dart';

class BirdCataloguePage extends StatefulWidget {
  const BirdCataloguePage({super.key});

  @override
  State<BirdCataloguePage> createState() => _BirdCataloguePageState();
}

class _BirdCataloguePageState extends State<BirdCataloguePage> {
  List<Bird> _birds = [];
  List<Bird> _displayedBirds = [];
  StreamSubscription<List<Bird>>? _birdsSub;
  final ScrollController _scrollController = ScrollController();
  final Set<String> trackedBirds = {};
  final TextEditingController _searchController = TextEditingController();
  final Set<String> _selectedFamilies = {};
  bool _showFilters = false;
  bool _initialLoadComplete = false;
  bool _isSearching = false;
  String? _loadError;
  Timer? _searchDebounce;
  int _searchGeneration = 0;

  @override
  void initState() {
    super.initState();
    // Repository emissions are deduplicated snapshots, so revisiting this
    // screen cannot append the same cached/page birds multiple times.
    _birdsSub = BirdRepository().birdsStream.listen((birds) {
      if (!mounted) return;
      setState(() {
        _birds = birds;
        if (_searchController.text.trim().isEmpty) {
          _displayedBirds = birds;
        }
      });
    });
    _loadInitialBirds();

    _scrollController.addListener(() {
      if (_searchController.text.trim().isNotEmpty) return;
      final pos = _scrollController.position;
      if (pos.maxScrollExtent <= 0) return;
      if (pos.pixels >= (pos.maxScrollExtent - 200)) {
        // Near end; request next page if available
        if (BirdRepository().hasMore) {
          BirdRepository()
              .fetchNextPage(limit: 100)
              .catchError((_) => <Bird>[]);
        }
      }
    });
    _searchController.addListener(_onSearchChanged);
  }

  Future<void> _loadInitialBirds() async {
    final repository = BirdRepository();
    try {
      await repository.loadCachedIndex();
      if (mounted && repository.loadedBirds.isNotEmpty) {
        setState(() {
          _birds = repository.loadedBirds;
          _displayedBirds = repository.loadedBirds;
        });
      }
      await repository.fetchNextPage(limit: 100);
    } catch (_) {
      if (mounted) {
        setState(() => _loadError = 'Could not load the bird catalogue.');
      }
    } finally {
      if (mounted) setState(() => _initialLoadComplete = true);
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchDebounce?.cancel();
    _birdsSub?.cancel();
    _scrollController.dispose();
    super.dispose();
  }

  void _onSearchChanged() {
    _searchDebounce?.cancel();
    final generation = ++_searchGeneration;
    final q = _searchController.text.trim();
    if (q.isEmpty) {
      setState(() {
        _isSearching = false;
        _displayedBirds = List<Bird>.from(_birds);
      });
      return;
    }

    _searchDebounce = Timer(const Duration(milliseconds: 300), () async {
      final qLower = q.toLowerCase();
      final local =
          _birds.where((b) {
            return b.name.toLowerCase().contains(qLower) ||
                b.scientificName.toLowerCase().contains(qLower) ||
                b.speciesCode.toLowerCase().contains(qLower);
          }).toList();

      if (!mounted || generation != _searchGeneration) return;
      setState(() {
        _displayedBirds = local;
        _isSearching = true;
      });

      try {
        final remote = await BirdRepository().searchBirds(q, limit: 200);
        if (!mounted || generation != _searchGeneration) return;
        setState(() {
          _displayedBirds = remote;
          _isSearching = false;
        });
      } catch (_) {
        if (!mounted || generation != _searchGeneration) return;
        setState(() {
          _displayedBirds = local;
          _isSearching = false;
        });
      }
    });
  }

  void toggleTracked(Bird bird) {
    setState(() {
      if (trackedBirds.contains(bird.scientificName)) {
        trackedBirds.remove(bird.scientificName);
      } else {
        trackedBirds.add(bird.scientificName);
      }
    });
  }

  bool isTracked(Bird bird) => trackedBirds.contains(bird.scientificName);

  List<Bird> _filterBirds(List<Bird> birds) {
    // Apply only family filters here. Search is performed by _onSearchChanged
    // which sets `_displayedBirds` to either local or remote results.
    return birds.where((bird) {
      final matchesFamily =
          _selectedFamilies.isEmpty ||
          (bird.family != null && _selectedFamilies.contains(bird.family));
      return matchesFamily;
    }).toList();
  }

  Set<String> _getUniqueFamilies(List<Bird> birds) {
    return birds
        .where((b) => b.family != null && b.family!.isNotEmpty)
        .map((b) => b.family!)
        .toSet();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Bird Catalogue')),
      body: Column(
        children: [
          // Search and Filter Header
          Padding(
            padding: const EdgeInsets.all(12.0),
            child: Column(
              children: [
                // Search Bar
                TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: 'Search by name or species...',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon:
                        _searchController.text.isNotEmpty
                            ? IconButton(
                              icon: const Icon(Icons.clear),
                              onPressed: () {
                                _searchController.clear();
                                setState(() {});
                              },
                            )
                            : null,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    contentPadding: const EdgeInsets.symmetric(vertical: 8),
                  ),
                ),
                if (_isSearching) const LinearProgressIndicator(minHeight: 2),
                const SizedBox(height: 12),
                // Filter Toggle Button
                Row(
                  children: [
                    IconButton(
                      icon: Icon(
                        _showFilters
                            ? Icons.filter_list
                            : Icons.filter_list_outlined,
                      ),
                      onPressed: () {
                        setState(() {
                          _showFilters = !_showFilters;
                        });
                      },
                    ),
                    Text(
                      'Filters',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    if (_selectedFamilies.isNotEmpty)
                      Chip(
                        label: Text(_selectedFamilies.length.toString()),
                        onDeleted: () {
                          setState(() {
                            _selectedFamilies.clear();
                          });
                        },
                      ),
                  ],
                ),
                // Filter Options
                if (_showFilters)
                  Padding(
                    padding: const EdgeInsets.only(top: 8.0),
                    child: Builder(
                      builder: (context) {
                        if (_birds.isEmpty) return const SizedBox();
                        final uniqueFamilies =
                            _getUniqueFamilies(_birds).toList()..sort();
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Family',
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 8),
                            SizedBox(
                              height: 36,
                              child: ListView(
                                scrollDirection: Axis.horizontal,
                                children:
                                    uniqueFamilies.map((family) {
                                      final isSelected = _selectedFamilies
                                          .contains(family);
                                      return Padding(
                                        padding: const EdgeInsets.only(
                                          right: 8.0,
                                        ),
                                        child: FilterChip(
                                          label: Text(family),
                                          selected: isSelected,
                                          onSelected: (selected) {
                                            setState(() {
                                              if (selected) {
                                                _selectedFamilies.add(family);
                                              } else {
                                                _selectedFamilies.remove(
                                                  family,
                                                );
                                              }
                                            });
                                          },
                                        ),
                                      );
                                    }).toList(),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
          // Bird List
          Expanded(
            child:
                !_initialLoadComplete &&
                        _birds.isEmpty &&
                        _displayedBirds.isEmpty
                    ? const Center(child: CircularProgressIndicator())
                    : _birds.isEmpty &&
                        _searchController.text.trim().isEmpty &&
                        _loadError != null
                    ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(_loadError!),
                          const SizedBox(height: 8),
                          TextButton(
                            onPressed: () {
                              setState(() {
                                _initialLoadComplete = false;
                                _loadError = null;
                              });
                              _loadInitialBirds();
                            },
                            child: const Text('Retry'),
                          ),
                        ],
                      ),
                    )
                    : _buildBirdList(),
          ),
        ],
      ),
    );
  }

  Widget _buildBirdList() {
    final isSearching = _searchController.text.trim().isNotEmpty;
    final source = isSearching ? _displayedBirds : _birds;
    final filteredBirds = _filterBirds(source);

    if (filteredBirds.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.search_off, size: 48, color: Colors.grey),
            const SizedBox(height: 16),
            Text(
              'No birds found matching your search',
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(color: Colors.grey),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      itemCount: filteredBirds.length,
      controller: _scrollController,
      itemExtent: 80,
      cacheExtent: 300,
      itemBuilder: (context, index) {
        final bird = filteredBirds[index];
        return RepaintBoundary(
          child: ListTile(
            onTap: () => _openBirdDetails(bird),
            leading: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: _buildBirdThumbnail(bird),
            ),
            title: Text(bird.name),
            subtitle: Text(bird.scientificName),
            trailing: Text(
              bird.rarity,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        );
      },
    );
  }

  Future<void> _openBirdDetails(Bird summary) async {
    try {
      final bird =
          await BirdRepository().getBirdBySpeciesCodeAsync(
            summary.speciesCode,
          ) ??
          summary;
      if (!mounted) return;
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => BirdDetailPage(bird: bird)),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not load bird details.')),
      );
    }
  }

  Widget _buildBirdThumbnail(Bird bird) {
    if (bird.photoUrl == null) {
      return const Icon(Icons.image_not_supported, size: 40);
    }
    if (bird.photoUrl!.startsWith('http')) {
      if (kIsWeb) {
        return Image.network(
          bird.photoUrl!,
          width: 60,
          height: 60,
          fit: BoxFit.cover,
          loadingBuilder: (context, child, progress) {
            if (progress == null) return child;
            return Container(
              width: 60,
              height: 60,
              color: Colors.grey.shade200,
            );
          },
          errorBuilder:
              (context, error, stackTrace) =>
                  const Icon(Icons.broken_image, size: 40),
        );
      } else {
        return CachedNetworkImage(
          imageUrl: bird.photoUrl!,
          width: 60,
          height: 60,
          fit: BoxFit.cover,
          placeholder:
              (context, url) =>
                  Container(width: 60, height: 60, color: Colors.grey.shade200),
          errorWidget:
              (context, url, error) => const Icon(Icons.broken_image, size: 40),
        );
      }
    }
    return Image.asset(
      bird.photoUrl!,
      width: 60,
      height: 60,
      fit: BoxFit.cover,
    );
  }
}
