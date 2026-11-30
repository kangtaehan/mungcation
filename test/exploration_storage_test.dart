import 'package:flutter_test/flutter_test.dart';
import 'package:mungcation/models/app_data.dart';
import 'package:mungcation/models/exploration_stamp.dart';
import 'package:mungcation/services/backup_service.dart';

void main() {
  test('exploration stamps survive unrelated state updates', () {
    final raw = AppData().toJson();
    raw['exploration'] = {
      'rose': {'walkId': 'walk-1', 'visitedAt': '2026-11-20T12:00:00.000'},
    };
    final saved = AppData.fromJson(raw).copyWith(coins: 99).toJson();
    expect(saved['exploration'], raw['exploration']);
  });
  test('backup rejects a badge without its originating real walk', () {
    final data = AppData(
      pet: const PetProfile(name: '몽이'),
      exploration: {
        'rose': ExplorationStamp('missing', DateTime(2026, 11, 20)),
      },
    );
    expect(() => BackupService.validate(data), throwsFormatException);
  });
}
