import test from 'node:test';
import assert from 'node:assert/strict';
import { createRequire } from 'node:module';
const require = createRequire(import.meta.url);
const { createScene } = require('../assets/map/vworld_scene.js');

function harness() {
  const flights=[], messages=[], entities=new Map();
  let shown=0;
  const C={
    Math:{toRadians:n=>n*Math.PI/180},
    Cartesian3:{fromDegrees:(lon,lat,h)=>({lon,lat,h})},
    Cartographic:{fromDegrees:(lon,lat)=>({lon,lat})},
    BoundingSphere:class {constructor(center,radius){Object.assign(this,{center,radius});} static fromPoints(points){return {center:points[0],radius:60};}},
    HeadingPitchRange:class {constructor(heading,pitch,range){Object.assign(this,{heading,pitch,range});}},
    Matrix4:{IDENTITY:{}},Color:{fromCssColorString:s=>s},
    SceneTransforms:{worldToWindowCoordinates:()=>({x:100,y:150})},
  };
  const viewer={
    camera:{flyToBoundingSphere:(sphere,options)=>flights.push({sphere,...options}),
      lookAt:()=>{},lookAtTransform:()=>{},cancelFlight:()=>{}},
    scene:{globe:{getHeight:()=>100},requestRender:()=>{},postRender:{addEventListener:()=>()=>{}}},
    entities:{add:e=>{entities.set(e.id,e);return e;},removeById:id=>entities.delete(id)},
  };
  const scene=createScene({Cesium:C,viewer,building:{show:()=>shown++},post:m=>messages.push(m)});
  return {scene,C,flights,messages,entities,get shown(){return shown;}};
}
const fix={lat:37.44,lon:129.16};
const browse={current:fix,route:[],track:[],places:[],navigation:false,heading:0,centerRequest:0,focusRequest:0,reduceMotion:false};

test('actual VWorld building layer remains enabled during two-stage dog camera flight',()=>{
  const h=harness();h.scene.update(browse);h.flights.length=0;
  h.scene.update({...browse,navigation:true});
  assert.equal(h.flights.length,1);
  assert.equal(h.flights[0].offset.pitch,-Math.PI/2);
  assert.ok(h.flights[0].duration>0);
  h.flights[0].complete();
  assert.equal(h.flights.length,2);
  assert.ok(h.flights[1].offset.pitch>-Math.PI/2);
  assert.ok(h.flights[1].duration>0);
  h.flights[1].complete();
  assert.ok(h.shown>=1);
  assert.ok(h.messages.some(m=>m.type==='camera'&&m.mode==='dog'));
});
test('clock-only changes do not restart flight; real fixes and explicit center do',()=>{
  const h=harness();h.scene.update(browse);const count=h.flights.length;
  for(let i=0;i<5;i++)h.scene.update({...browse});
  assert.equal(h.flights.length,count);
  h.scene.update({...browse,current:{lat:37.4401,lon:129.16}});
  assert.equal(h.flights.length,count+1);
  h.scene.update({...browse,centerRequest:1});
  assert.equal(h.flights.length,count+2);
});
test('reduced motion skips animated travel; interrupted transition cannot resume',()=>{
  const h=harness();h.scene.update({...browse,navigation:true,reduceMotion:true});
  assert.ok(h.flights.every(f=>f.duration===0));
  const other=harness();other.scene.update({...browse,navigation:true});
  const complete=other.flights[0].complete;other.scene.stopFollowing();complete();
  assert.equal(other.flights.length,1);
});
test('path breaks survive and external messages contain no private text or credentials',()=>{
  const h=harness();h.scene.update({...browse,route:[[[129.16,37.44],[129.161,37.44]],[[129.162,37.44],[129.163,37.44]]]});
  assert.equal([...h.entities.keys()].filter(k=>k.startsWith('route:')).length,2);
  h.scene.project();
  assert.ok(h.messages.every(m=>!JSON.stringify(m).includes('apiKey')));
  h.scene.update(browse);
  assert.equal([...h.entities.keys()].filter(k=>k.startsWith('route:')).length,0);
});
test('route overview frames the entire real route; explicit search focuses its place',()=>{
  const h=harness();h.scene.update({...browse,overview:true,route:[[[129.16,37.44],[129.17,37.45]]]});
  assert.ok(h.flights[0].sphere.radius>1);
  h.scene.update({...browse,focusRequest:1,focus:{lat:37.5,lon:127.1}});
  assert.equal(h.flights.at(-1).sphere.center.lon,127.1);
});
test('starting guidance after manually browsing always resumes the dog camera',()=>{
  const h=harness();h.scene.update(browse);h.scene.stopFollowing();h.flights.length=0;
  h.scene.update({...browse,navigation:true});h.flights[0].complete();
  assert.equal(h.flights.length,2);
});
test('VWorld bundled Cesium projection API is supported without stopping its render loop',()=>{
  const h=harness();
  h.C.SceneTransforms.wgs84ToWindowCoordinates=h.C.SceneTransforms.worldToWindowCoordinates;
  delete h.C.SceneTransforms.worldToWindowCoordinates;
  h.scene.update(browse);
  assert.doesNotThrow(()=>h.scene.project());
  assert.deepEqual(h.messages.at(-1).dog,[100,150]);
});
