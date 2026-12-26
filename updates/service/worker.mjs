// Embedded only at deployment, after verifying the release and signature.
// KV keys are immutable for a given APK digest. No browser redirects.
const releases = __RELEASES__;
const current = __CURRENT__;
const block = 16 * 1024 * 1024;

function range(value, size) {
  if (!value) return [0, size - 1];
  const match = /^bytes=(\d+)-(\d*)$/.exec(value);
  if (!match) return null;
  const first = Number(match[1]);
  const last = match[2] ? Math.min(Number(match[2]), size - 1) : size - 1;
  return first <= last ? [first, last] : null;
}

async function load(env, file, index, type) {
  const key = file.sha256 + '/' + index;
  if (file.assets) {
    // Private static binding, no client redirect and no origin fetch.
    const url = 'https://updates.cheems.win/signed/' + key + '.bin';
    const response = await env.BIN.fetch(new Request(url, {redirect:'manual'}));
    const length = response.headers.get('Content-Length');
    if (response.status !== 200 || !response.body ||
        (length !== null && Number(length) !== Math.min(block, file.size - index * block))) {
      await response.body?.cancel();
      throw new Error('Unavailable asset block ' + index);
    }
    return type === 'stream' ? response.body : response.arrayBuffer();
  }
  const existing = await env.APK.get(key, {type, cacheTtl:86400});
  if (existing) return existing;
  // STAGING_ONLY
  throw new Error('Missing release block ' + index);
}

// Clients ask for one block at a time. Forward complete blocks immediately, including
// the shorter last block. FixedLengthStream still enforces the advertised length.
async function stream(env, file, start, end, writable) {
  try {
    const last = Math.floor(end / block);
    for (let index = Math.floor(start / block); index <= last; index++) {
      const base = index * block;
      const size = Math.min(block, file.size - base);
      const offset = Math.max(0, start - base);
      const limit = Math.min(size, end + 1 - base);
      const complete = !offset && limit === size;
      const data = await load(env, file, index, complete ? 'stream' : 'arrayBuffer');
      if (complete && typeof data.pipeTo === 'function') {
        await data.pipeTo(writable, {preventClose:index !== last});
        if (index === last) return;
      } else {
        // Non-aligned resumes and first reads during a verified staged import.
        if (data.byteLength !== size) throw new Error('Incomplete release block');
        const writer = writable.getWriter();
        try { await writer.write(new Uint8Array(data, offset, limit - offset)); }
        finally { writer.releaseLock(); }
      }
    }
    await writable.close();
  } catch (error) {
    console.error(JSON.stringify({event:'stream_failed', version:file.version, start, message:error.message}));
    await writable.abort(error).catch(()=>{});
  }
}

export default {
  async fetch(request, env, ctx) {
    const url = new URL(request.url);
    if (url.host !== 'updates.cheems.win' || url.protocol !== 'https:') return new Response(null,{status:404});
    if (request.method !== 'GET' && request.method !== 'HEAD') return new Response(null,{status:405});
    const head = request.method === 'HEAD';
    if (url.pathname === '/android.json' && current) {
      const {version, code, size, sha256} = releases.find(file=>file.version===current);
      return new Response(head ? null : JSON.stringify({version,code,size,sha256}),
        {headers:{'Content-Type':'application/json','Cache-Control':'no-store'}});
    }
    const file = releases.find(file=>url.pathname==='/android/Cheems-Launcher-'+file.version+'.apk');
    if (!file) return new Response(null,{status:404});
    const etag = '"'+file.sha256+'"';
    const condition=request.headers.get('If-Range');
    const header=!condition || condition===etag ? request.headers.get('Range') : null;
    const bounds=range(header, file.size);
    if (!bounds) return new Response(null,{status:416,headers:{'Content-Range':'bytes */'+file.size}});
    const [start, end]=bounds;
    const headers={
      'Content-Type':'application/vnd.android.package-archive',
      'Content-Disposition':'attachment; filename="Cheems-Launcher-'+file.version+'.apk"',
      'X-Content-Type-Options':'nosniff',
      'Accept-Ranges':'bytes','ETag':etag,'Cache-Control':'public, max-age=86400, immutable, no-transform',
      'Content-Length':String(end-start+1),
    };
    if (header) headers['Content-Range']='bytes '+start+'-'+end+'/'+file.size;
    const init={status:header ? 206 : 200,headers};
    if (head) return new Response(null,init);
    const {readable,writable}=new FixedLengthStream(end-start+1);
    ctx.waitUntil(stream(env,file,start,end,writable));
    return new Response(readable,init);
  }
};
