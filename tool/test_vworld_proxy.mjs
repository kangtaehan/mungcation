import {test} from 'node:test';
import assert from 'node:assert/strict';
import {createTileHandler} from '../api/vworld-tiles.mjs';
const png=Buffer.from([137,80,78,71,13,10,26,10,0,1,2]);
const invoke=async(handler,url='/api/vworld-tiles?z=7&x=110&y=50',method='GET')=>{
  const req={url,method,headers:{}};
  const res={statusCode:200,headers:{},setHeader(k,v){this.headers[k]=v;},end(body=''){this.body=body;}};
  await handler(req,res);return res;
};
test('server key and upstream WMTS row/column never reach the client URL or error body',async()=>{
  let calls=0;
  const handler=createTileHandler({key:'test-key-only-12345',fetcher:async(url,options)=>{
    calls++;assert.equal(url.origin,'https://api.vworld.kr');
    assert.equal(url.pathname,'/req/wmts/1.0.0/test-key-only-12345/Base/7/50/110.png');
    assert.equal(options.redirect,'error');
    return new Response(png,{headers:{'Content-Type':'image/png'}});
  }});
  const res=await invoke(handler);
  assert.equal(res.statusCode,200);assert.deepEqual(res.body,png);
  assert.equal(res.headers['Cache-Control'],'no-store');
  assert.equal(res.headers['Vercel-CDN-Cache-Control'],'no-store');
  await invoke(handler);assert.equal(calls,2);
});
test('missing key and invalid coordinates never call upstream',async()=>{
  const missing=createTileHandler({key:'',fetcher:()=>assert.fail('network')});
  assert.equal((await invoke(missing)).statusCode,503);
  const handler=createTileHandler({key:'test-key-only-12345',fetcher:()=>assert.fail('network')});
  for(const url of ['/api/vworld-tiles?z=20&x=1&y=1','/api/vworld-tiles?z=7&x=-1&y=1',
    '/api/vworld-tiles?z=7&x=128&y=1','/api/vworld-tiles?z=7&x=1&y=1&url=https://evil.example',
    '/api/vworld-tiles?z=7&z=8&x=1&y=1']) assert.equal((await invoke(handler,url)).statusCode,400);
  assert.equal((await invoke(handler,undefined,'POST')).statusCode,405);
});
test('provider errors and non-image responses never expose key or upstream errors',async()=>{
  for(const fetcher of [async()=>new Response('private',{status:403}),
    async()=>new Response('private',{headers:{'Content-Type':'image/png'}}),
    async()=>{throw Error('test-key-only-12345');},
    async()=>new Response(Buffer.alloc(3*1024*1024),{headers:{'Content-Type':'image/png'}})]) {
    const res=await invoke(createTileHandler({key:'test-key-only-12345',fetcher}));
    assert.equal(res.statusCode,502);assert.ok(!String(res.body).includes('test-key-only-12345'));
  }
});
test('rate limits repeated tile requests without retaining response data',async()=>{
  const handler=createTileHandler({key:'test-key-only-12345',maxRequests:1,
    fetcher:async()=>new Response(png,{headers:{'Content-Type':'image/png'}})});
  assert.equal((await invoke(handler)).statusCode,200);
  assert.equal((await invoke(handler)).statusCode,429);
});
