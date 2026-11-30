import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:mungcation/models/walk_data.dart';
import 'package:mungcation/services/location_source.dart';
import 'package:mungcation/services/osm_pedestrian_service.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'actual GPS and live OSM pedestrian routing',
    (tester) async {
      final lat = double.tryParse(
        const String.fromEnvironment('SAFE_ROUTE_DEST_LAT'),
      );
      final lon = double.tryParse(
        const String.fromEnvironment('SAFE_ROUTE_DEST_LON'),
      );
      expect(
        lat,
        isNotNull,
        reason: 'Provide a real nearby destination latitude.',
      );
      expect(
        lon,
        isNotNull,
        reason: 'Provide a real nearby destination longitude.',
      );
      final start = await DeviceLocation().prepare(background: false);
      expect(start.mocked, false);
      expect(start.accuracy, lessThanOrEqualTo(35));
      final end = PlaceInfo(
        id: 'device-route-check',
        name: '실기기 경로 검사 목적지',
        address: '',
        category: 'park',
        location: GeoSample(lat!, lon!, 0, DateTime.now()),
        fetchedAt: DateTime.now(),
      );
      final service = OsmPedestrianService();
      try {
        final options = await service.safetyDirections(start, end);
        expect(options.fastest, isNotNull, reason: options.notice);
        expect(options.fastest!.source, contains('OpenStreetMap'));
        if (const bool.fromEnvironment('EXPECT_PREFERRED_ROUTE')) {
          expect(options.preferred, isNotNull, reason: options.notice);
          expect(options.preferred!.safety!.complete, true);
        }
      } finally {
        service.close();
      }
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );
}
