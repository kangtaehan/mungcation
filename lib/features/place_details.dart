import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/ui.dart';
import '../models/saved_place.dart';
import '../models/walk_data.dart';
import '../services/app_controller.dart';
import '../services/map_service.dart';
import '../services/source_link.dart';
import '../widgets/pet_admission_panel.dart';
import '../widgets/outing_checklist.dart';
import 'history_page.dart';

class PlaceDetails extends StatefulWidget {
  final PlaceInfo place;
  final MapService maps;
  final AppController controller;
  final ValueChanged<PlaceInfo>? onRoute;
  const PlaceDetails({
    super.key,
    required this.place,
    required this.maps,
    required this.controller,
    this.onRoute,
  });
  @override
  State<PlaceDetails> createState() => _PlaceDetailsState();
}

class _PlaceDetailsState extends State<PlaceDetails> {
  Future<PlaceInfo>? lookup;
  void resolve() {
    final maps = widget.maps;
    lookup = maps is PlaceAdmissionResolver
        ? Future<PlaceInfo>.sync(
            () =>
                (maps as PlaceAdmissionResolver).resolveAdmission(widget.place),
          )
        : null;
  }

  @override
  void initState() {
    super.initState();
    resolve();
  }

  @override
  void didUpdateWidget(PlaceDetails oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.place != widget.place || oldWidget.maps != widget.maps)
      resolve();
  }

  @override
  Widget build(BuildContext context) {
    if (lookup == null)
      return _PlaceDetailsBody(
        place: widget.place,
        maps: widget.maps,
        controller: widget.controller,
        onRoute: widget.onRoute,
      );
    return FutureBuilder<PlaceInfo>(
      future: lookup,
      initialData: widget.place,
      builder: (context, snapshot) => _PlaceDetailsBody(
        place: snapshot.data ?? widget.place,
        maps: widget.maps,
        controller: widget.controller,
        onRoute: widget.onRoute,
        resolving: snapshot.connectionState != ConnectionState.done,
        failed: snapshot.hasError,
        onRetry: () => setState(resolve),
      ),
    );
  }
}

