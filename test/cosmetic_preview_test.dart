import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mungcation/models/catalog.dart';
import 'package:mungcation/widgets/cosmetic_preview.dart';

void main() {
  test(
    'each product paints a visible pixel accessory inside its preview',
    () async {
      for (final item in cosmetics) {
        final recorder = ui.PictureRecorder();
        CosmeticPreviewPainter(
          item.id,
        ).paint(Canvas(recorder), const Size(80, 64));
        final picture = recorder.endRecording();
        final image = await picture.toImage(80, 64);
        final bytes = (await image.toByteData())!;
        var opaque = 0;
        for (var i = 3; i < bytes.lengthInBytes; i += 4) {
          if (bytes.getUint8(i) > 0) opaque++;
        }
        expect(opaque, greaterThan(200), reason: item.id);
        expect(
          opaque,
          lessThan(80 * 64),
          reason: 'transparent margin: ${item.id}',
        );
        image.dispose();
        picture.dispose();
      }
    },
  );
  testWidgets('preview has a readable accessible product name', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      const MaterialApp(
        home: CosmeticPreview(item: 'cap', name: '산책 모자'),
      ),
    );
    expect(find.bySemanticsLabel('산책 모자 미리보기'), findsOneWidget);
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });
}
