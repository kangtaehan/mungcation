import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../core/korea.dart';
import '../models/walk_data.dart';
import '../widgets/map_path_data.dart';
import 'android_map_configuration.dart';

String? vworldSceneKey(AndroidMapEndpoints endpoints) {
  if (!endpoints.isVWorld || endpoints.usesVWorldProxy) return null;
  final match = RegExp(
    r'/req/wmts/1\.0\.0/([A-Za-z0-9-]{10,128})/',
  ).firstMatch(endpoints.tiles);
  return match?.group(1);
}

Map<String, dynamic> vworldSceneUpdate({
  required GeoSample? current,
  required List<GeoSample> samples,
  required List<GeoSample> route,
  required List<PlaceInfo> places,
  required bool navigation,
  required int sequence,
  double? heading,
  int centerRequest = 0,
  int focusRequest = 0,
  bool focusPlaces = false,
  bool overview = false,
  bool reduceMotion = false,
  String routeColor = '#205D47',
}) {
  Map<String, double>? point(GeoSample? p) =>
      p != null && p.valid && isInKorea(p.latitude, p.longitude)
      ? {'lat': p.latitude, 'lon': p.longitude}
      : null;
  List<dynamic> segments(List<GeoSample> path) =>
      (mapPathData(path)['features'] as List)
          .map((f) => f['geometry']['coordinates'])
          .toList();
  final fix = point(current);
  return {
    'sequence': sequence,
    'current': fix,
    'route': segments(route),
    'track': segments(samples),
    'places': places.map((p) => point(p.location)).toList(),
    'navigation':
        navigation && fix != null && !current!.mocked && current.accuracy <= 25,
    'heading': heading,
    'centerRequest': centerRequest,
    'focusRequest': focusRequest,
    'focus': focusPlaces && places.isNotEmpty
        ? point(places.first.location)
        : null,
    'overview': overview,
    'reduceMotion': reduceMotion,
    'routeColor': routeColor,
  };
}

class SceneProjection {
  final int sequence;
  final Offset? dog;
  final List<Offset?> places;
  const SceneProjection(this.sequence, this.dog, this.places);
  static SceneProjection? parse(String raw, int maxPlaces) {
    if (raw.length > 100000) return null;
    try {
      final data = jsonDecode(raw);
      if (data is! Map ||
          data['type'] != 'projection' ||
          data['sequence'] is! int ||
          data['sequence'] < 0 ||
          data['places'] is! List ||
          (data['places'] as List).length > maxPlaces)
        return null;
      Offset? point(dynamic p) {
        if (p == null) return null;
        if (p is! List ||
            p.length != 2 ||
            p.any((v) => v is! num || !v.isFinite || v.abs() > 1000000))
          throw const FormatException();
        return Offset((p[0] as num).toDouble(), (p[1] as num).toDouble());
      }

      return SceneProjection(data['sequence'], point(data['dog']), [
        for (final p in data['places']) point(p),
      ]);
    } catch (_) {
      return null;
    }
  }

  @override
  bool operator ==(Object other) =>
      other is SceneProjection &&
      sequence == other.sequence &&
      dog == other.dog &&
      listEquals(places, other.places);
  @override
  int get hashCode => Object.hash(sequence, dog, Object.hashAll(places));
}

Future<String> vworldSceneDocument(AndroidMapEndpoints endpoints) async {
  final key = vworldSceneKey(endpoints);
  if (key == null) throw const FormatException('브이월드 3D 앱 연결 설정이 필요해요.');
  final runtime = await rootBundle.loadString('assets/map/vworld_scene.js');
  final sdk = Uri.https('map.vworld.kr', '/js/webglMapInit.js.do', {
    'version': '3.0',
    'apiKey': key,
  }).toString().replaceAll('&', '&amp;');
  return '''<!DOCTYPE html><html><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1,maximum-scale=1,user-scalable=no">
<meta http-equiv="Content-Security-Policy" content="default-src 'none'; base-uri https://map.vworld.kr; script-src https://*.vworld.kr 'unsafe-inline' 'unsafe-eval' blob:; style-src https://*.vworld.kr 'unsafe-inline'; img-src https://*.vworld.kr data: blob:; connect-src https://*.vworld.kr; worker-src blob: https://*.vworld.kr; font-src https://*.vworld.kr data:;">
<base href="https://map.vworld.kr/">
<style>html,body,#vmap{margin:0;width:100%;height:100%;overflow:hidden;background:#FFFEFB} .cesium-viewer-bottom{display:block}</style>
<script src="$sdk"></script></head><body><div id="vmap"></div>
<script>$runtime</script><script>
(function(){
  let engine=null,viewer=null,pending=null,lastProjection='',lastTime=0;
  const post=m=>MungcationSceneBridge.postMessage(JSON.stringify(m));
  const failure=code=>post({type:'error',code:typeof code==='string'?code:'engine'});
  window.addEventListener('error',()=>failure('script'));
  window.addEventListener('unhandledrejection',()=>failure('engine'));
  window.mungcationUpdate=function(state){pending=state;if(engine)engine.update(state);};
  window.mungcationStopFollowing=function(){if(engine)engine.stopFollowing();};
  window.mungcationZoom=function(direction){if(!viewer)return;if(engine)engine.stopFollowing();const distance=Math.max(20,viewer.camera.positionCartographic.height*.3);if(direction>0)viewer.camera.zoomIn(distance);else viewer.camera.zoomOut(distance);};
  window.mungcationDispose=function(){if(engine)engine.dispose();if(viewer&&!viewer.isDestroyed())viewer.destroy();engine=null;viewer=null;pending=null;};
  try {
    vw.ws3dInitCallBack=function(){
      try {
        viewer=ws3d.viewer;
        viewer.targetFrameRate=30;
        // VWorld's custom building primitives need its continuous render loop.
        viewer.scene.requestRenderMode=false;
        const building=map.getLayerElement('facility_build');
        if(!building){failure('buildings');return;}
        engine=MungcationScene.createScene({Cesium:Cesium,viewer:viewer,building:building,post:function(m){
          if(m.type==='projection') {
            m.sequence=pending?pending.sequence:0;
            const encoded=JSON.stringify(m);if(encoded===lastProjection)return;lastProjection=encoded;
          } post(m);
        }});
        if(viewer.scene.renderError)viewer.scene.renderError.addEventListener(()=>failure('render'));
        viewer.scene.postRender.addEventListener(function(){const now=performance.now();if(now-lastTime<40)return;lastTime=now;try{engine.project();}catch(_){failure('projection');}});
        const resize=function(){viewer.resize();viewer.scene.requestRender();};
        if(typeof ResizeObserver!=='undefined')new ResizeObserver(resize).observe(document.getElementById('vmap'));
        else window.addEventListener('resize',resize);
        post({type:'ready'});if(pending)engine.update(pending);
      }catch(_){failure('initialize');}
    };
    const map=new vw.Map();
    map.setOption({mapId:'vmap',logo:true,navigation:false,initPosition:new vw.CameraPosition(new vw.CoordZ(129.16,37.44,700),new vw.Direction(0,-55,0))});
    map.setMapId('vmap');
    map.setInitPosition(new vw.CameraPosition(new vw.CoordZ(129.16,37.44,700),new vw.Direction(0,-55,0)));
    map.setLogoVisible(true);
    map.setNavigationZoomVisible(false);
    map.start();
  }catch(_){failure('sdk');}
})();</script></body></html>''';
}
