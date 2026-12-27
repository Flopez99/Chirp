import 'dart:typed_data';
import 'dart:ui' show Rect;

import 'package:chirp/services/bird_identification_api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test(
    'unknown date is omitted and crop coordinates reach the backend',
    () async {
      final client = MockClient((request) async {
        expect(request.body, isNot(contains('name="sightingDate"')));
        expect(
          request.body,
          contains('name="birdCrop"\r\n\r\n[0.1,0.2,0.7,0.8]'),
        );
        return http.Response('{"suggestions": []}', 200);
      });
      await BirdIdentificationApi.identify(
        image: Uint8List.fromList([1]),
        birdCrop: const Rect.fromLTRB(0.1, 0.2, 0.7, 0.8),
        client: client,
      );
      client.close();
    },
  );

  test('identification sends approximate sighting location and date', () async {
    final client = MockClient((request) async {
      expect(request.method, 'POST');
      expect(request.url.path, '/identify-bird');
      expect(request.headers['content-type'], contains('multipart/form-data'));
      expect(request.body, contains('name="latitude"\r\n\r\n40.71'));
      expect(request.body, contains('name="longitude"\r\n\r\n-74.01'));
      expect(request.body, contains('name="sightingDate"\r\n\r\n2026-09-07'));
      expect(request.body, contains('name="locationName"\r\n\r\nNew York'));
      expect(request.body, contains('filename="bird.jpg"'));
      expect(request.body, isNot(contains('40.71283')));
      return http.Response('{"alternatives": []}', 200);
    });
    final result = await BirdIdentificationApi.identify(
      image: Uint8List.fromList([1, 2, 3]),
      filename: 'bird.jpg',
      sightingDate: DateTime(2026, 9, 7),
      latitude: 40.71283,
      longitude: -74.00591,
      locationName: 'New York',
      client: client,
    );
    expect(result['alternatives'], isEmpty);
    client.close();
  });

  test('photo-only identification omits location fields', () async {
    final client = MockClient((request) async {
      expect(request.body, isNot(contains('name="latitude"')));
      expect(request.body, isNot(contains('name="longitude"')));
      expect(request.body, isNot(contains('name="locationName"')));
      return http.Response('{"alternatives": []}', 200);
    });
    await BirdIdentificationApi.identify(
      image: Uint8List.fromList([1]),
      sightingDate: DateTime(2026, 9, 7),
      locationName: 'Stale place',
      client: client,
    );
    client.close();
  });

  test('backend validation errors reach the caller', () async {
    final client = MockClient(
      (_) async => http.Response('{"error": "Photo is not a bird"}', 400),
    );
    await expectLater(
      BirdIdentificationApi.identify(
        image: Uint8List.fromList([1]),
        sightingDate: DateTime(2026, 9, 7),
        client: client,
      ),
      throwsA(
        predicate((error) => error.toString().contains('Photo is not a bird')),
      ),
    );
    client.close();
  });
}
