// Private scheduled Worker. No fetch handler, workers.dev hostname or public route.
// UPDATES is a service binding to our verified, read-only release Worker.
const repo = 'Cheemsvery/cheems-updates';
const api = 'https://gitee.com/api/v5/repos/' + repo;
const root = 'https://gitee.com/' + repo;
const origin = 'https://updates.cheems.win';
const partSize = 80 * 1024 * 1024;
const stateKey = 'sync/gitee-v1';
const headers = {'User-Agent': 'Cheems-Launcher-Release-Sync/1'};
const encoder = new TextEncoder();

class Failure extends Error {}
function check(condition, code) {
  if (!condition) throw new Failure(code);
}
async function apiJson(path, init = {}, optional = false) {
  const response = await fetch(api + path, {...init, headers: {...headers, ...init.headers}, redirect:'manual'});
  if (optional && response.status === 404) {
    await response.body?.cancel();
    return null;
  }
  if (!response.ok) {
    await response.body?.cancel();
    throw new Failure('api_' + (init.method || 'GET') + '_' + response.status);
  }
  return response.json();
}
function form(env, fields, method='POST') {
  return {method, body:new URLSearchParams({...fields, access_token:env.CHEEMS_GITEE_TOKEN})};
}
function validate(feed) {
  check(Number.isSafeInteger(feed.code) && feed.code > 0 &&
    Number.isSafeInteger(feed.size) && feed.size > 0 && feed.size <= 1024 ** 3 &&
    /^cheems\.[0-9]{1,6}(?:\.[0-9]{1,4})?$/.test(feed.version) &&
    /^[0-9a-f]{64}$/.test(feed.sha256), 'bad_manifest');
}
function matches(a, b) {
  return ['version','size','code','sha256'].every(k => a[k] === b[k]);
}

async function readPublic(path, manifest=false) {
  let url = new URL(root + path);
  for (let hop=0; hop<=3; hop++) {
    const response = await fetch(url, {headers,redirect:'manual'});
    if (response.status === 200) return response;
    await response.body?.cancel();
    check([301,302,303,307,308].includes(response.status) && response.headers.has('location'),
      'anonymous_http_' + response.status);
    url = new URL(response.headers.get('location'),url);
    check(url.protocol === 'https:' && !url.port && !url.username && !url.password && !url.hash, 'redirect');
    const p = url.pathname.toLowerCase();
    // Gitee issues an intermediate redirect to the numbered attachment in this repo.
    const attachment = p.split('/');
    const samePart = attachment.length === 7 &&
      p.startsWith('/'+repo.toLowerCase()+'/attach_files/') &&
      /^[0-9]+$/.test(attachment[4]) && attachment[5] === 'download' &&
      attachment[6] === path.split('/').at(-1).toLowerCase();
    check(manifest ? url.hostname === 'raw.giteeusercontent.com' && p === ('/'+repo+path).toLowerCase() :
      (url.hostname === 'gitee.com' && (samePart || p.startsWith('/'+repo.toLowerCase()+'/releases/'))) ||
      (url.hostname === 'foruda.gitee.com' && p.startsWith('/attach_file/')), 'redirect_host');
  }
  throw new Failure('redirect_limit');
}

async function publish(env, feed, branch, old) {
  const fields = {content:btoa(JSON.stringify(feed,null,2)+'\n'), message:'Cheems '+feed.version, branch};
  if (old) fields.sha = old.sha;
  await apiJson('/contents/android.json', form(env, fields, old ? 'PUT' : 'POST'));
}

async function upload(env, endpoint, file, name, first, last) {
  const response = await env.UPDATES.fetch(origin+'/android/Cheems-Launcher-'+file.version+'.apk',
    {headers:{Range:'bytes='+first+'-'+last}});
  check(response.status===206 && response.headers.get('content-range') ===
      'bytes '+first+'-'+last+'/'+file.size, 'invalid_source_range');
  const boundary = crypto.randomUUID();
  const pre = encoder.encode('--'+boundary+'\r\nContent-Disposition: form-data; name="access_token"\r\n\r\n'+
    env.CHEEMS_GITEE_TOKEN+'\r\n--'+boundary+'\r\nContent-Disposition: form-data; name="file"; filename="'+name+
    '"\r\nContent-Type: application/octet-stream\r\n\r\n');
  const post = encoder.encode('\r\n--'+boundary+'--\r\n');
  const pipe = new FixedLengthStream(pre.length+last-first+1+post.length);
  const stream = async () => {
    // Keep the 80 MiB file transfer in the runtime's native stream pump.
    // Only the small multipart headers and trailer cross the JS boundary.
    const write = async bytes => {
      const writer = pipe.writable.getWriter();
      try { await writer.write(bytes); }
      finally { writer.releaseLock(); }
    };
    try {
      await write(pre);
      await response.body.pipeTo(pipe.writable,{preventClose:true});
      await write(post);
      await pipe.writable.close();
    } catch (error) {
      await pipe.writable.abort().catch(()=>{});
      throw error;
    }
  };
  await Promise.all([apiJson(endpoint,{method:'POST',body:pipe.readable,
    headers:{'Content-Type':'multipart/form-data; boundary='+boundary}}),stream()]);
}

