import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mungcation/core/ui.dart';
import 'package:mungcation/features/walk_history_page.dart';
import 'package:mungcation/services/app_controller.dart';
import 'controller_test.dart' show MemoryRepository;
import 'walk_test.dart' show makeDraft;

void main() {
  testWidgets('capture history on narrow and wide layouts', (tester) async {
    final prefix = Platform.environment['MVP_CAPTURE'];
    if (prefix == null)
      throw StateError('Set MVP_CAPTURE to an output path prefix.');
    final app = AppController(MemoryRepository());
    await app.load();
    final day = DateTime.now().subtract(const Duration(hours: 1));
    await app.finishWalk(
      makeDraft('sample', day),
      day.add(const Duration(minutes: 2)),
    );
    final font = File('C:/Windows/Fonts/malgun.ttf').readAsBytesSync();
    for (final name in ['Roboto', 'Ahem', 'Audit']) {
      await (FontLoader(
        name,
      )..addFont(Future.value(ByteData.sublistView(font)))).load();
    }
    await (FontLoader(
      'MaterialIcons',
    )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
    final key = GlobalKey();
    tester.view.devicePixelRatio = 1;
    final theme = mungcationTheme();
    for (final width in [320, 1200]) {
      tester.view.physicalSize = Size(width.toDouble(), 800);
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: MaterialApp(
            theme: theme.copyWith(
              textTheme: theme.textTheme.apply(fontFamily: 'Audit'),
            ),
            home: WalkHistoryPage(controller: app),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        final boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = await boundary.toImage();
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        await File(
          '$prefix-$width.png',
        ).writeAsBytes(bytes!.buffer.asUint8List());
        image.dispose();
      });
      expect(tester.takeException(), isNull);
    }
    await tester.pumpWidget(const SizedBox());
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
    app.dispose();
  });
}
