import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:maplibre_gl/maplibre_gl.dart' as ml;
import 'package:mungcation/services/illustrated_map_style.dart';
import 'package:mungcation/models/walk_data.dart';
import 'package:mungcation/widgets/illustrated_walk_map.dart';
import 'package:mungcation/widgets/android_walk_map.dart';

class AtlasProbe extends ml.MapLibreMethodChannel {
  bool placesSupplied = false;
  @override
  Future<void> setGeoJsonSource(String id, Map<String, dynamic> data) async {
    await super.setGeoJsonSource(id, data);
    if (id == 'places') placesSupplied = (data['features'] as List).isNotEmpty;
  }
}

Future<List<int>> markerPixels(
  Uint8List png,
  Rect bounds,
  double logicalWidth,
) async {
  final codec = await ui.instantiateImageCodec(png);
  final frame = await codec.getNextFrame();
  final image = frame.image;
  try {
    final bytes = (await image.toByteData())!;
    final ratio = image.width / logicalWidth;
    final area = Rect.fromLTRB(
      bounds.left * ratio,
      bounds.top * ratio,
      bounds.right * ratio,
      bounds.bottom * ratio,
    );
    var icon = 0, text = 0;
    for (
      var y = (area.top + area.height * .3).floor();
      y < area.top + area.height * .8;
      y++
    ) {
      for (
        var x = (area.left + area.width * .2).floor();
        x < area.left + area.width * .8;
        x++
      ) {
        final offset = (y * image.width + x) * 4;
        final r = bytes.getUint8(offset),
            g = bytes.getUint8(offset + 1),
            b = bytes.getUint8(offset + 2);
        if (r < 85 && g >= 60 && g < 150 && b < 120 && g > r + 18) {
          if (y > area.top + area.height * .46 &&
              y < area.top + area.height * .55 &&
              x > area.left + area.width * .3 &&
              x < area.left + area.width * .7)
            icon++;
          if (y < area.top + area.height * .46) text++;
        }
      }
    }
    return [icon, text];
  } finally {
    image.dispose();
    codec.dispose();
  }
}

/// Real tile/SDK smoke test; fixed QA camera, never a real GPS claim.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('native illustrated style loads Korean urban vector tiles', (
    tester,
  ) async {
    ml.MapLibreMapController? controller;
    var loaded = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ml.MapLibreMap(
            styleString: jsonEncode(illustratedMapStyle()),
            initialCameraPosition: const ml.CameraPosition(
              target: ml.LatLng(37.515, 127.112),
              zoom: 16.5,
              tilt: 45,
              bearing: -25,
            ),
            annotationOrder: const [],
            onMapCreated: (map) => controller = map,
            onStyleLoadedCallback: () => loaded = true,
          ),
        ),
      ),
    );
    List roads = [];
    for (var attempt = 0; attempt < 30; attempt++) {
      await tester.pump(const Duration(seconds: 2));
      if (!loaded || controller == null) continue;
      roads = await controller!.querySourceFeatures(
        'openmaptiles',
        'transportation',
        null,
      );
      if (roads.isNotEmpty) break;
    }
    expect(loaded, true, reason: 'The native SDK must parse the custom style');
    expect(
      roads,
      isNotEmpty,
      reason: 'Must retrieve real tiles, not a blank background',
    );
    expect(
      await controller!.getLayerIds(),
      containsAll(['park', 'buildings', 'road-label']),
    );
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });

  testWidgets('projected place icon and Korean memory label render real pixels', (
    tester,
  ) async {
    final factory = ml.MapLibrePlatform.createInstance;
    final probe = AtlasProbe();
    ml.MapLibrePlatform.createInstance = () => probe;
    String? selected;
    final now = DateTime(2026, 11, 25);
    final place = PlaceInfo(
      id: 'qa:park',
      name: 'QA 산책 추억 장소',
      address: '통합 검사 전용 가상 이름',
      category: 'park',
      location: GeoSample(37.515, 127.112, 5, now),
      fetchedAt: now,
      source: 'QA fixture',
    );
    try {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 320,
                height: 400,
                child: IllustratedWalkMap(
                  samples: const [],
                  route: const [],
                  places: [place],
                  placeLabels: {place.id: '2026년 11월 25일 강아지와 함께 산책한 추억'},
                  current: null,
                  onPlace: (id) => selected = id,
                  onFallback: () {},
                  centerRequest: 0,
                  fit: false,
                  showBadge: false,
                  routeColor: Colors.green,
                ),
              ),
            ),
          ),
        ),
      );
      var labelVisible = false;
      var positioned = false;
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(seconds: 2));
        if (!probe.placesSupplied) continue;
        if (!positioned) {
          debugPrint('QA: places supplied; setting a flat inspection camera');
          await probe
              .animateCamera(
                ml.CameraUpdate.newCameraPosition(
                  const ml.CameraPosition(
                    target: ml.LatLng(37.515, 127.112),
                    zoom: 17,
                    tilt: 0,
                  ),
                ),
                duration: const Duration(milliseconds: 250),
              )
              .timeout(const Duration(seconds: 10));
          positioned = true;
        }
        await tester.pump(const Duration(seconds: 1));
        labelVisible = find
            .text(PixelPlaceMarker.labelFor(place))
            .evaluate()
            .isNotEmpty;
        if (labelVisible) break;
      }
      expect(probe.placesSupplied, true);
      expect(
        labelVisible,
        true,
        reason: 'The full Korean name must paint on the map',
      );
      expect(find.text('2026년 11월 25일 강아지와 함께 산책한 추억'), findsOneWidget);
      await tester.tapAt(tester.getCenter(find.byIcon(Icons.park)));
      for (var i = 0; i < 10 && selected == null; i++) {
        await tester.pump(const Duration(milliseconds: 500));
      }
      expect(
        selected,
        place.id,
        reason: 'A real map tap must select the projected place',
      );
      debugPrint(
        'QA: projected Korean label visible; capturing the actual Flutter surface',
      );
      await binding.convertFlutterSurfaceToImage().timeout(
        const Duration(seconds: 10),
      );
      await tester.pump(const Duration(seconds: 1));
      var counts = <int>[0, 0];
      for (var attempt = 0; attempt < 10; attempt++) {
        final png = await binding
            .takeScreenshot('native-place-symbols-$attempt')
            .timeout(const Duration(seconds: 15));
        await File(
          '${Directory.systemTemp.path}/native-atlas.png',
        ).writeAsBytes(png);
        counts = await markerPixels(
          Uint8List.fromList(png),
          tester.getRect(find.byType(ml.MapLibreMap)),
          tester.view.physicalSize.width / tester.view.devicePixelRatio,
        );
        if (counts[0] > 20 && counts[1] > 20) break;
        await tester.pump(const Duration(seconds: 1));
      }
      debugPrint('QA: capture cache ${Directory.systemTemp.path}');
      debugPrint(
        'QA: colored icon pixels=${counts[0]}, Korean text pixels=${counts[1]}',
      );
      expect(
        counts[0],
        greaterThan(20),
        reason:
            'The projected icon must retain its colored pixels, not a white placeholder',
      );
      expect(
        counts[1],
        greaterThan(20),
        reason: 'The Korean multiline label must contain visible text pixels',
      );
    } finally {
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      ml.MapLibrePlatform.createInstance = factory;
    }
  });
}
