import '../models/saved_place.dart';
import '../core/walk_rules.dart';
import '../models/exploration_stamp.dart';
import 'exploration_catalog.dart';
import 'package:flutter/foundation.dart';
import '../models/app_data.dart';
import '../models/walk_data.dart';
import '../models/catalog.dart';
import 'local_repository.dart';
import 'media_store.dart';

class RewardPolicy {
  static const base = WalkRules.basePoints,
      park = WalkRules.visitPoints,
      minSeconds = WalkRules.minimumSeconds,
      minMeters = WalkRules.minimumMeters,
      dailyCap = WalkRules.dailyPointCap,
      experience = WalkRules.walkXp;
  static String day(DateTime value) =>
      '${value.year}-${value.month}-${value.day}';

  /// Upper bound for one park in the next qualifying walk. The walk's base
  /// reward is settled first; other confirmed visits can reduce this amount.
  static int availableVisitPoints(AppData data, PlaceInfo place, DateTime now) {
    final today = day(now);
    if (!place.rewardEligible || data.rewardedPlaces[place.id] == today)
      return 0;
    return (dailyCap - (data.dailyRewards[today] ?? 0) - base).clamp(0, park);
  }
}

class AppController extends ChangeNotifier {
  final AppRepository repository;
  final MediaStore media;
  final Future<ExplorationCatalog> Function() _explorationLoader;
  AppController(
    this.repository, {
    Future<ExplorationCatalog> Function()? explorationLoader,
    MediaStore? media,
  }) : media = media ?? MediaStore.instance,
       _explorationLoader = explorationLoader ?? ExplorationCatalog.load;
  Future<void>? _explorationLoading;
  ExplorationCatalog explorationCatalog = ExplorationCatalog([]);
  String? explorationError;
  Future<void> loadExploration() => _explorationLoading ??= _readExploration()
      .whenComplete(() => _explorationLoading = null);
  Future<void> _readExploration() async {
    try {
      explorationCatalog = await _explorationLoader();
      explorationError = null;
    } catch (_) {
      explorationError = '탐험 자료를 읽지 못했어요. 다시 시도해 주세요.';
    }
    changed();
  }

  AppData data = AppData();
  bool loading = true;
  int _writes = 0;
  bool get busy => _writes > 0;
  String? error;
  Future<void> _tail = Future.value();
  bool _disposed = false;
  void changed() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  Future<void> load() async {
    loading = true;
    error = null;
    changed();
    try {
      data = await repository.load();
    } catch (_) {
      error = '저장된 데이터를 읽지 못했어요. 다시 시도해 주세요.';
    }
    loading = false;
    changed();
  }

  Future<bool> update(AppData Function(AppData) change) => _write(change);
  Future<bool> restoreData(AppData replacement) {
    if (busy) return Future.value(false);
    return _write((current) {
      if (current.draft != null) throw StateError('진행 중인 산책이 있어요.');
      return replacement;
    }, recover: true);
  }

  Future<bool> _write(
    AppData Function(AppData) change, {
    bool recover = false,
  }) {
    if (loading || (error != null && !recover)) return Future.value(false);
    _writes++;
    changed();
    final action = _tail.then((_) async {
      final next = change(data);
      await repository.save(next);
      data = next;
      if (recover) error = null;
      return true;
    });
    _tail = action.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return action.whenComplete(() {
      _writes--;
      changed();
    });
  }

  Future<bool> commit(AppData next) =>
      busy ? Future.value(false) : update((_) => next);
  Future<bool> purchase(String id, String name, int price) async {
    final item = cosmetics.where((e) => e.id == id).firstOrNull;
    if (item == null ||
        item.price != price ||
        busy ||
        (!data.owned.contains(id) && data.level < item.minLevel))
      return false;
    if (!data.owned.contains(id) && data.coins < price) return false;
    return update((d) {
      final owned = d.owned.contains(id);
      final equipment = {...d.equipment}
        ..removeWhere((e) => slotFor(e) == slotFor(id))
        ..add(id);
      return d.copyWith(
        coins: owned ? d.coins : d.coins - price,
        owned: {...d.owned, id},
        equipment: equipment,
        wallet: owned
            ? d.wallet
            : [WalletEntry('$name 구매', -price, DateTime.now()), ...d.wallet],
      );
    });
  }

  Future<bool> toggleEquipment(String id) {
    if (!data.owned.contains(id)) return Future.value(false);
    return update((d) {
      final selected = {...d.equipment};
      if (!selected.remove(id)) {
        selected.removeWhere((e) => slotFor(e) == slotFor(id));
        selected.add(id);
      }
      return d.copyWith(equipment: selected);
    });
  }

