import 'package:chirp/config/api_config.dart';
import '../models/bird_sighting.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;

class SightingRepository {
  static String? _token;

  static void setSession(String? token) => _token = token;

  static Map<String, String> get _headers {
    final token = _token;
    if (token == null || token.isEmpty) {
      throw StateError('Sign in to access your sightings.');
    }
    return {'Authorization': 'Bearer $token', 'Content-Type': 'application/json'};
  }

  static Future<List<BirdSighting>> fetchSightings({String? userId}) async {
    final uri = ApiConfig.uri("/sightings").replace(
      queryParameters: userId != null ? {'user_id': userId.toString()} : null,
    );

    final response = await http.get(uri, headers: _headers);

    if (response.statusCode == 200) {
      final List<dynamic> jsonData = jsonDecode(response.body);
      return jsonData.map((json) => BirdSighting.fromJson(json)).toList();
    } else {
      throw Exception('Failed to load sightings');
    }
  }

  static Future<BirdSighting> addSighting(BirdSighting sighting) async {
    final body = jsonEncode(sighting.toJson());

    final response = await http.post(
      ApiConfig.uri("/sightings/add"),
      headers: _headers,
      body: body,
    );

    if (response.statusCode == 201) {
      return BirdSighting.fromJson(jsonDecode(response.body));
    } else {
      throw Exception('Failed to add sighting');
    }
  }
}
