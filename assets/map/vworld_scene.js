/* VWorld owns the terrain/building data. This bridge never invents geometry. */
(function (root) {
  'use strict';
  function createScene({Cesium:C,viewer,building,post}) {
    let last=null, following=true, flight=0, flying=false, entityIds=[];
    const radians=C.Math.toRadians;
    building.show();
    function ground(p) {
      const h=viewer.scene.globe.getHeight(C.Cartographic.fromDegrees(p.lon,p.lat));
      return C.Cartesian3.fromDegrees(p.lon,p.lat,Number.isFinite(h)?h+1:1);
    }
    function emit(mode) {post({type:'camera',mode});}
    function fly(p,pitch,range,duration,complete) {
      viewer.camera.flyToBoundingSphere(new C.BoundingSphere(ground(p),1),{
        offset:new C.HeadingPitchRange(radians(last.heading||0),radians(pitch),range),
        duration,complete,
      });
    }
    function enterDog(p,reduce) {
      const token=++flight;following=true;flying=true;emit('centering');
      fly(p,-90,150,reduce?0:.65,()=>{
        if(token!==flight||!following)return;
        emit('tilting');
        fly(last.current||p,-35,90,reduce?0:.85,()=>{
          if(token!==flight||!following)return;
          flying=false;emit('dog');viewer.scene.requestRender();
        });
      });
    }
    function drawPaths(state) {
      for(const id of entityIds)viewer.entities.removeById(id);
      entityIds=[];
      for(const kind of ['route','track']) {
        (state[kind]||[]).forEach((segment,index)=>{
          if(segment.length<2)return;
          const id=kind+':'+index;entityIds.push(id);
          viewer.entities.add({id,polyline:{
            positions:segment.map(p=>C.Cartesian3.fromDegrees(p[0],p[1])),
            width:kind==='route'?6:4,clampToGround:true,
            material:C.Color.fromCssColorString(kind==='route'?(state.routeColor||'#205D47'):'#B8794E'),
          }});
        });
      }
    }
    function update(state) {
      const previous=last;last=state;
      const pathChanged=!previous||JSON.stringify([previous.route,previous.track,previous.routeColor])!==JSON.stringify([state.route,state.track,state.routeColor]);
      if(pathChanged)drawPaths(state);
      const p=state.current;
      const changed=!previous||JSON.stringify(previous.current)!==JSON.stringify(p);
      const center=!previous||previous.centerRequest!==state.centerRequest;
      const focus=!previous||previous.focusRequest!==state.focusRequest;
      if(center)following=true;
      if(!state.navigation&&previous?.navigation){flight++;flying=false;viewer.camera.cancelFlight();}
      if(p&&state.navigation&&(!previous?.navigation||center))enterDog(p,state.reduceMotion);
      else if(state.navigation&&p&&following&&changed&&!flying) {
        fly(p,-35,90,state.reduceMotion?0:.4,()=>emit('dog'));
      } else if(!state.navigation&&((following&&changed)||center||focus||(pathChanged&&state.overview))) {
        const target=focus&&state.focus?state.focus:p;
        const overview=state.route?.length?state.route:state.track;
        if(state.overview&&pathChanged&&overview?.length&&!(focus&&state.focus)&&!(previous&&center)) {
          const points=overview.flat().map(p=>C.Cartesian3.fromDegrees(p[0],p[1]));
          const sphere=C.BoundingSphere.fromPoints(points);
          viewer.camera.flyToBoundingSphere(sphere,{
            offset:new C.HeadingPitchRange(0,radians(-55),Math.max(400,sphere.radius*2.8)),
            duration:state.reduceMotion?0:.6,complete:()=>emit('browse'),
          });
        }else if(target)fly(target,-55,400,state.reduceMotion?0:.6,()=>emit('browse'));
      }
      viewer.scene.requestRender();
    }
    function project() {
      if(!last)return;
      function screen(p) {
        if(!p)return null;
        const transform=C.SceneTransforms.worldToWindowCoordinates||C.SceneTransforms.wgs84ToWindowCoordinates;
        if(typeof transform!=='function')throw new Error('unsupportedProjection');
        const value=transform.call(C.SceneTransforms,viewer.scene,ground(p));
        return value&&Number.isFinite(value.x)&&Number.isFinite(value.y)?[Math.round(value.x),Math.round(value.y)]:null;
      }
      post({type:'projection',dog:screen(last.current),places:(last.places||[]).map(screen)});
    }
    function stopFollowing(){following=false;flight++;flying=false;viewer.camera.cancelFlight();emit('browse');}
    function dispose(){flight++;viewer.camera.cancelFlight();for(const id of entityIds)viewer.entities.removeById(id);last=null;}
    return {update,project,stopFollowing,dispose};
  }
  if(typeof module!=='undefined'&&module.exports)module.exports={createScene};
  else root.MungcationScene={createScene};
})(typeof window!=='undefined'?window:globalThis);