  Future<bool> buyFurniture(String id) {
    final item = furnitureCatalog.where((e) => e.id == id).firstOrNull;
    if (item == null ||
        busy ||
        data.owned.contains(id) ||
        data.coins < item.price)
      return Future.value(false);
    return update(
      (d) => d.copyWith(
        coins: d.coins - item.price,
        owned: {...d.owned, id},
        furniture: {
          ...d.furniture,
          id: id == 'poster' ? [.26, .12] : [.75, .65],
        },
        wallet: [
          WalletEntry('${item.name} 구매', -item.price, DateTime.now()),
          ...d.wallet,
        ],
      ),
    );
  }

  Future<bool> finishDemo(int seconds, Set<String> visits, int bonus) => update(
    (d) => d.copyWith(
      coins: d.coins + 20 + bonus,
      walks: [
        DemoWalk(DateTime.now(), seconds, 20 + bonus, visits.toList()),
        ...d.walks,
      ],
      wallet: [
        WalletEntry('산책 체험 보상 · 데모', 20 + bonus, DateTime.now()),
        ...d.wallet,
      ],
    ),
  );
  Future<bool> checkpoint(WalkDraft draft) => update((d) {
    if (d.draft?.id != draft.id &&
        d.realWalks.any((walk) => walk.id == draft.id)) {
      return d;
    }
    return d.copyWith(draft: draft);
  });
  Future<bool> discardDraft() => update((d) => d.copyWith(clearDraft: true));
  Future<WalkRecord?> finishWalk(WalkDraft draft, DateTime now) async {
    final pendingCatalog = _explorationLoading;
    if (pendingCatalog != null &&
        draft.visits.any(
          (v) => ExplorationCatalog.pilotPlaceIds.contains(v.id),
        )) {
      await pendingCatalog;
    }
    WalkRecord? result;
    await update((d) {
      final existing = d.realWalks.where((e) => e.id == draft.id).firstOrNull;
      if (existing != null) {
        result = existing;
        return d.draft?.id == draft.id ? d.copyWith(clearDraft: true) : d;
      }
      final day = RewardPolicy.day(now),
          earned = d.dailyRewards[RewardPolicy.day(now)] ?? 0;
      final qualifying =
          draft.seconds >= RewardPolicy.minSeconds &&
          trackDistance(draft.samples) >= RewardPolicy.minMeters;
      var remaining = (RewardPolicy.dailyCap - earned).clamp(
        0,
        RewardPolicy.dailyCap,
      );
      final base = qualifying ? remaining.clamp(0, RewardPolicy.base) : 0;
      remaining -= base;
      final confirmed = <Visit>[];
      final stamps = {...d.exploration};
      for (final target in explorationCatalog.targets) {
        if (!qualifying || stamps.containsKey(target.id)) continue;
        final visit = draft.visits
            .where(
              (v) =>
                  v.id == target.place.id &&
                  !v.time.isBefore(draft.startedAt) &&
                  !v.time.isAfter(now),
            )
            .firstOrNull;
        if (visit != null)
          stamps[target.id] = ExplorationStamp(draft.id, visit.time);
      }
      final ledger = {...d.rewardedPlaces};
      for (final visit in draft.visits) {
        // Curated KTO attractions earn a collection stamp, not an additional
        // duplicate park payment when a city-park record also exists nearby.
        if (ExplorationCatalog.pilotPlaceIds.contains(visit.id)) continue;
        if (!qualifying || remaining <= 0 || ledger[visit.id] == day) continue;
        final points = remaining.clamp(0, RewardPolicy.park);
        remaining -= points;
        ledger[visit.id] = day;
        confirmed.add(Visit(visit.id, visit.name, visit.time, points));
      }
      final points = base + confirmed.fold<int>(0, (a, b) => a + b.points),
          xp = qualifying && base > 0 ? RewardPolicy.experience : 0;
      final record = WalkRecord(
        id: draft.id,
        petName: d.pet?.name ?? '',
        startedAt: draft.startedAt,
        endedAt: now,
        seconds: draft.seconds,
        points: points,
        xp: xp,
        samples: draft.samples,
        visits: confirmed,
      );
      result = record;
      return d.copyWith(
        exploration: stamps,
        coins: d.coins + points,
        xp: d.xp + xp,
        realWalks: [record, ...d.realWalks],
        clearDraft: d.draft?.id == draft.id,
        rewardedPlaces: ledger,
        dailyRewards: {...d.dailyRewards, day: earned + points},
        wallet: points == 0
            ? d.wallet
            : [WalletEntry('산책 완료 · 앱 포인트', points, now), ...d.wallet],
      );
    });
    return result;
  }

