import 'dart:convert';
import 'package:flutter/foundation.dart';
import '../utils/bird_parser_isolate.dart';
import 'package:chirp/config/api_config.dart';
import 'package:http/http.dart' as http;
import '../models/bird.dart';

class BirdApiService {
  static const _timeout = Duration(seconds: 20);

  static Future<BirdPage> fetchBirdsPage({int limit = 50, int? cursor}) async {
    final params = <String, String>{'limit': '$limit'};
    if (cursor != null) params['cursor'] = '$cursor';

    final uri = ApiConfig.uri("/birds").replace(queryParameters: params);

    final response = await http.get(uri).timeout(_timeout);

    if (response.statusCode == 200) {
      // Offload JSON decoding and extraction to an isolate to reduce main-thread
      // CPU work for large payloads.
      final parsed = await compute(parseItemsFromJsonString, response.body);
      // `parsed` is [items, nextCursor]
      final List<dynamic> items = parsed[0] as List<dynamic>;
      final nextCursor = parsed[1];

      return BirdPage(
        items: items.map((j) => Bird.fromJson(j)).toList(),
        nextCursor: nextCursor == null ? null : (nextCursor as num).toInt(),
      );
    } else {
      throw Exception(
        'Failed to load birds: ${response.statusCode} ${response.body}',
      );
    }
  }

  static Future<Bird?> fetchBirdByScientificName(String scientificName) async {
    final uri = ApiConfig.uri(
      "/birds/lookup",
    ).replace(queryParameters: {'scientific': scientificName});

    final response = await http.get(uri).timeout(_timeout);

    if (response.statusCode == 200) {
      return Bird.fromJson(jsonDecode(response.body));
    }
    if (response.statusCode == 404) return null;
    throw Exception('Failed to lookup bird');
  }

  static Future<Bird?> fetchBirdBySpeciesCode(String speciesCode) async {
    final encodedCode = Uri.encodeComponent(speciesCode);
    final response = await http
        .get(ApiConfig.uri('/birds/by-species/$encodedCode'))
        .timeout(_timeout);
    if (response.statusCode == 200) {
      return Bird.fromJson(jsonDecode(response.body));
    }
    if (response.statusCode == 404) return null;
    throw Exception(
      'Failed to fetch bird: ${response.statusCode} ${response.body}',
    );
  }

  static Future<List<Bird>> searchBirds({
    required String query,
    int limit = 50,
  }) async {
    final params = <String, String>{'q': query, 'limit': '$limit'};
    final uri = ApiConfig.uri('/birds/search').replace(queryParameters: params);
    final response = await http.get(uri).timeout(_timeout);
    if (response.statusCode == 200) {
      final List<dynamic> parsed = jsonDecode(response.body) as List<dynamic>;
      return parsed.map((e) => Bird.fromJson(e)).toList();
    }
    throw Exception('Search failed: ${response.statusCode} ${response.body}');
  }
}

class BirdPage {
  final List<Bird> items;
  final int? nextCursor;
  BirdPage({required this.items, required this.nextCursor});
}
