import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:mungcation/services/location_source.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'actual mobile location permission and fresh GPS stream',
    (tester) async {
      expect(
        Platform.isAndroid || Platform.isIOS,
        true,
        reason:
            'This check requires a mobile device; desktop results are not device evidence.',
      );
      final source = DeviceLocation();
      if (const bool.fromEnvironment('EXPECT_LOCATION_DENIED')) {
        await expectLater(
          source.prepare(background: false),
          throwsA(isA<LocationFailure>()),
        );
        return;
      }
      final first = await source.prepare(background: false);
      expect(first.valid, true);
      expect(first.mocked, false);
      expect(first.accuracy, lessThanOrEqualTo(35));
      expect(
        DateTime.now().difference(first.time).abs(),
        lessThan(const Duration(seconds: 30)),
      );
      final next = await source
          .watch(background: false)
          .first
          .timeout(const Duration(seconds: 45));
      expect(next.valid, true);
      expect(next.mocked, false);
      expect(
        DateTime.now().difference(next.time).abs(),
        lessThan(const Duration(seconds: 30)),
      );
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );
}
