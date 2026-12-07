import 'package:flutter_test/flutter_test.dart';
import 'package:sos_app/services/routing_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Routing Fallback Safety Tests', () {
    test('Synthetic fallback route sets isFromRoadNetwork to false', () async {
      final service = RoutingService();

      // Querying coordinates in middle of ocean / unrouted area triggers fallback
      const startLat = 0.0;
      const startLng = 0.0;
      const destLat = 0.01;
      const destLng = 0.01;

      final route = await service.getRoadRoute(
        startLat: startLat,
        startLng: startLng,
        destLat: destLat,
        destLng: destLng,
      );

      // When remote Mappls/OSRM APIs are not reachable in unit tests,
      // the service falls back to direct corridor synthesis with isFromRoadNetwork: false.
      expect(route.isFromRoadNetwork, isFalse);
      expect(route.points.length, greaterThanOrEqualTo(2));
      expect(route.distanceMeters, greaterThan(0));
    });
  });
}
