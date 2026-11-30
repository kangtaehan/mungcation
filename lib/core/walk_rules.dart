/// Initial MVP tuning values, not a finalized rewards or fraud policy.
/// Changes require GPS/reward regression tests and outdoor device verification.
abstract final class WalkRules {
  static const basePoints = 20,
      visitPoints = 30,
      dailyPointCap = 120,
      walkXp = 20;
  static const minimumSeconds = 60, minimumMeters = 100.0;
  static const maximumAccuracy = 35.0, visitAccuracy = 20.0;
  static const maximumFixAge = Duration(seconds: 20);
  static const segmentGapSeconds = 90, maximumSpeed = 4.5;
  static const minimumMovement = 5.0, jitterAccuracyFactor = .35;
  static const visitRadius = 60.0, visitGapSeconds = 25;
  static const visitDwell = Duration(seconds: 10);
  static const checkpointSeconds = 10;
}
