import 'dart:async';

import 'package:chirp/screens/map_picker_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
// These are the platform interfaces of the app's map and location plugins.
// ignore: depend_on_referenced_packages
import 'package:geolocator_platform_interface/geolocator_platform_interface.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
// ignore: depend_on_referenced_packages
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';

class FakeLocation extends GeolocatorPlatform {
  LocationPermission permission = LocationPermission.whileInUse;
  late final result = Completer<Position>();
  int requests = 0;

  @override
  Future<bool> isLocationServiceEnabled() async => true;
  @override
  Future<LocationPermission> checkPermission() async => permission;
  @override
  Future<LocationPermission> requestPermission() async => permission;
  @override
  Future<Position> getCurrentPosition({LocationSettings? locationSettings}) {
    requests++;
    return result.future;
  }
}

class FakeMap extends GoogleMapsFlutterPlatform {
  @override
  Widget buildViewWithConfiguration(
    int creationId,
    PlatformViewCreatedCallback onPlatformViewCreated, {
    required MapWidgetConfiguration widgetConfiguration,
    MapConfiguration mapConfiguration = const MapConfiguration(),
    MapObjects mapObjects = const MapObjects(),
  }) => const SizedBox.expand();
}

Position position() => Position(
  latitude: 40.7,
  longitude: -74,
  timestamp: DateTime(2026),
  accuracy: 10,
  altitude: 0,
  altitudeAccuracy: 0,
  heading: 0,
  headingAccuracy: 0,
  speed: 0,
  speedAccuracy: 0,
);

void main() {
  late FakeLocation location;
  late GeolocatorPlatform originalLocation;
  late GoogleMapsFlutterPlatform originalMap;
  setUp(() {
    originalLocation = GeolocatorPlatform.instance;
    originalMap = GoogleMapsFlutterPlatform.instance;
    location = FakeLocation();
    GeolocatorPlatform.instance = location;
    GoogleMapsFlutterPlatform.instance = FakeMap();
  });
  tearDown(() {
    GeolocatorPlatform.instance = originalLocation;
    GoogleMapsFlutterPlatform.instance = originalMap;
  });

  testWidgets('selects current position without selecting the fallback first', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: MapPickerPage()));
    expect(find.text('Confirm'), findsNothing);
    location.result.complete(position());
    await tester.pumpAndSettle();
    final map = tester.widget<GoogleMap>(find.byType(GoogleMap));
    expect(map.markers.single.position, const LatLng(40.7, -74));
    expect(find.text('Confirm'), findsOneWidget);
  });

  testWidgets('preserves an existing selection without requesting location', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: MapPickerPage(initialLatitude: 10, initialLongitude: 20),
      ),
    );
    expect(location.requests, 0);
    expect(
      tester.widget<GoogleMap>(find.byType(GoogleMap)).markers.single.position,
      const LatLng(10, 20),
    );
  });

  testWidgets('denied permission leaves manual selection available', (
    tester,
  ) async {
    location.permission = LocationPermission.denied;
    await tester.pumpWidget(const MaterialApp(home: MapPickerPage()));
    await tester.pumpAndSettle();
    expect(find.textContaining('Location access is blocked'), findsOneWidget);
    expect(find.text('Confirm'), findsNothing);
    tester.widget<GoogleMap>(find.byType(GoogleMap)).onTap!(const LatLng(1, 2));
    await tester.pump();
    expect(find.text('Confirm'), findsOneWidget);
  });

  testWidgets('late location does not replace a manually chosen pin', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: MapPickerPage()));
    tester.widget<GoogleMap>(find.byType(GoogleMap)).onTap!(const LatLng(1, 2));
    location.result.complete(position());
    await tester.pumpAndSettle();
    expect(
      tester.widget<GoogleMap>(find.byType(GoogleMap)).markers.single.position,
      const LatLng(1, 2),
    );
  });

  testWidgets('leaving while location is pending is safe', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: MapPickerPage()));
    await tester.pumpWidget(const SizedBox());
    location.result.complete(position());
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('retry button requests location after a permission failure', (
    tester,
  ) async {
    location.permission = LocationPermission.denied;
    await tester.pumpWidget(const MaterialApp(home: MapPickerPage()));
    await tester.pumpAndSettle();
    location.permission = LocationPermission.whileInUse;
    await tester.tap(find.text('Use my current location'));
    await tester.pump();
    expect(location.requests, 1);
    expect(tester.widget<GoogleMap>(find.byType(GoogleMap)).markers, isEmpty);
    location.result.complete(position());
    await tester.pumpAndSettle();
    expect(
      tester.widget<GoogleMap>(find.byType(GoogleMap)).markers.single.position,
      const LatLng(40.7, -74),
    );
    expect(find.textContaining('Location access is blocked'), findsNothing);
  });
}
