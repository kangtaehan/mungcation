import 'dart:async';
import 'package:flutter/foundation.dart';
import '../models/walk_data.dart';
import 'walk_navigation.dart';

abstract interface class NavigationSpeaker {
  Future<bool> prepare();
  Future<void> speak(String text);
  Future<void> stop();
}

/// Opt-in view guidance only; never changes route, recording or rewards.
class NavigationVoice extends ChangeNotifier {
  final NavigationSpeaker speaker;
  final DateTime Function() now;
  NavigationVoice(this.speaker, {DateTime Function()? now})
    : now = now ?? DateTime.now;
  bool enabled = false, preparing = false;
  String? error;
  bool _disposed = false, _suspended = true;
  int _generation = 0;
  String? _route, _lastText;
  DateTime? _lastAt;
  final _spoken = <String>{};
  Future<void> _queue = Future.value();

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  void reportFailure() {
    if (_disposed || !enabled) return;
    enabled = false;
    ++_generation;
    error = '음성을 재생하지 못했어요. 기기 음성 설정을 확인해 주세요.';
    unawaited(speaker.stop().catchError((Object _) {}));
    _notify();
  }

  Future<void> setEnabled(bool value) async {
    final generation = ++_generation;
    enabled = false;
    preparing = value;
    error = null;
    _notify();
    try {
      await speaker.stop();
      if (generation != _generation || _disposed) return;
      if (value) {
        final ready = await speaker.prepare();
        if (generation != _generation || _disposed) return;
        enabled = ready;
        if (ready) {
          _route = null;
          _spoken.clear();
          _lastAt = null;
        }
        if (!ready) error = '한국어 음성을 사용할 수 없어요. 기기 음성 설정을 확인해 주세요.';
      }
    } catch (_) {
      if (generation == _generation) error = '음성 안내를 켜지 못했어요. 다시 시도해 주세요.';
    } finally {
      if (generation == _generation) {
        preparing = false;
        _notify();
      }
    }
  }

  Future<void> suspend() async {
    ++_generation;
    if (preparing) {
      preparing = false;
      enabled = false;
      _notify();
    }
    if (_suspended) return;
    _suspended = true;
    try {
      await speaker.stop();
    } catch (_) {
      /* Map guidance remains usable. */
    }
  }

  Future<void> update(
    WalkingRoute? route,
    WalkGuidance? guidance,
    GeoSample? current, {
    required bool active,
  }) async {
    if (_disposed) return;
    if (preparing && active) return;
    if (!active) {
      _route = null;
      _spoken.clear();
      _lastAt = null;
      _lastText = null;
    }
    if (!active ||
        !enabled ||
        route == null ||
        guidance == null ||
        current == null ||
        !current.valid ||
        current.mocked ||
        current.accuracy > 25 ||
        now().difference(current.time).abs() > const Duration(seconds: 20)) {
      await suspend();
      return;
    }
    _suspended = false;
    if (!guidance.offRoute) _spoken.remove('off-route');
    final identity =
        '${route.meters}:${route.samples.length}:'
        '${route.samples.firstOrNull?.latitude}:${route.samples.firstOrNull?.longitude}:'
        '${route.samples.lastOrNull?.latitude}:${route.samples.lastOrNull?.longitude}';
    if (_route != identity) {
      _route = identity;
      _spoken.clear();
      _lastAt = null;
    }
    String? key, text;
    if (guidance.offRoute) {
      key = 'off-route';
      text = '경로를 벗어났어요. 멈춰서 지도와 주변 통행로를 확인해 주세요.';
    } else if (guidance.nextTurn case final turn?) {
      if (guidance.turnMeters != null &&
          guidance.turnMeters! <= 70 &&
          distanceBetween(current, turn.location) <= 50 &&
          current.accuracy <= 15) {
        key = 'turn:${turn.atMeters}:${turn.instruction}';
        text = '앞쪽에서 ${turn.instruction} 주변 통행 표지를 확인해 주세요.';
      }
    }
    if (key == null &&
        guidance.remainingMeters <= 25 &&
        route.samples.isNotEmpty &&
        current.accuracy <= 15 &&
        distanceBetween(current, route.samples.last) <= 25) {
      key = 'arrival';
      text = '경로의 끝 지점 근처예요. 주변을 확인하고 산책을 마무리해 주세요.';
    }
    if (key == null) {
      for (final meters in [100, 200, 500, 1000]) {
        if (guidance.remainingMeters <= meters &&
            guidance.remainingMeters > meters / 2) {
          key = 'distance:$meters';
          text = '남은 산책 경로는 약 $meters미터예요. 지도에 표시된 길을 따라 걸어 주세요.';
          break;
        }
      }
    }
    key ??= 'start';
    text ??= '산책 안내를 시작해요. 지도에 표시된 경로와 실제 보행로를 확인해 주세요.';
    if (_spoken.contains(key) ||
        (!guidance.offRoute &&
            _lastAt != null &&
            now().difference(_lastAt!) < const Duration(seconds: 8)))
      return;
    _spoken.add(key);
    if (_spoken.length > 64) _spoken.remove(_spoken.first);
    _lastAt = now();
    _lastText = text;
    await _say(text);
  }

  Future<void> repeat() async {
    if (!enabled ||
        _suspended ||
        _lastText == null ||
        (_lastAt != null &&
            now().difference(_lastAt!) < const Duration(seconds: 2)))
      return;
    _lastAt = now();
    await _say(_lastText!);
  }

  Future<void> _say(String text) {
    final generation = _generation;
    return _queue = _queue.then((_) async {
      if (!enabled || _disposed || _suspended || generation != _generation)
        return;
      try {
        await speaker.stop();
        if (!enabled || _disposed || _suspended || generation != _generation)
          return;
        await speaker.speak(text);
      } catch (_) {
        enabled = false;
        error = '음성을 재생하지 못했어요. 지도 안내는 계속 사용할 수 있어요.';
        _notify();
      }
    });
  }

  @override
  void dispose() {
    _disposed = true;
    enabled = false;
    ++_generation;
    unawaited(speaker.stop().catchError((Object _) {}));
    super.dispose();
  }
}
