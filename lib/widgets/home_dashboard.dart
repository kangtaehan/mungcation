import 'package:flutter/material.dart';

import '../core/ui.dart';
import 'adaptive_layout.dart';

class HomeDashboard extends StatelessWidget {
  final Widget room;
  final String distance;
  final String duration;
  final bool walkInProgress;
  final String petName;
  final int level, xp, points;
  final VoidCallback onNotifications;
  final VoidCallback onWalk;
  final VoidCallback onMap;
  final VoidCallback onPlaces;
  final VoidCallback onDecorate;
  final VoidCallback onHistory;

  const HomeDashboard({
    super.key,
    required this.room,
    required this.distance,
    required this.duration,
    required this.walkInProgress,
    this.petName = '강아지',
    this.level = 1,
    this.xp = 0,
    this.points = 0,
    required this.onNotifications,
    required this.onWalk,
    required this.onMap,
    required this.onPlaces,
    required this.onDecorate,
    required this.onHistory,
  });

  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 720),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: mist,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(Icons.pets, color: forest, size: 22),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  '멍케이션',
                  style: TextStyle(
                    color: forest,
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -.7,
                  ),
                ),
              ),
              IconButton(
                tooltip: '알림',
                onPressed: onNotifications,
                icon: const Icon(
                  Icons.notifications_outlined,
                  color: mutedInk,
                  size: 24,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Text(
            '오늘도 가볍게, 함께 걸어요.',
            style: TextStyle(color: mutedInk, fontSize: 14),
          ),
          const SizedBox(height: 16),
          room,
          const SizedBox(height: AppSpace.md),
          Container(
            padding: const EdgeInsets.all(AppSpace.md),
            decoration: BoxDecoration(
              color: paper,
              borderRadius: BorderRadius.circular(AppRadius.card),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: AppSpace.lg,
                  runSpacing: AppSpace.xs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'Lv.$level · $petName',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Semantics(
                      label: '보유 포인트 $points',
                      child: Text(
                        '$points P',
                        style: const TextStyle(
                          color: forest,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpace.sm),
                LinearProgressIndicator(
                  value: (xp % 100) / 100,
                  minHeight: 5,
                  borderRadius: BorderRadius.circular(4),
                  semanticsLabel: '강아지 성장 경험치',
                  semanticsValue: '${xp % 100}',
                ),
                const SizedBox(height: AppSpace.xs),
                Text(
                  '${xp % 100} / 100 XP',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: onWalk,
            icon: const Icon(Icons.pets, size: 22),
            label: Text(
              walkInProgress ? '진행 중인 산책 보기' : '산책 시작하기',
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
            ),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(56),
              backgroundColor: forest,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
            ),
          ),
          const SizedBox(height: 18),
          AdaptiveTiles(
            children: [
              _ActionCard(
                icon: Icons.map_outlined,
                title: '산책 지도',
                subtitle: '보행 정보 · 경로',
                onTap: onMap,
              ),
              _ActionCard(
                icon: Icons.storefront_outlined,
                title: '동반 매장',
                subtitle: '카페 · 식당 · 숙소',
                onTap: onPlaces,
              ),
              _ActionCard(
                icon: Icons.chair_outlined,
                title: '내 방 꾸미기',
                subtitle: '가구 · 아이템',
                onTap: onDecorate,
              ),
            ],
          ),
          const SizedBox(height: 18),
          Material(
            color: paper,
            borderRadius: BorderRadius.circular(18),
            child: InkWell(
              onTap: onHistory,
              borderRadius: BorderRadius.circular(18),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 15, 14, 18),
                child: Column(
                  children: [
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            '오늘의 산책 기록',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const Text('더보기', style: TextStyle(color: mutedInk)),
                        const Icon(Icons.chevron_right, color: Colors.black54),
                      ],
                    ),
                    const SizedBox(height: 16),
                    AdaptiveTiles(
                      minItemWidth: 110,
                      maxColumns: 2,
                      gap: 16,
                      children: [
                        _Stat(icon: Icons.location_on, value: distance),
                        _Stat(icon: Icons.schedule, value: duration),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _ActionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _ActionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Material(
    color: paper,
    borderRadius: BorderRadius.circular(18),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.card),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: mist,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: forest, size: AppIconSize.standard),
            ),
            const SizedBox(height: 10),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12, color: mutedInk),
            ),
          ],
        ),
      ),
    ),
  );
}

class _Stat extends StatelessWidget {
  final IconData icon;
  final String value;

  const _Stat({required this.icon, required this.value});

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      Icon(icon, color: forest, size: 28),
      const SizedBox(width: 8),
      Flexible(
        child: Text(
          value,
          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
        ),
      ),
    ],
  );
}
