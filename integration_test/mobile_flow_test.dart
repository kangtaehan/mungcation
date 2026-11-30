import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import '../test/mobile_persistence_flow_test.dart' show verifyMobileFlow;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('mobile file persistence, equipped character and navigation', (
    tester,
  ) async {
    await verifyMobileFlow(tester, phoneViewport: false);
  });
}
