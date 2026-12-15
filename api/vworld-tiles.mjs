// First-party live display only: no tile archive, response cache or key in URLs
// sent to the client. Domain/service registration remains the owner's setting.
export function createTileHandler({key=process.env.VWORLD_API_KEY ?? '',fetcher=fetch,
  now=Date.now,maxRequests=600}={}) {
  const windows=new Map();
  return async(req,res)=>{
    for(const name of ['Cache-Control','CDN-Cache-Control','Vercel-CDN-Cache-Control']) res.setHeader(name,'no-store');
    res.setHeader('X-Content-Type-Options','nosniff');
    const fail=(status,error)=>{res.statusCode=status;res.setHeader('Content-Type','application/json');res.end(JSON.stringify({error}));};
    if(req.method!=='GET') {res.setHeader('Allow','GET');return fail(405,'method_not_allowed');}
    const params=new URL(req.url,'https://app.invalid').searchParams;
    const fields=['z','x','y'];
    if([...params.keys()].some(k=>!fields.includes(k)) ||
      fields.some(k=>params.getAll(k).length!==1 || !/^\d{1,6}$/.test(params.get(k)))) return fail(400,'invalid_tile');
    const [z,x,y]=fields.map(k=>Number(params.get(k)));
    if(z>19 || x>=2**z || y>=2**z) return fail(400,'invalid_tile');
    const secret=key.trim();
    if(!/^[A-Za-z0-9-]{10,128}$/.test(secret)) return fail(503,'map_not_configured');
    const at=now();
    for(const [id,value] of windows) if(at-value.at>=60000) windows.delete(id);
    const identity=String(req.headers?.['x-forwarded-for'] ?? req.socket?.remoteAddress ?? 'local').split(',')[0].trim();
    const window=windows.get(identity) ?? {at,count:0};
    if((windows.size>=256 && !windows.has(identity)) || window.count>=maxRequests) {
      res.setHeader('Retry-After','60');return fail(429,'rate_limited');
    }
    window.count++;windows.set(identity,window);
    try {
      const url=new URL(`https://api.vworld.kr/req/wmts/1.0.0/${encodeURIComponent(secret)}/Base/${z}/${y}/${x}.png`);
      const upstream=await fetcher(url,{redirect:'error',cache:'no-store',signal:AbortSignal.timeout(10000)});
      if(!upstream.ok || !upstream.headers.get('content-type')?.toLowerCase().startsWith('image/png')) return fail(502,'map_unavailable');
      const reader=upstream.body?.getReader();if(!reader) throw Error('empty');
      let length=0;const chunks=[];
      try {
        while(true) {
          const {done,value}=await reader.read();if(done) break;
          length+=value.byteLength;
          if(length>2*1024*1024) {await reader.cancel();throw Error('oversized');}
          chunks.push(value);
        }
      } finally {reader.releaseLock();}
      const body=Buffer.concat(chunks);
      if(!body.subarray(0,8).equals(Buffer.from([137,80,78,71,13,10,26,10]))) return fail(502,'map_unavailable');
      res.statusCode=200;res.setHeader('Content-Type','image/png');res.end(body);
    } catch {return fail(502,'map_unavailable');}
  };
}
export default createTileHandler();
