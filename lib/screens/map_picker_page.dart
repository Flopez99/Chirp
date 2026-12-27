import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:pointer_interceptor/pointer_interceptor.dart';

class MapPickerPage extends StatefulWidget {
  final double? initialLatitude;
  final double? initialLongitude;

  const MapPickerPage({super.key, this.initialLatitude, this.initialLongitude});

  @override
  State<MapPickerPage> createState() => _MapPickerPageState();
}

class _MapPickerPageState extends State<MapPickerPage> {
  GoogleMapController? _mapController;
  bool _locating = false;
  bool _manuallySelected = false;
  String? _locationMessage;
  LatLng? selectedLocation;
  late LatLng initialLocation;

  @override
  void initState() {
    super.initState();
    // Set initial location to provided coordinates or default
    if (widget.initialLatitude != null && widget.initialLongitude != null) {
      initialLocation = LatLng(
        widget.initialLatitude!,
        widget.initialLongitude!,
      );
      selectedLocation = initialLocation;
    } else {
      // Default to center of USA
      initialLocation = const LatLng(39.8283, -98.5795);
      _useCurrentLocation();
    }
  }

  @override
  void dispose() {
    _mapController?.dispose();
    super.dispose();
  }

  void _onMapCreated(GoogleMapController controller) {
    if (!mounted) {
      controller.dispose();
      return;
    }
    _mapController = controller;
    if (selectedLocation != null) {
      controller.moveCamera(CameraUpdate.newLatLngZoom(selectedLocation!, 13));
    }
  }

  Future<void> _useCurrentLocation() async {
    if (_locating) return;
    setState(() {
      _locating = true;
      _manuallySelected = false;
      _locationMessage = null;
    });
    try {
      // On web, requesting a position itself prompts for permission, including
      // browsers that do not implement the Permissions API.
      if (!kIsWeb) {
        if (!await Geolocator.isLocationServiceEnabled()) {
          throw const LocationServiceDisabledException();
        }
        var permission = await Geolocator.checkPermission();
        if (permission == LocationPermission.denied) {
          permission = await Geolocator.requestPermission();
        }
        if (permission == LocationPermission.denied ||
            permission == LocationPermission.deniedForever) {
          throw PermissionDeniedException('Location permission denied');
        }
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 15),
        ),
      );
      // A late GPS result must not replace a pin the user already placed.
      if (!mounted || _manuallySelected) return;
      final location = LatLng(position.latitude, position.longitude);
      setState(() {
        selectedLocation = location;
        initialLocation = location;
      });
      await _mapController?.animateCamera(
        CameraUpdate.newLatLngZoom(location, 13),
      );
    } catch (error) {
      if (!mounted || _manuallySelected) return;
      debugPrint('Map picker location request failed: $error');
      setState(() {
        if (error is PermissionDeniedException) {
          _locationMessage =
              'Location access is blocked. Allow location for this site in '
              'your browser settings (or app permissions), then retry.';
        } else if (error is LocationServiceDisabledException) {
          _locationMessage =
              'Turn on your device’s location services, then retry.';
        } else if (error is TimeoutException) {
          _locationMessage =
              'Finding your location took too long. Retry or tap the map to choose a spot.';
        } else {
          _locationMessage =
              'Your location is unavailable. Check device location settings '
              'and use HTTPS or localhost, then retry or tap the map.';
        }
      });
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Select Sighting Location"),
        actions: [
          if (selectedLocation != null)
            TextButton(
              onPressed: () => Navigator.pop(context, selectedLocation),
              child: const Text(
                "Confirm",
                style: TextStyle(color: Colors.white),
              ),
            ),
        ],
      ),
      body: Stack(
        children: [
          GoogleMap(
            onMapCreated: _onMapCreated,
            initialCameraPosition: CameraPosition(
              target: initialLocation,
              zoom: selectedLocation == null ? 3.0 : 13.0,
            ),
            markers:
                selectedLocation != null
                    ? {
                      Marker(
                        markerId: const MarkerId('selected_location'),
                        position: selectedLocation!,
                        infoWindow: InfoWindow(
                          title: 'Sighting Location',
                          snippet:
                              'Lat: ${selectedLocation!.latitude.toStringAsFixed(4)}, '
                              'Lng: ${selectedLocation!.longitude.toStringAsFixed(4)}',
                        ),
                      ),
                    }
                    : {},
            onTap: (LatLng location) {
              setState(() {
                _manuallySelected = true;
                _locationMessage = null;
                selectedLocation = location;
              });
            },
          ),
          Positioned(
            top: 12,
            left: 12,
            right: 60,
            // The web map is an HTML platform view and otherwise consumes
            // pointer events even beneath Flutter controls.
            child: PointerInterceptor(
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextButton.icon(
                        onPressed: _locating ? null : _useCurrentLocation,
                        icon:
                            _locating
                                ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                                : const Icon(Icons.my_location),
                        label: Text(
                          _locating
                              ? 'Finding your location…'
                              : 'Use my current location',
                        ),
                      ),
                      if (_locationMessage != null)
                        Text(_locationMessage!)
                      else if (selectedLocation == null && !_locating)
                        const Text(
                          'Tap the map to choose the sighting location.',
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          // Bottom sheet with coordinates
          if (selectedLocation != null)
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: PointerInterceptor(
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.1),
                        blurRadius: 8,
                        offset: const Offset(0, -2),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        "Sighting Location",
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          const Icon(Icons.location_on, color: Colors.red),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  "Latitude: ${selectedLocation!.latitude.toStringAsFixed(6)}",
                                  style: const TextStyle(fontSize: 14),
                                ),
                                Text(
                                  "Longitude: ${selectedLocation!.longitude.toStringAsFixed(6)}",
                                  style: const TextStyle(fontSize: 14),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      ElevatedButton.icon(
                        onPressed:
                            () => Navigator.pop(context, selectedLocation),
                        icon: const Icon(Icons.check),
                        label: const Text("Confirm Location"),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
