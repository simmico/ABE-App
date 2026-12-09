import 'dart:math';

import 'package:geolocator/geolocator.dart';

/// Latitude/longitude pair for client GPS distance sorting (R0 API cost).
class DeviceCoordinates {
  const DeviceCoordinates({
    required this.latitude,
    required this.longitude,
  });

  final double latitude;
  final double longitude;
}

/// Lean device GPS helper wrapping `geolocator` with safe fallback when
/// location services are disabled, permission is denied, or running in tests.
class DeviceLocationService {
  DeviceLocationService._();

  static const DeviceCoordinates capeTownCentre = DeviceCoordinates(
    latitude: -33.9249,
    longitude: 18.4241,
  );

  static const DeviceCoordinates johannesburgCentre = DeviceCoordinates(
    latitude: -26.1440,
    longitude: 28.0400,
  );

  /// Calculates straight-line Haversine distance in kilometres.
  static double haversineKm(
    double lat1,
    double lon1,
    double lat2,
    double lon2,
  ) {
    const earthRadiusKm = 6371.0;
    final dLat = (lat2 - lat1) * pi / 180.0;
    final dLon = (lon2 - lon1) * pi / 180.0;
    final a = sin(dLat / 2) * sin(dLat / 2) +
        cos(lat1 * pi / 180.0) *
            cos(lat2 * pi / 180.0) *
            sin(dLon / 2) *
            sin(dLon / 2);
    final c = 2 * atan2(sqrt(a), sqrt(1 - a));
    return earthRadiusKm * c;
  }

  /// Auto-detects the nearest ABE launch city (`'CPT'` or `'JHB'`) from GPS.
  static String detectLaunchCity(DeviceCoordinates coords) {
    final cptKm = haversineKm(
      coords.latitude,
      coords.longitude,
      capeTownCentre.latitude,
      capeTownCentre.longitude,
    );
    final jhbKm = haversineKm(
      coords.latitude,
      coords.longitude,
      johannesburgCentre.latitude,
      johannesburgCentre.longitude,
    );
    return jhbKm < cptKm ? 'JHB' : 'CPT';
  }

  /// Requests device location permission and returns current coordinates,
  /// or `null` if denied/unavailable (falling back to Preferred City).
  static Future<DeviceCoordinates?> resolveCurrentLocation() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) return null;

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return null;
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.low,
          timeLimit: Duration(seconds: 8),
        ),
      );
      return DeviceCoordinates(
        latitude: position.latitude,
        longitude: position.longitude,
      );
    } catch (_) {
      // Safe fallback in offline tests, unsupported platforms, or GPS timeouts.
      return null;
    }
  }
}
