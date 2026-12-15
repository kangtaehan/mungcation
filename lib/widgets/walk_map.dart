import 'android_walk_map.dart';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart' show TileProvider;
import '../models/walk_data.dart';
import '../services/android_map_configuration.dart';
import 'map_explorer_layout.dart';
import 'vworld_navigation_map.dart';
import 'vworld_scene_map.dart';
import '../services/vworld_scene_protocol.dart';
import '../services/garden_scene_driver.dart';

class WalkMap extends StatefulWidget {
  final List<GeoSample> samples, route;
  final List<PlaceInfo> places;
  final Map<String, String> placeLabels;
  final GeoSample? current;
  final ValueChanged<String>? onPlace;
  final int centerRequest;
  final int focusRequest;
  final bool fit, enabled;
  final bool focusPlaces;
  final bool navigationActive;
  final String? navigationLabel;
  final bool showBadge;
  final Color routeColor;
  final AndroidMapConfiguration? configuration;
  final TileProvider? tileProvider;
  const WalkMap({
    super.key,
    this.samples = const [],
    this.route = const [],
    this.places = const [],
    this.placeLabels = const {},
    this.current,
    this.onPlace,
    this.centerRequest = 0,
    this.focusRequest = 0,
    this.fit = false,
    this.focusPlaces = false,
    this.navigationActive = false,
    this.navigationLabel,
    this.enabled = true,
    this.showBadge = true,
    this.routeColor = const Color(0xFF28734E),
    this.configuration,
    this.tileProvider,
  });
  @override
  State<WalkMap> createState() => _WalkMapState();
}

class _WalkMapState extends State<WalkMap> {
  late final AndroidMapConfiguration configuration =
      widget.configuration ?? AndroidMapConfiguration.instance;
  bool navigation3D = true;
  bool get supported => !kIsWeb && (Platform.isIOS || Platform.isAndroid);

  @override
  void didUpdateWidget(WalkMap old) {
    super.didUpdateWidget(old);
    if (!old.navigationActive && widget.navigationActive) navigation3D = true;
    if (old.focusRequest != widget.focusRequest) navigation3D = false;
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: configuration,
    builder: (context, _) => buildMap(context),
  );

  Widget buildMap(BuildContext context) {
    if (!widget.enabled)
      return const ColoredBox(
        color: Color(0xFFE8F0E7),
        child: Center(child: Icon(Icons.map_outlined)),
      );
    if (supported &&
        configuration.preferGarden &&
        widget.tileProvider == null) {
      return VWorldSceneMap(
        key: const ValueKey('garden-native-map'),
        garden: true,
        endpoints: configuration.value,
        current: widget.current,
        samples: widget.samples,
        route: widget.route,
        places: widget.places,
        placeLabels: widget.placeLabels,
        onPlace: widget.onPlace,
        navigationActive: widget.navigationActive,
        instruction: widget.navigationLabel,
        centerRequest: widget.centerRequest,
        focusRequest: widget.focusRequest,
        focusPlaces: widget.focusPlaces,
        overview: widget.fit,
        routeColor: widget.routeColor,
        driverFactory: () => GardenSceneDriver(),
        documentLoader: (_) async => '',
        onFlat: () {},
      );
    }
    final nativeNavigation =
        supported &&
        configuration.canDisplayVWorld &&
        widget.navigationActive &&
        widget.route.length > 1 &&
        widget.tileProvider == null;
    final buildingScene =
        supported &&
        configuration.canDisplayVWorld &&
        vworldSceneKey(configuration.value) != null &&
        widget.tileProvider == null;
    if (supported &&
        configuration.canDisplayVWorld &&
        vworldSceneKey(configuration.value) != null &&
        navigation3D &&
        widget.tileProvider == null) {
      return VWorldSceneMap(
        key: ValueKey('buildings-${configuration.value.tiles}'),
        endpoints: configuration.value,
        current: widget.current,
        samples: widget.samples,
        route: widget.route,
        places: widget.places,
        placeLabels: widget.placeLabels,
        onPlace: widget.onPlace,
        navigationActive: widget.navigationActive,
        instruction: widget.navigationLabel,
        centerRequest: widget.centerRequest,
        focusRequest: widget.focusRequest,
        focusPlaces: widget.focusPlaces,
        overview: widget.fit,
        routeColor: widget.routeColor,
        onFlat: () => setState(() => navigation3D = false),
      );
    }
    if (nativeNavigation && navigation3D) {
      return VWorldNavigationMap(
        key: ValueKey(configuration.value.tiles),
        endpoints: configuration.value,
        samples: widget.samples,
        route: widget.route,
        current: widget.current,
        instruction: widget.navigationLabel,
        routeColor: widget.routeColor,
        centerRequest: widget.centerRequest,
        onFlat: () => setState(() => navigation3D = false),
      );
    }
    final raster = AndroidWalkMap(
      navigationActive: widget.navigationActive,
      navigationLabel: widget.navigationLabel,
      configuration: configuration,
      tileProvider: widget.tileProvider,
      showBadge: widget.showBadge,
      samples: widget.samples,
      route: widget.route,
      places: widget.places,
      placeLabels: widget.placeLabels,
      current: widget.current,
      onPlace: widget.onPlace,
      centerRequest: widget.centerRequest,
      focusRequest: widget.focusRequest,
      fit: widget.fit,
      focusPlaces: widget.focusPlaces,
      routeColor: widget.routeColor,
    );
    if (!nativeNavigation && !buildingScene) return raster;
    return Stack(
      children: [
        Positioned.fill(child: raster),
        Positioned(
          right: 12,
          bottom: MapSheetInset.of(context) + 40,
          child: IconButton.filledTonal(
            tooltip: '3D 지도 보기',
            onPressed: () => setState(() => navigation3D = true),
            icon: const Icon(Icons.view_in_ar_outlined),
          ),
        ),
      ],
    );
  }
}
