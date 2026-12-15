// Vercel Node function. Credentials stay server-side; responses are never cached.
// Public production use also needs a distributed edge rate limit (see docs).
export function createHandler({key = process.env.KAKAO_REST_API_KEY ?? '',
  fetcher = fetch, now = Date.now, maxRequests = 30,
  allowedOrigins = (process.env.KAKAO_ALLOWED_ORIGINS ?? '').split(',').filter(Boolean)} = {}) {
  const windows = new Map();
  return async (req, res) => {
    res.setHeader('Cache-Control', 'no-store');
    res.setHeader('Content-Type', 'application/json; charset=utf-8');
    res.setHeader('X-Content-Type-Options', 'nosniff');
    const finish = (status, body) => {res.statusCode = status; res.end(JSON.stringify(body));};
    const origin = req.headers?.origin;
    const ownOrigin = req.headers?.host ? `https://${req.headers.host}` : null;
    if (origin && origin !== ownOrigin && !allowedOrigins.includes(origin)) {
      return finish(403, {error:'origin_not_allowed'});
    }
    if (origin) {
      res.setHeader('Access-Control-Allow-Origin', origin);
      res.setHeader('Vary', 'Origin');
    }
    if (req.method === 'OPTIONS') {
      res.setHeader('Access-Control-Allow-Methods', 'POST, OPTIONS');
      res.setHeader('Access-Control-Allow-Headers', 'Content-Type');
      res.statusCode = 204; return res.end();
    }
    if (req.method !== 'POST') {
      res.setHeader('Allow', 'POST, OPTIONS');
      return finish(405, {error:'method_not_allowed'});
    }
    if (!key.trim()) return finish(503, {error:'search_not_configured'});
    let body = req.body;
    if (typeof body === 'string') {
      if (body.length > 2048) return finish(400, {error:'invalid_request'});
      try {body = JSON.parse(body);} catch {return finish(400, {error:'invalid_request'});}
    }
    if (!body || typeof body !== 'object' || Array.isArray(body) ||
        Object.keys(body).some(k => !['query','latitude','longitude'].includes(k)) ||
        typeof body.query !== 'string' || !body.query.trim() || body.query.trim().length > 100) {
      return finish(400, {error:'invalid_request'});
    }
    const lat = body.latitude, lon = body.longitude;
    const centered = lat !== undefined || lon !== undefined;
    if (centered && !(Number.isFinite(lat) && Number.isFinite(lon) &&
        lat >= 32.5 && lat <= 38.7 && lon >= 124 && lon <= 132)) {
      return finish(400, {error:'invalid_location'});
    }
    const at = now();
    for (const [ip, entry] of windows) if (at - entry.at >= 60000) windows.delete(ip);
    const identity = String(req.headers?.['x-forwarded-for'] ?? req.socket?.remoteAddress ?? 'local').split(',')[0].trim();
    const window = windows.get(identity) ?? {at, count:0};
    if (windows.size >= 256 && !windows.has(identity) || window.count >= maxRequests) {
      res.setHeader('Retry-After','60');
      return finish(429, {error:'rate_limited'});
    }
    window.count++; windows.set(identity, window);
    const url = new URL('https://dapi.kakao.com/v2/local/search/keyword.json');
    url.searchParams.set('query',body.query.trim());
    url.searchParams.set('size','15');
    url.searchParams.set('page','1');
    if (centered) {
      url.searchParams.set('x',String(lon)); url.searchParams.set('y',String(lat));
      // Location bias also permits a distant region explicitly typed by users.
      url.searchParams.set('sort','distance');
    }
    try {
      const upstream = await fetcher(url, {headers:{Authorization:`KakaoAK ${key}`},
        redirect:'error', signal:AbortSignal.timeout(8000), cache:'no-store'});
      if (upstream.status === 429) return finish(429,{error:'provider_rate_limited'});
      if (!upstream.ok) return finish(502,{error:'search_unavailable'});
      const reader = upstream.body?.getReader();
      if (!reader) throw Error('empty');
      const chunks = []; let length = 0;
      try {
        while (true) {
          const {done,value} = await reader.read(); if (done) break;
          length += value.byteLength;
          if (length > 256 * 1024) {await reader.cancel(); throw Error('oversized');}
          chunks.push(value);
        }
      } finally {reader.releaseLock();}
      const raw = JSON.parse(Buffer.concat(chunks).toString('utf8'));
      if (!Array.isArray(raw.documents) || raw.documents.length > 15) throw Error('invalid');
      const fields = ['id','place_name','address_name','road_address_name',
        'category_group_code','category_name','x','y','phone'];
      const documents = raw.documents.filter(row => row && typeof row === 'object').map(row =>
        Object.fromEntries(fields.filter(k => typeof row[k] === 'string' && row[k].length <= 1000)
          .map(k => [k,row[k]])));
      return finish(200,{documents});
    } catch {
      // Never echo provider bodies, request coordinates, keys or stack traces.
      return finish(502,{error:'search_unavailable'});
    }
  };
}

export default createHandler();
