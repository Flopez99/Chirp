import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' show Rect;

import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';

import '../config/api_config.dart';

class BirdIdentificationApi {
  static Future<Map<String, dynamic>> identify({
    required Uint8List image,
    DateTime? sightingDate,
    Rect? birdCrop,
    String? filename,
    double? latitude,
    double? longitude,
    String? locationName,
    http.Client? client,
  }) async {
    final connection = client ?? http.Client();
    try {
      final request = http.MultipartRequest(
        'POST',
        ApiConfig.uri('/identify-bird'),
      );
      if (sightingDate != null) {
        request.fields['sightingDate'] = DateFormat(
          'yyyy-MM-dd',
        ).format(sightingDate);
      }
      if (birdCrop != null) {
        request.fields['birdCrop'] = jsonEncode([
          birdCrop.left,
          birdCrop.top,
          birdCrop.right,
          birdCrop.bottom,
        ]);
      }
      if (latitude != null && longitude != null) {
        request.fields['latitude'] = latitude.toStringAsFixed(2);
        request.fields['longitude'] = longitude.toStringAsFixed(2);
        if (locationName != null && locationName != 'Unknown Location') {
          request.fields['locationName'] = locationName;
        }
      }
      request.files.add(
        http.MultipartFile.fromBytes(
          'image',
          image,
          filename: filename ?? 'bird_photo.jpg',
        ),
      );
      final response = await (() async {
        final stream = await connection.send(request);
        return http.Response.fromStream(stream);
      })().timeout(const Duration(seconds: 90));
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode != 200) {
        throw Exception(data['error'] ?? 'Could not identify bird');
      }
      return data;
    } finally {
      if (client == null) connection.close();
    }
  }
}
