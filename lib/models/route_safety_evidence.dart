/// Evidence is from mapped OSM features, not an on-site safety certification.
class RouteSafetyEvidence {
  final double mappedMeters, totalMeters;
  final bool crossingsVerified, accessVerified;
  final DateTime retrievedAt;
  final List<int> wayIds;
  const RouteSafetyEvidence({
    required this.mappedMeters,
    required this.totalMeters,
    required this.crossingsVerified,
    required this.accessVerified,
    required this.retrievedAt,
    this.wayIds = const [],
  });
  double get fraction =>
      !totalMeters.isFinite || totalMeters <= 0 || !mappedMeters.isFinite
      ? 0
      : (mappedMeters / totalMeters).clamp(0.0, 1.0);
  bool get complete =>
      totalMeters.isFinite &&
      totalMeters > 0 &&
      mappedMeters.isFinite &&
      mappedMeters <= totalMeters + .01 &&
      fraction >= .999 &&
      crossingsVerified &&
      accessVerified;

  RouteSafetyEvidence combine(RouteSafetyEvidence other) => RouteSafetyEvidence(
    mappedMeters: mappedMeters + other.mappedMeters,
    totalMeters: totalMeters + other.totalMeters,
    crossingsVerified: crossingsVerified && other.crossingsVerified,
    accessVerified: accessVerified && other.accessVerified,
    retrievedAt: retrievedAt.isBefore(other.retrievedAt)
        ? retrievedAt
        : other.retrievedAt,
    wayIds: List.unmodifiable({...wayIds, ...other.wayIds}),
  );
}