class _PlaceDetailsBody extends StatelessWidget {
  final PlaceInfo place;
  final MapService maps;
  final AppController controller;
  final ValueChanged<PlaceInfo>? onRoute;
  final bool resolving, failed;
  final VoidCallback? onRetry;
  const _PlaceDetailsBody({
    required this.place,
    required this.maps,
    required this.controller,
    this.onRoute,
    this.resolving = false,
    this.failed = false,
    this.onRetry,
  });
  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final saved = controller.data.savedPlaces[place.id];
          final now = DateTime.now();
          final visitPoints = RewardPolicy.availableVisitPoints(
            controller.data,
            place,
            now,
          );
          final claimedToday =
              controller.data.rewardedPlaces[place.id] == RewardPolicy.day(now);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                place.displayName,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 12),
              for (final walk in controller.data.realWalks.where(
                (w) =>
                    w.photo.isNotEmpty && w.visits.any((v) => v.id == place.id),
              ))
                ListTile(
                  leading: const Icon(Icons.photo_camera_outlined),
                  title: Text(walk.memoryCaption),
                  subtitle: const Text('이 장소의 방문 인증 기록에 연결된 추억'),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          WalkResultPage(record: walk, controller: controller),
                    ),
                  ),
                ),
              Text(place.address.isEmpty ? '주소 정보 없음' : place.address),
              Text('전화: ${place.phone.isEmpty ? '정보 없음' : place.phone}'),
              Text(
                '영업시간: ${place.admission?.openingHours.isNotEmpty == true ? '${place.admission!.openingHours} (자료 기준)' : '매장 확인 필요'}',
              ),
              const SizedBox(height: 20),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (onRoute != null)
                    FilledButton(
                      onPressed: resolving ? null : () => onRoute!(place),
                      child: const Text('여기까지 도보 경로'),
                    ),
                  OutlinedButton(
                    onPressed: () async {
                      try {
                        if (place.isEphemeral) {
                          await openSourceLink(place.url);
                        } else {
                          await maps.openPlace(place);
                        }
                      } catch (_) {
                        if (context.mounted)
                          feedback(context, '지도 앱을 열지 못했어요.');
                      }
                    },
                    child: Text(place.isEphemeral ? '카카오맵 상세 보기' : '지도 앱에서 확인'),
                  ),
                  if (place.phone.isNotEmpty)
                    TextButton.icon(
                      onPressed: () async {
                        try {
                          await Clipboard.setData(
                            ClipboardData(text: place.phone),
                          );
                          if (context.mounted)
                            feedback(context, '전화번호를 복사했어요.');
                        } catch (_) {
                          if (context.mounted)
                            feedback(context, '전화번호를 복사하지 못했어요.');
                        }
                      },
                      icon: const Icon(Icons.copy),
                      label: const Text('전화번호 복사'),
                    ),
                  if (place.address.isNotEmpty)
                    TextButton.icon(
                      icon: const Icon(Icons.copy_outlined),
                      label: const Text('주소 복사'),
                      onPressed: () async {
                        try {
                          await Clipboard.setData(
                            ClipboardData(
                              text: '${place.displayName}\n${place.address}',
                            ),
                          );
                          if (context.mounted)
                            feedback(context, '장소 이름과 주소를 복사했어요.');
                        } catch (_) {
                          if (context.mounted)
                            feedback(context, '주소를 복사하지 못했어요.');
                        }
                      },
                    ),
                ],
              ),
              const Divider(),
              if (failed) ...[
                const Text('동반 정보를 불러오지 못했어요. 저장된 정보가 있다면 함께 표시해요.'),
                TextButton(
                  onPressed: onRetry,
                  child: const Text('동반 정보 다시 불러오기'),
                ),
              ],
              if (resolving && place.admission?.hasEvidence != true) ...[
                const LinearProgressIndicator(semanticsLabel: '동반 정보 확인 중'),
                const Text('동반 정보를 확인하고 있어요.'),
              ] else if (!failed || place.admission?.hasEvidence == true)
                PetAdmissionPanel(policy: place.admission),
              if (!resolving &&
                  !failed &&
                  place.category == 'park' &&
                  place.admission?.hasEvidence != true)
                const Text(
                  '이 공원의 이름·위치 자료에는 동반 규정이 없고, 연결할 수 있는 동반 자료도 찾지 못했어요. 동반 불가라는 뜻은 아니며 관리기관 확인이 필요해요.',
                ),
              if (!place.isEphemeral)
                OutingChecklist(
                  key: ValueKey('outing-${place.id}'),
                  controller: controller,
                  place: place,
                ),
              const SizedBox(height: 12),
              Text(
                '장소 출처: ${place.source}\n검색 시각: ${dateLabel(place.fetchedAt.toLocal())}',
              ),
              if (place.referenceDate case final reference?)
                Text(
                  '공원 데이터 기준일: ${reference.year}-${reference.month.toString().padLeft(2, '0')}-${reference.day.toString().padLeft(2, '0')}',
                ),
              const SizedBox(height: 16),
              if (place.isEphemeral)
                const Text(
                  '카카오 검색 결과 · 현재 검색에서만 표시해요. 즐겨찾기·메모·방문 보상에는 저장하지 않아요. 동반 미확인은 동반 불가라는 뜻이 아니에요.',
                ),
              if (!place.isEphemeral)
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.tonalIcon(
                      onPressed: controller.busy
                          ? null
                          : () async {
                              if (saved != null &&
                                  (saved.note.isNotEmpty ||
                                      saved.access != PetAccess.unknown ||
                                      saved.preparedAt != null) &&
                                  !await confirm(
                                    context,
                                    '즐겨찾기를 해제할까요?',
                                    '이 장소의 개인 메모와 외출 준비 기록도 함께 삭제돼요.',
                                    action: '해제',
                                  ))
                                return;
                              if (context.mounted)
                                await saveAction(
                                  context,
                                  () => controller.toggleSavedPlace(place),
                                );
                            },
                      icon: Icon(
                        saved == null ? Icons.star_border : Icons.star,
                      ),
                      label: Text(saved == null ? '즐겨찾기 저장' : '즐겨찾기 해제'),
                    ),
                    OutlinedButton.icon(
                      onPressed: controller.busy
                          ? null
                          : () => showModalBottomSheet<void>(
                              context: context,
                              sheetAnimationStyle: modalMotion(context),
                              isScrollControlled: true,
                              showDragHandle: true,
                              builder: (context) => PlaceNoteEditor(
                                place: place,
                                controller: controller,
                              ),
                            ),
                      icon: const Icon(Icons.edit_note),
                      label: const Text('내 동반 조건 메모'),
                    ),
                  ],
                ),
              if (saved?.notedAt != null)
                Card(
                  elevation: 0,
                  color: beige,
                  margin: const EdgeInsets.symmetric(vertical: 12),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          '내가 기록한 정보 · 공식 확인 아님',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        Text(saved!.access.label),
                        if (saved.note.isNotEmpty) Text(saved.note),
                        Text(
                          '작성: ${dateLabel(saved.notedAt!.toLocal())}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: Colors.black54,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              if (place.rewardEligible)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        claimedToday
                            ? '오늘 이 장소의 방문 보상을 이미 받았어요.'
                            : visitPoints == 0
                            ? '오늘 방문 보상 잔여 한도가 없어요.'
                            : '다음 유효 산책에서 방문 보상 최대 +${visitPoints}P',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      const Text(
                        '100m·1분 이상 산책의 기본 보상을 먼저 반영한 예상 상한이에요. 정확한 GPS·체류 시간과 다른 방문 보상을 함께 확인한 뒤 종료 시 지급해요. 위험하거나 출입이 제한된 곳에는 들어가지 마세요.',
                      ),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    ),
  );
}