  Future<void> _cleanWalkPhotos(Iterable<String> names) async {
    for (final name in names.toSet()) {
      if (name.isEmpty || data.photoNames.contains(name)) continue;
      try {
        await media.delete(name);
      } catch (_) {
        /* Retry on backup media cleanup. */
      }
    }
  }

  Future<bool> setWalkPhoto(String id, String photo) async {
    if (photo.isNotEmpty &&
        !RegExp(r'^[a-zA-Z0-9_-]+\.(jpg|png|jpeg)$').hasMatch(photo))
      return false;
    String old = '';
    final saved = await _editWalk(id, (walk) {
      old = walk.photo;
      return walk.copyWith(photo: photo, photoPending: false);
    });
    if (saved) await _cleanWalkPhotos([old]);
    return saved;
  }

  Future<bool> setWalkPhotoPending(String id, bool pending) => _editWalk(
    id,
    (walk) => walk.copyWith(photoPending: pending),
    clearOtherPhotoPending: pending,
  );

  Future<bool> _editWalk(
    String id,
    WalkRecord Function(WalkRecord) edit, {
    bool clearOtherPhotoPending = false,
  }) async {
    bool found = false;
    final saved = await update((d) {
      final index = d.realWalks.indexWhere((w) => w.id == id);
      if (index < 0) return d;
      found = true;
      final walks = [
        for (final walk in d.realWalks)
          if (clearOtherPhotoPending && walk.id != id && walk.photoPending)
            walk.copyWith(photoPending: false)
          else
            walk,
      ];
      walks[index] = edit(walks[index]);
      return d.copyWith(realWalks: walks);
    });
    return saved && found;
  }

  Future<bool> deleteWalk(String id) async {
    final photos = <String>[];
    final saved = await update((d) {
      photos.addAll(d.realWalks.where((w) => w.id == id).map((w) => w.photo));
      return d.copyWith(
        realWalks: d.realWalks.where((w) => w.id != id).toList(),
        exploration: Map.fromEntries(
          d.exploration.entries.where((e) => e.value.walkId != id),
        ),
      );
    });
    if (saved) await _cleanWalkPhotos(photos);
    return saved;
  }

  Future<bool> deleteAllLocationData() async {
    final photos = <String>[];
    final saved = await update((d) {
      photos.addAll(d.realWalks.map((w) => w.photo));
      return d.copyWith(
        realWalks: [],
        clearDraft: true,
        rewardedPlaces: {},
        exploration: {},
      );
    });
    if (saved) await _cleanWalkPhotos(photos);
    return saved;
  }

  Future<bool> toggleSavedPlace(PlaceInfo place) {
    if (place.isEphemeral) return Future.value(false);
    return update((d) {
      final saved = {...d.savedPlaces};
      if (saved.containsKey(place.id)) {
        saved.remove(place.id);
      } else {
        saved[place.id] = SavedPlace(place: place);
      }
      return d.copyWith(savedPlaces: saved);
    });
  }

  Future<bool> savePlaceNote(PlaceInfo place, String note, PetAccess access) {
    if (place.isEphemeral || note.trim().length > 2000)
      return Future.value(false);
    return update(
      (d) => d.copyWith(
        savedPlaces: {
          ...d.savedPlaces,
          place.id: SavedPlace(
            place: place,
            note: note.trim(),
            access: access,
            notedAt: DateTime.now(),
            preparation: d.savedPlaces[place.id]?.preparation ?? const {},
            preparedAt: d.savedPlaces[place.id]?.preparedAt,
          ),
        },
      ),
    );
  }

  Future<bool> savePlacePreparation(PlaceInfo place, Set<String> items) {
    if (place.isEphemeral) return Future.value(false);
    final checked = Set<String>.unmodifiable(items);
    if (!SavedPlace.preparationItems.keys.toSet().containsAll(checked))
      return Future.value(false);
    return update((data) {
      final old = data.savedPlaces[place.id];
      return data.copyWith(
        savedPlaces: {
          ...data.savedPlaces,
          place.id: SavedPlace(
            place: place,
            note: old?.note ?? '',
            access: old?.access ?? PetAccess.unknown,
            notedAt: old?.notedAt,
            preparation: checked,
            preparedAt: DateTime.now(),
          ),
        },
      );
    });
  }
}
