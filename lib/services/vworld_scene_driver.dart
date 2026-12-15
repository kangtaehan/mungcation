import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

abstract interface class VWorldSceneDriver {
  Future<void> load(
    String html,
    void Function(String) message,
    VoidCallback failed,
  );
  Widget view();
  Future<void> update(Map<String, dynamic> state);
  Future<void> command(String name);
  Future<void> dispose();
}

class MobileVWorldSceneDriver implements VWorldSceneDriver {
  final controller = WebViewController(
    onPermissionRequest: (request) => request.deny(),
  );
  Widget? _view;
  bool disposed = false;
  @override
  Future<void> load(
    String html,
    void Function(String) message,
    VoidCallback failed,
  ) async {
    await controller.setJavaScriptMode(JavaScriptMode.unrestricted);
    // Vendor console output may contain credential-bearing resource URLs.
    await controller.setOnConsoleMessage((_) {});
    await controller.setBackgroundColor(const Color(0xFFFFFEFB));
    final platform = controller.platform;
    if (platform is AndroidWebViewController) {
      await platform.setAllowFileAccess(false);
      await platform.setAllowContentAccess(false);
      await platform.setGeolocationEnabled(false);
    }
    await controller.setOnJavaScriptAlertDialog((_) async {
      if (!disposed) failed();
    });
    await controller.addJavaScriptChannel(
      'MungcationSceneBridge',
      onMessageReceived: (event) {
        if (!disposed) message(event.message);
      },
    );
    await controller.setNavigationDelegate(
      NavigationDelegate(
        onPageFinished: (_) {
          assert(() {
            debugPrint('VWorld3D: page-loaded');
            return true;
          }());
        },
        onNavigationRequest: (request) {
          final uri = Uri.tryParse(request.url);
          final allowed =
              request.url == 'about:blank' ||
              request.url == 'https://mungcation.local/' ||
              (!request.isMainFrame &&
                  uri?.scheme == 'https' &&
                  (uri!.host == 'vworld.kr' ||
                      uri.host.endsWith('.vworld.kr')));
          return allowed
              ? NavigationDecision.navigate
              : NavigationDecision.prevent;
        },
        onWebResourceError: (error) {
          if (!disposed && error.isForMainFrame == true) {
            assert(() {
              debugPrint(
                'VWorld3D: page-error ${error.errorType?.name ?? 'unknown'}',
              );
              return true;
            }());
            failed();
          }
        },
      ),
    );
    if (disposed) return;
    await controller.loadHtmlString(html, baseUrl: 'https://mungcation.local/');
  }

  @override
  Widget view() => _view ??= controller.platform is AndroidWebViewController
      ? WebViewWidget.fromPlatformCreationParams(
          params: AndroidWebViewWidgetCreationParams(
            controller: controller.platform,
            // Texture composition can leave WebGL frames stale on Android.
            displayWithHybridComposition: true,
          ),
        )
      : WebViewWidget(controller: controller);
  @override
  Future<void> update(Map<String, dynamic> state) async {
    if (!disposed)
      await controller.runJavaScript(
        'window.mungcationUpdate(${jsonEncode(state).replaceAll('<', r'\u003c')});',
      );
  }

  @override
  Future<void> command(String name) async {
    const commands = {
      'stopFollowing': 'window.mungcationStopFollowing()',
      'zoomIn': 'window.mungcationZoom(1)',
      'zoomOut': 'window.mungcationZoom(-1)',
    };
    final script = commands[name];
    if (script != null && !disposed) await controller.runJavaScript(script);
  }

  @override
  Future<void> dispose() async {
    disposed = true;
    try {
      await controller.runJavaScript(
        'if(window.mungcationDispose)window.mungcationDispose();',
      );
      await controller.loadRequest(Uri.parse('about:blank'));
    } catch (_) {}
  }
}
