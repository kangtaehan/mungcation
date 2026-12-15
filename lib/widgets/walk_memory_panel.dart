import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import '../core/ui.dart';
import '../models/walk_data.dart';
import '../services/app_controller.dart';
import '../services/media_store.dart';
import 'pet_photo.dart';

/// Photo capture starts only after the walk and its rewards have been committed.
class WalkMemoryPanel extends StatefulWidget {
  final WalkRecord record;
  final AppController controller;
  final MediaStore? media;
  final bool offerPhoto;
  const WalkMemoryPanel({
    super.key,
    required this.record,
    required this.controller,
    this.media,
    this.offerPhoto = false,
  });
  @override
  State<WalkMemoryPanel> createState() => _WalkMemoryPanelState();
}

class _WalkMemoryPanelState extends State<WalkMemoryPanel> {
  late final MediaStore media = widget.media ?? widget.controller.media;
  bool working = false;
  String? error, staged;
  WalkRecord get record =>
      widget.controller.data.realWalks
          .where((w) => w.id == widget.record.id)
          .firstOrNull ??
      widget.record;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted || kIsWeb) return;
      if (record.photoPending) {
        await recover();
        return;
      }
      if (!widget.offerPhoto || record.photo.isNotEmpty) return;
      final capture = await showModalBottomSheet<bool>(
        context: context,
        sheetAnimationStyle: modalMotion(context),
        showDragHandle: true,
        isScrollControlled: true,
        builder: (context) => SafeArea(
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    '산책 추억 남기기',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 12),
                  const Text('산책 기록은 저장됐어요. 강아지와의 사진을 이 기기에 남길까요?'),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: () => Navigator.pop(context, true),
                    icon: const Icon(Icons.camera_alt_outlined),
                    label: const Text('사진 촬영'),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('사진 없이 마치기'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      if (capture == true && mounted) await capturePhoto();
    });
  }

  Future<bool> saveStaged() async {
    final photo = staged;
    if (photo == null) return false;
    if (!await widget.controller.setWalkPhoto(record.id, photo))
      throw StateError('walk unavailable');
    staged = null;
    return true;
  }

  Future<void> clearPending() async {
    await widget.controller.setWalkPhotoPending(record.id, false);
  }

  Future<void> recover() async {
    if (working) return;
    setState(() => working = true);
    try {
      staged = await media.recoverLostPhoto();
      if (staged != null) {
        await saveStaged();
      } else {
        await clearPending();
        if (mounted) error = '중단된 촬영 사진이 없어요. 사진을 다시 찍거나 사진 없이 기록을 보관할 수 있어요.';
      }
    } catch (_) {
      if (mounted) error = '사진을 복구·저장하지 못했어요. 산책 기록은 보관되어 있어요.';
    } finally {
      if (mounted) setState(() => working = false);
    }
  }

  Future<void> capturePhoto() async {
    if (working) return;
    setState(() {
      working = true;
      error = null;
    });
    try {
      if (!await widget.controller.setWalkPhotoPending(record.id, true))
        throw StateError('walk unavailable');
      try {
        staged = await media.pick(ImageSource.camera);
      } catch (_) {
        await clearPending();
        if (mounted)
          error = '사진을 가져오지 못했어요. 카메라 권한과 사용 가능 여부를 확인해 주세요. 산책 기록은 저장되어 있어요.';
        return;
      }
      if (staged == null) {
        await clearPending();
        return;
      }
      await saveStaged();
    } catch (_) {
      if (mounted) error = '추억 사진을 저장하지 못했어요. 산책 기록은 그대로 보관되며 다시 저장할 수 있어요.';
    } finally {
      if (mounted) setState(() => working = false);
    }
  }

  Future<void> retrySave() async {
    if (working) return;
    setState(() => working = true);
    try {
      await saveStaged();
      if (mounted) error = null;
    } catch (_) {
      if (mounted) error = '사진을 저장하지 못했어요. 저장 공간을 확인하고 다시 시도해 주세요.';
    } finally {
      if (mounted) setState(() => working = false);
    }
  }

  @override
  void dispose() {
    final pending = staged;
    if (pending != null &&
        !working &&
        !widget.controller.data.photoNames.contains(pending)) {
      media.delete(pending).catchError((Object _) {});
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.controller,
    builder: (context, _) {
      final walk = record;
      if (kIsWeb) {
        return Card(
          elevation: 0,
          color: beige,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '강아지와의 산책 추억',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Text(walk.memoryCaption),
                const SizedBox(height: 8),
                const Text('사진 촬영·복구는 모바일 앱에서 이용해 주세요.'),
              ],
            ),
          ),
        );
      }
      return Card(
        elevation: 0,
        color: beige,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '강아지와의 산책 추억',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              Text(walk.memoryCaption),
              if (walk.photo.isNotEmpty) ...[
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: AspectRatio(
                    aspectRatio: 4 / 3,
                    child: PetPhoto(walk.photo),
                  ),
                ),
              ],
              const SizedBox(height: 8),
              const Text(
                '사진은 이 기기에 저장돼요. 지도 핀은 산책의 마지막 기록 지점이며 촬영 위치 인증이 아니에요.',
                style: TextStyle(fontSize: 12, color: mutedInk),
              ),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  TextButton.icon(
                    onPressed: working || staged != null ? null : capturePhoto,
                    icon: const Icon(Icons.camera_alt_outlined),
                    label: Text(walk.photo.isEmpty ? '추억 사진 찍기' : '사진 다시 찍기'),
                  ),
                  if (walk.photo.isNotEmpty)
                    TextButton(
                      onPressed: working
                          ? null
                          : () async {
                              if (await confirm(
                                    context,
                                    '추억 사진을 삭제할까요?',
                                    '사진만 삭제하고 산책 기록과 보상은 유지해요.',
                                    action: '삭제',
                                  ) &&
                                  mounted) {
                                await saveAction(
                                  context,
                                  () => widget.controller.setWalkPhoto(
                                    walk.id,
                                    '',
                                  ),
                                );
                              }
                            },
                      child: const Text('사진 삭제'),
                    ),
                  if (staged != null)
                    TextButton(
                      onPressed: working ? null : retrySave,
                      child: const Text('사진 저장 다시 시도'),
                    ),
                  if (walk.photoPending && staged == null && !working)
                    TextButton(
                      onPressed: recover,
                      child: const Text('중단된 사진 복구'),
                    ),
                ],
              ),
              if (working)
                const LinearProgressIndicator(semanticsLabel: '추억 사진 저장 중'),
              if (error != null)
                Text(error!, style: const TextStyle(color: Colors.brown)),
            ],
          ),
        ),
      );
    },
  );
}
