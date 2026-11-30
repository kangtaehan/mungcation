import 'package:flutter/material.dart';
import '../core/ui.dart';
import '../core/walk_rules.dart';
import '../models/walk_data.dart';
import '../services/app_controller.dart';
import '../services/source_link.dart';
import '../widgets/pet_admission_panel.dart';
import 'history_page.dart';

class ExplorationPage extends StatelessWidget {
  final AppController controller;
  final ValueChanged<PlaceInfo>? onDestination;
  const ExplorationPage({
    super.key,
    required this.controller,
    this.onDestination,
  });
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('탐험 도감')),
    body: ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final targets = controller.explorationCatalog.targets;
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              '${controller.data.pet?.name ?? '강아지'}와 모은 산책 추억',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            const Text(
              '몽촌토성역 주변 · 삼척시 시범 도감\n공개자료의 동반 규정을 확인한 장소예요. 현장 허용 구역과 운영 상황은 방문 전에 다시 확인해 주세요.',
            ),
            const SizedBox(height: 12),
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              leading: const Icon(Icons.info_outline),
              title: const Text('배지 획득 조건'),
              subtitle: const Text('실제 산책 · GPS 방문 인증'),
              children: [
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpace.lg),
                  child: Text(
                    '획득 조건: 실제 산책 ${WalkRules.minimumMeters.toInt()}m·${WalkRules.minimumSeconds}초 이상 + 대표 좌표 ${WalkRules.visitRadius.toInt()}m 안에서 GPS 오차를 포함해 ${WalkRules.visitDwell.inSeconds}초 체류. 오차 ${WalkRules.visitAccuracy.toInt()}m 이하의 실제 위치가 필요해요.\n배지 자체의 추가 포인트는 없고, 산책 포인트·XP는 기존 지급 기준과 일일 한도를 따라요.',
                  ),
                ),
              ],
            ),
            if (controller.explorationError != null) ...[
              Text(controller.explorationError!),
              TextButton(
                onPressed: controller.loadExploration,
                child: const Text('탐험 자료 다시 읽기'),
              ),
            ],
            if (targets.isEmpty && controller.explorationError == null)
              const Text('현재 공개 동반 근거를 확인할 수 있는 지정 장소가 없어요.'),
            for (final target in targets)
              Builder(
                builder: (context) {
                  final stamp = controller.data.exploration[target.id];
                  final record = stamp == null
                      ? null
                      : controller.data.realWalks
                            .where((r) => r.id == stamp.walkId)
                            .firstOrNull;
                  return Card(
                    margin: const EdgeInsets.only(top: 16),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                stamp == null
                                    ? Icons.lock_outline
                                    : Icons.workspace_premium_outlined,
                                color: forest,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  target.badge,
                                  style: Theme.of(
                                    context,
                                  ).textTheme.titleMedium,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            '${target.region} · ${target.place.displayName}',
                          ),
                          Text(
                            stamp == null
                                ? '미획득 · GPS 산책으로 방문해 보세요.'
                                : '획득 · ${dateLabel(stamp.visitedAt)}',
                          ),
                          Text(target.place.address),
                          const SizedBox(height: 8),
                          Text(target.notice),
                          if (record != null)
                            TextButton.icon(
                              icon: const Icon(Icons.history),
                              label: const Text('획득한 산책 기록'),
                              onPressed: () => Navigator.push(
                                context,
                                MaterialPageRoute<void>(
                                  builder: (_) => WalkResultPage(
                                    record: record,
                                    controller: controller,
                                  ),
                                ),
                              ),
                            ),
                          OutlinedButton.icon(
                            icon: const Icon(Icons.map_outlined),
                            label: const Text('지도에서 경로 보기'),
                            onPressed: onDestination == null
                                ? null
                                : () {
                                    Navigator.pop(context);
                                    onDestination!(target.place);
                                  },
                          ),
                          ExpansionTile(
                            tilePadding: EdgeInsets.zero,
                            title: const Text('동반 규정·정보 출처'),
                            children: [
                              PetAdmissionPanel(policy: target.place.admission),
                              TextButton(
                                onPressed: () async {
                                  try {
                                    await openSourceLink(target.sourceUrl);
                                  } catch (_) {
                                    if (context.mounted)
                                      feedback(
                                        context,
                                        '공식 안내를 열지 못했어요. 잠시 뒤 다시 시도해 주세요.',
                                      );
                                  }
                                },
                                child: const Text('시설 공식 안내 확인'),
                              ),
                              const Text(
                                '좌표·규정: 한국관광공사 공공자료 스냅샷. 수집일은 현장 확인일이 아니에요.',
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
          ],
        );
      },
    ),
  );
}
