import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import '../models/sos_dispatch_result.dart';

/// Handles GPS location operations using Geolocator
class LocationService {
  /// Acquired location optimized for high-urgency emergency SOS alerts.
  /// Uses a quick 6-second timeout for live GPS; if unavailable (e.g. indoors/underground),
  /// automatically falls back to last known location. Never throws so emergency dispatch proceeds.
  Future<LocationFix> getEmergencyLocationFix({
    Duration liveTimeout = const Duration(seconds: 6),
  }) async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      LocationPermission permission = await Geolocator.checkPermission();

      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (!serviceEnabled ||
          permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        debugPrint('⚠️ LocationService: GPS disabled or permission denied. Attempting last known fallback.');
        return await _getLastKnownFallback();
      }

      // Fast GPS acquisition with emergency timeout
      try {
        final position = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
          ),
        ).timeout(liveTimeout);

        return LocationFix(
          latitude: position.latitude,
          longitude: position.longitude,
          type: LocationFixType.liveGps,
          accuracyMeters: position.accuracy,
          timestamp: position.timestamp,
        );
      } catch (e) {
        debugPrint('⚠️ LocationService: Live GPS timed out or failed ($e). Falling back to last known.');
        return await _getLastKnownFallback();
      }
    } catch (e) {
      debugPrint('⚠️ LocationService: Emergency location check failed ($e)');
      return await _getLastKnownFallback();
    }
  }

  Future<LocationFix> _getLastKnownFallback() async {
    try {
      final lastKnown = await Geolocator.getLastKnownPosition();
      if (lastKnown != null) {
        return LocationFix(
          latitude: lastKnown.latitude,
          longitude: lastKnown.longitude,
          type: LocationFixType.lastKnown,
          accuracyMeters: lastKnown.accuracy,
          timestamp: lastKnown.timestamp,
        );
      }
    } catch (_) {}

    return const LocationFix(
      type: LocationFixType.unavailable,
    );
  }

  /// Check and request location permissions, then return current position
  /// Falls back to last known location if live request times out
  Future<Position?> getCurrentPosition() async {
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        final last = await Geolocator.getLastKnownPosition();
        if (last != null) return last;
        throw Exception('Location services are disabled. Please enable GPS.');
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          final last = await Geolocator.getLastKnownPosition();
          if (last != null) return last;
          throw Exception('Location permission denied.');
        }
      }

      if (permission == LocationPermission.deniedForever) {
        final last = await Geolocator.getLastKnownPosition();
        if (last != null) return last;
        throw Exception(
          'Location permissions are permanently denied. '
          'Please enable them in app settings.',
        );
      }

      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      ).timeout(
        const Duration(seconds: 10),
        onTimeout: () async {
          final last = await Geolocator.getLastKnownPosition();
          if (last != null) return last;
          throw Exception('Location request timed out. Please try again.');
        },
      );
    } catch (e) {
      final last = await Geolocator.getLastKnownPosition();
      if (last != null) return last;
      rethrow;
    }
  }

  /// Stream live location updates
  Stream<Position> getLocationStream() {
    return Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 10, // Update every 10 meters
      ),
    );
  }

  /// Calculate distance between two coordinates (in meters)
  double getDistance({
    required double startLat,
    required double startLng,
    required double endLat,
    required double endLng,
  }) {
    return Geolocator.distanceBetween(startLat, startLng, endLat, endLng);
  }

  /// Open device location settings
  Future<void> openLocationSettings() async {
    await Geolocator.openLocationSettings();
  }
}
