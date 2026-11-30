import 'walk_data.dart';

class PedestrianRouteOptions {
  final WalkingRoute? fastest, preferred;
  final String notice;
  const PedestrianRouteOptions({
    this.fastest,
    this.preferred,
    required this.notice,
  });
}