class PlaceNoteEditor extends StatefulWidget {
  final PlaceInfo place;
  final AppController controller;
  const PlaceNoteEditor({
    super.key,
    required this.place,
    required this.controller,
  });
  @override
  State<PlaceNoteEditor> createState() => _PlaceNoteEditorState();
}

class _PlaceNoteEditorState extends State<PlaceNoteEditor> {
  late final TextEditingController note;
  late PetAccess access;
  bool saving = false;
  @override
  void initState() {
    super.initState();
    final saved = widget.controller.data.savedPlaces[widget.place.id];
    note = TextEditingController(text: saved?.note ?? '');
    access = saved?.access ?? PetAccess.unknown;
  }

  @override
  void dispose() {
    note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !saving,
    child: SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          24,
          8,
          24,
          24 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '내 동반 조건 메모',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            Text(widget.place.displayName),
            const SizedBox(height: 12),
            const Text(
              '이 기기에 저장하는 개인 메모예요. 다른 사용자에게 공개하거나 공식 매장 정보로 표시하지 않아요. 저장하면 즐겨찾기에 추가돼요.',
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<PetAccess>(
              initialValue: access,
              decoration: const InputDecoration(labelText: '내가 기록할 동반 여부'),
              items: [
                for (final value in PetAccess.values)
                  DropdownMenuItem(value: value, child: Text(value.label)),
              ],
              onChanged: saving ? null : (v) => setState(() => access = v!),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: note,
              maxLength: 2000,
              minLines: 3,
              maxLines: 8,
              enabled: !saving,
              decoration: const InputDecoration(
                labelText: '확인한 조건과 출처 메모',
                hintText: '예: 전화 문의 날짜, 실내·실외, 목줄·케이지, 대여·몸무게 제한, 메뉴 등',
              ),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      setState(() => saving = true);
                      final saved = await saveAction(
                        context,
                        () => widget.controller.savePlaceNote(
                          widget.place,
                          note.text,
                          access,
                        ),
                      );
                      if (!mounted) return;
                      if (saved)
                        Navigator.pop(context);
                      else
                        setState(() => saving = false);
                    },
              child: Text(saving ? '저장 중…' : '즐겨찾기와 메모 저장'),
            ),
          ],
        ),
      ),
    ),
  );
}
