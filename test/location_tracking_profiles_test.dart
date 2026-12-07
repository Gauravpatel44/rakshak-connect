import 'package:flutter_test/flutter_test.dart';
import 'package:sos_app/services/location_tracking_service.dart';

void main() {
  group('TrackingProfile Tests', () {
    test('TrackingProfile defines normal and activeSos values correctly', () {
      expect(TrackingProfile.values, contains(TrackingProfile.normal));
      expect(TrackingProfile.values, contains(TrackingProfile.activeSos));
      expect(TrackingProfile.values.length, 2);
    });

    test('LocationTrackingService defaults to normal profile', () {
      final service = LocationTrackingService();
      expect(service.currentProfile, TrackingProfile.normal);
      expect(service.isTracking, isFalse);
    });
  });
}
