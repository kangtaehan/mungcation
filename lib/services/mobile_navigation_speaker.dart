import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'navigation_voice.dart';

/// Uses the operating system TTS engine. No app cloud API or microphone.
class MobileNavigationSpeaker implements NavigationSpeaker {
  FlutterTts? _engine;
  void Function()? onFailure;
  bool get supported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);
  @override
  Future<bool> prepare() async {
    if (!supported) return false;
    final tts = _engine ??= FlutterTts();
    tts.setErrorHandler((_) => onFailure?.call());
    if (await tts.isLanguageAvailable('ko-KR') != true) return false;
    if (await tts.setLanguage('ko-KR') != 1) return false;
    await tts.setSpeechRate(.45);
    await tts.setVolume(1);
    await tts.awaitSpeakCompletion(false);
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      await tts.setIosAudioCategory(
        IosTextToSpeechAudioCategory.playback,
        [IosTextToSpeechAudioCategoryOptions.duckOthers],
        IosTextToSpeechAudioMode.voicePrompt,
      );
    }
    return true;
  }

  @override
  Future<void> speak(String text) async {
    final engine = _engine;
    if (engine == null || await engine.speak(text, focus: true) != 1) {
      throw StateError('음성 재생 실패');
    }
  }

  @override
  Future<void> stop() async {
    await _engine?.stop();
  }
}
