import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mungcation/services/media_store.dart';

/// Run on a phone; a human must take/confirm the photo in the native camera.
/// This verifies real camera/file I/O, not GPS or visit eligibility.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('native camera produces a locally readable memory photo', (
    tester,
  ) async {
    final root = await Directory.systemTemp.createTemp('mungcation-camera-qa-');
    final media = MediaStore(root: root);
    try {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(child: Text('카메라 검증용 앱입니다. 촬영 후 사진 사용을 눌러 주세요.')),
          ),
        ),
      );
      final photo = await tester.runAsync(() => media.pick(ImageSource.camera));
      expect(photo, isNotNull, reason: '실제 카메라에서 사진 촬영·사용을 완료해야 합니다.');
      final file = await media.resolve(photo!);
      expect(await file.exists(), true);
      await MediaStore.validateImage(await file.readAsBytes());
    } finally {
      await root.delete(recursive: true);
    }
  });
}
