import { test } from 'node:test';
import assert from 'node:assert/strict';
import { createHandler } from '../api/places.mjs';

const invoke = async (handler, body, method = 'POST', origin) => {
  const req = {method, body, headers: { ...(origin ? {origin} : {}) }};
  const response = {statusCode: 200, headers: {}, setHeader(k,v) {this.headers[k] = v;},
    end(value = '') {this.value = value;}};
  await handler(req, response);
  return response;
};
test('missing key fails closed without a provider request or leaked configuration', async () => {
  const handler = createHandler({key: '', fetcher: () => assert.fail('network')});
  const r = await invoke(handler, {query: '카페'});
  assert.equal(r.statusCode, 503);
  assert.equal(r.headers['Cache-Control'], 'no-store');
});
test('validation rejects unbounded input, arbitrary upstream and invalid coordinates', async () => {
  const handler = createHandler({key: 'test-only', fetcher: () => assert.fail('network')});
  for (const body of [{query: ''}, {query: 'a'.repeat(101)}, {query:'카페', latitude: 0, longitude: 127},
    {query:'카페', latitude: 37.5}, {query:'카페', endpoint:'https://attacker.example'}, 'invalid']) {
    assert.equal((await invoke(handler, body)).statusCode, 400);
  }
  assert.equal((await invoke(handler, {query:'카페'}, 'GET')).statusCode, 405);
});
test('upstream is fixed and only the server carries the key; no cache or CORS wildcard', async () => {
  let calls = 0;
  const handler = createHandler({key: 'test-only', fetcher: async (url, options) => {
    calls++;
    assert.equal(url.origin, 'https://dapi.kakao.com');
    assert.equal(url.pathname, '/v2/local/search/keyword.json');
    assert.equal(url.searchParams.get('query'), '카페');
    assert.equal(url.searchParams.get('size'), '15');
    assert.equal(url.searchParams.get('radius'), null);
    assert.equal(options.headers.Authorization, 'KakaoAK test-only');
    assert.equal(options.redirect, 'error');
    return new Response(JSON.stringify({documents:[{id:'1',place_name:'카페',x:'127',y:'37.5',
      private_extra:'never forward'}],meta:{}}));
  }});
  for (let i=0;i<2;i++) {
    const r = await invoke(handler, {query:'카페',latitude:37.5,longitude:127});
    assert.equal(r.statusCode,200);
    assert.equal(r.headers['Cache-Control'],'no-store');
    assert.equal(r.headers['Access-Control-Allow-Origin'],undefined);
    assert.ok(!r.value.includes('test-only'));
    assert.ok(!r.value.includes('private_extra'));
  }
  assert.equal(calls,2);
});
test('upstream status, exceptions and oversized responses reveal no secrets', async () => {
  for (const fetcher of [async()=>new Response('test-only',{status:401}),
    async()=>{throw Error('test-only');},
    async()=>new Response('x'.repeat(300000)),
    async()=>new Response(JSON.stringify({documents:{}})),
    async()=>new Response('quota',{status:429})]) {
    const r=await invoke(createHandler({key:'test-only',fetcher}),{query:'카페'});
    assert.ok([429,502].includes(r.statusCode));
    assert.ok(!r.value.includes('test-only'));
  }
});
test('per-instance request limit expires and CORS only permits configured origins', async () => {
  let time = 0, calls = 0;
  const handler = createHandler({key:'test-only', now:()=>time, maxRequests:2,
    allowedOrigins:['https://preview.example'], fetcher: async()=>{
      calls++; return new Response(JSON.stringify({documents:[]}));
    }});
  assert.equal((await invoke(handler,{query:'카페'},'POST','https://attacker.example')).statusCode,403);
  const r = await invoke(handler,{query:'카페'},'POST','https://preview.example');
  assert.equal(r.headers['Access-Control-Allow-Origin'],'https://preview.example');
  await invoke(handler,{query:'카페'});
  assert.equal((await invoke(handler,{query:'카페'})).statusCode,429);
  assert.equal(calls,2);
  time = 60000;
  assert.equal((await invoke(handler,{query:'카페'})).statusCode,200);
});
