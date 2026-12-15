import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mungcation/services/mobile_navigation_speaker.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('flutter_tts');
  final calls = <MethodCall>[];
  var korean = true;
  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    korean = true;
    calls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          if (call.method == 'isLanguageAvailable') return korean;
          return 1;
        });
  });
  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });
  test(
    'native voice bridge prepares Korean, speaks, and stops without microphone',
    () async {
      final speaker = MobileNavigationSpeaker();
      expect(await speaker.prepare(), isTrue);
      await speaker.speak('주변 통행로를 확인해 주세요.');
      await speaker.stop();
      expect(calls.first.method, 'isLanguageAvailable');
      expect(calls.first.arguments, 'ko-KR');
      expect(calls.any((call) => call.method == 'speak'), isTrue);
      expect(calls.last.method, 'stop');
    },
  );
  test('missing Korean engine is unavailable and never speaks', () async {
    korean = false;
    expect(await MobileNavigationSpeaker().prepare(), isFalse);
    expect(calls.any((call) => call.method == 'speak'), isFalse);
  });
}