// Only the release operator can write a short-lived receipt to the private
// binding. Never accept receipts from Gitee, request parameters or a client.
function verifiedReadback(receipt, feed, release, files) {
  if (!receipt || !matches(receipt,feed) || receipt.repository !== repo ||
      !Number.isSafeInteger(release.id) || receipt.releaseId !== release.id ||
      release.tag_name !== feed.version || receipt.giteePartSize !== partSize ||
      !Array.isArray(receipt.parts) || receipt.parts.length !== Math.ceil(feed.size/partSize) ||
      files.length !== receipt.parts.length) return false;
  return receipt.parts.every((part,index)=>{
    const name = 'Cheems-Launcher-'+feed.version+'.apk.'+String(index+1).padStart(3,'0');
    const size = Math.min(partSize,feed.size-index*partSize);
    return part.name === name && part.size === size && Number.isSafeInteger(part.id) &&
      /^[a-f0-9]{64}$/.test(part.sha256) &&
      files.some(file=>file.name===name && file.id===part.id && file.size===size);
  });
}

// Clients upgrading to 1428 reject Gitee's /attach_files/ hop. Keep the
// discovery feed but request the pinned HTTPS origin in 16 MiB ranges.
// Starting with 1428 the client can follow that hop for later updates.
function directOnly(feed) {
  return feed.code===1428 && feed.version==='cheems.39.24';
}

async function run(env, feed) {
  const project = await apiJson('');
  check(project.private === false && project.full_name.toLowerCase() === repo.toLowerCase(), 'private_repo');
  const branch = project.default_branch || 'master';
  check(['main','master'].includes(branch),'unexpected_branch');
  const contents = '/contents/android.json?ref='+branch;
  let previous = project.default_branch ? await apiJson(contents,{},true) : null;
  if (!previous) {
    // No volume advertisement until all bytes have passed anonymous verification.
    await publish(env,feed,branch,null);
    previous = await apiJson(contents);
  }
  const old = JSON.parse(atob(previous.content));
  validate(old);
  check(old.code < feed.code || matches(old,feed),'stale_or_conflicting');
  if (directOnly(feed)) {
    if (!matches(old,feed) || old.giteePartSize !== undefined) {
      await publish(env,feed,branch,previous);
    }
  } else if (!matches(old,feed) || old.giteePartSize !== partSize) {
    let release = await apiJson('/releases/tags/'+feed.version,{},true);
    if (!release) {
      release = await apiJson('/releases',form(env,{tag_name:feed.version,name:'Cheems Launcher '+feed.version,
        body:'Cheems 自动更新分卷，请勿单独安装。源码 https://github.com/Cheems-gta/Cheems-Launcher/releases/tag/cheems-autonomy-'+
             feed.version.slice(7),target_commitish:branch,prerelease:'true'}));
    }
    check(Number.isSafeInteger(release.id),'invalid_release_id');
    const endpoint = '/releases/'+release.id+'/attach_files';
    const files = await apiJson(endpoint+'?per_page=100');
    const existing = new Set(files.map(item=>item.name));
    // Finish missing uploads first. A retry can resume directly from the
    // release listing without reading each earlier volume a second time.
    const parts = [];
    for (let i=0; i*partSize<feed.size; i++) {
      const start = i*partSize;
      const end = Math.min(feed.size,start+partSize)-1;
      const name = 'Cheems-Launcher-'+feed.version+'.apk.'+String(i+1).padStart(3,'0');
      parts.push({name,start,end});
      if (!existing.has(name)) await upload(env,endpoint,feed,name,start,end);
    }
    const receipt = await env.STATE.get('sync/readback/'+feed.sha256,'json');
    if (receipt) {
      check(verifiedReadback(receipt, feed, release, files),'readback_changed');
    } else {
      const hash = new crypto.DigestStream('SHA-256');
      for (const {name,start,end} of parts) {
        const volume = await readPublic('/releases/download/'+feed.version+'/'+name);
        check(Number(volume.headers.get('content-length'))===end-start+1,'volume_size');
        await volume.body.pipeTo(hash,{preventClose:true});
      }
      await hash.close();
      const digest = Array.from(new Uint8Array(await hash.digest),b=>b.toString(16).padStart(2,'0')).join('');
      check(digest===feed.sha256,'volume_digest');
    }
    await publish(env,{...feed,giteePartSize:partSize},branch,previous);
  }
  const actual = await (await readPublic('/raw/'+branch+'/android.json',true)).json();
  check(matches(actual,feed) && actual.giteePartSize===(directOnly(feed) ? undefined : partSize),'manifest_pending');
}

export default {
  async scheduled(controller, env, ctx) {
    ctx.waitUntil(sync(env));
  }
};

export async function sync(env) {
  if (!env.CHEEMS_GITEE_TOKEN) return 'waiting_for_secret';
  const response = await env.UPDATES.fetch(origin+'/android.json');
  check(response.ok,'source_unavailable');
  const {code,version,size,sha256} = await response.json();
  const feed = {code,version,size,sha256};
  validate(feed);
  if (code < 1412) return 'waiting_for_39_8';
  const old = await env.STATE.get(stateKey,'json');
  // Retry a rejected intermediate URL once after updating the redirect policy.
  const retryRedirect = old?.status === 'redirect_host' && !old.attachmentPath;
  if (old?.sha256 === sha256) {
    const verified = old.status === 'verified';
    if (verified && Boolean(old.directOnly) === directOnly(feed)) return old.status;
    if (!verified && !retryRedirect && old.next > Date.now()) return old.status;
  }
  let status;
  try {
    await run(env,feed);
    status = 'verified';
  } catch (error) {
    // Never log response bodies, request objects, credentials or exception text.
    status = error instanceof Failure ? error.message : 'transport_or_format';
  }
  const failures = status === 'verified' ? 0 : (old?.sha256===sha256 ? old.failures || 0 : 0)+1;
  const next = Date.now()+Math.min(360,5*2**Math.min(failures-1,7))*60000;
  await env.STATE.put(stateKey,JSON.stringify({sha256,version,status,failures,next,attachmentPath:true,directOnly:directOnly(feed)}));
  console.log(JSON.stringify({version,status}));
  return status;
}
