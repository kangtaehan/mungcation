class ExplorationStamp {
  final String walkId;
  final DateTime visitedAt;
  const ExplorationStamp(this.walkId, this.visitedAt);
  Map<String, dynamic> toJson() => {
    'walkId': walkId,
    'visitedAt': visitedAt.toIso8601String(),
  };
  factory ExplorationStamp.fromJson(Map<String, dynamic> json) {
    final id = json['walkId'] as String;
    if (id.isEmpty) throw const FormatException('산책 식별자가 없는 탐험 기록');
    return ExplorationStamp(id, DateTime.parse(json['visitedAt'] as String));
  }
}
