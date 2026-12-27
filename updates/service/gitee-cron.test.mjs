import test from 'node:test';
import assert from 'node:assert/strict';
import {createHash} from 'node:crypto';
import {sync} from './gitee-cron.mjs';

class FixedLengthStream extends TransformStream {
  constructor(n) {
    super({transform(chunk,ctl){ n-=chunk.length; ctl.enqueue(chunk); },
           flush(){assert.equal(n,0);}});
  }
}
class DigestStream extends WritableStream {
  constructor() {
    const hash=createHash('sha256');
    let resolve;
    const promise=new Promise(r=>{resolve=r;});
    super({write(chunk){hash.update(chunk);},close(){resolve(hash.digest());}});
    this.digest=promise;
  }
}
Object.assign(globalThis,{FixedLengthStream});
crypto.DigestStream=DigestStream;
const bytes=Buffer.from('public APK fixture');
const feed={code:1412,version:'cheems.39.8',size:bytes.length,
  sha256:createHash('sha256').update(bytes).digest('hex')};
const repo='Cheemsvery/cheems-updates';
const secret='test-only-fixture';
function fixture(fail,receipt=null,source=feed,previous=null) {
  let manifest=previous, state, count=0;
  const env={CHEEMS_GITEE_TOKEN:secret,
    STATE:{get:key=>key.startsWith('sync/readback/')?receipt:state,put:(k,v)=>{assert(!v.includes(secret));state=JSON.parse(v);}},
    UPDATES:{fetch:async (url,init)=>{
      if(url.endsWith('android.json'))return Response.json(source);
      assert.equal(init.headers.Range,'bytes=0-'+(bytes.length-1));
      return new Response(bytes,{status:206,headers:{'content-range':
        'bytes 0-'+(bytes.length-1)+'/'+bytes.length}});
    }}};
  globalThis.fetch=async (target,opts)=>{
    const url=new URL(target);
    assert(!url.href.includes(secret));
    assert.equal(opts.redirect,'manual');
    count++;
    const path=url.pathname;
    if(opts.method) {
      assert.equal(url.hostname,'gitee.com');
      assert(path.startsWith('/api/v5/repos/'+repo+'/'));
      if(path.endsWith('attach_files')) {
        assert.notEqual(fail,'resume');
        const body=await new Response(opts.body).text();
        assert(body.includes(bytes.toString()) && body.includes(secret));
        return Response.json({id:1});
      }
      assert.equal(opts.body.get('access_token'),secret);
      if(path.endsWith('android.json'))manifest=JSON.parse(atob(opts.body.get('content')));
      return Response.json({id:42});
    }
    assert(!opts.body);
    if(path.endsWith(repo))return Response.json({private:fail==='private',full_name:repo,default_branch:previous?'master':null});
    if(path.endsWith('contents/android.json'))return Response.json({content:btoa(JSON.stringify(manifest)),sha:'abc'});
    if(path.includes('/tags/') && receipt)return Response.json({id:32,tag_name:feed.version});
    if(path.includes('/tags/'))return new Response(null,{status:404});
    if(path.endsWith('attach_files') && receipt)return Response.json([{id:71,name:'Cheems-Launcher-cheems.39.8.apk.001',size:bytes.length}]);
    if(path.endsWith('attach_files'))return Response.json(fail==='resume'?[{name:'Cheems-Launcher-cheems.39.8.apk.001'}]:[]);
    if(path.endsWith('.001')){
      const name = path.split('/').at(-1);
      if(path.includes('/releases/download/') && fail!=='redirect'){
        const dir=fail==='other'?'another/repo':repo;
        const id=fail==='badId'?'oops':'4381719';
        const part=fail==='wrongPart'?name.replace('001','002'):name;
        return Response.redirect('https://gitee.com/'+dir+'/attach_files/'+id+'/download/'+part);
      }
      if(path.includes('/attach_files/')) return Response.redirect('https://foruda.gitee.com/attach_file/111/'+name.toLowerCase());
      if(fail==='redirect')return Response.redirect('https://example.org/untrusted');
      return new Response(fail==='damaged'? new Uint8Array(bytes.length):bytes,
        {headers:{'content-length':String(bytes.length)}});
    }
    if(path.endsWith('/raw/master/android.json')){
      if(url.hostname==='gitee.com')return Response.redirect('https://raw.giteeusercontent.com'+path+'?signature=fixture');
      return Response.json(manifest);
    }
    throw new Error('unexpected request');
  };
  return {env,read:()=>({manifest,state,count})};
}
test('no access without a secret',async()=>assert.equal(await sync({}),'waiting_for_secret'));
for(const [fail,expected] of [['private','private_repo'],['damaged','volume_digest'],
  ['other','redirect_host'],['badId','redirect_host'],['wrongPart','redirect_host'],
  ['redirect','redirect_host'],['ok','verified']]){
  test('empty repository - '+fail,async()=>{
    const {env,read}=fixture(fail);
    assert.equal(await sync(env),expected);
    assert.equal(read().manifest?.giteePartSize,fail==='ok'?83886080:undefined);
    const before=read().count;
    await sync(env);
    assert.equal(read().count,before);
  });
}
test('only retry the legacy redirect failure once, then respect backoff',async()=>{
  const {env,read}=fixture('wrongPart');
  await env.STATE.put('sync/gitee-v1',JSON.stringify({...feed,failures:1,status:'redirect_host',next:Date.now()+360000}));
  assert.equal(await sync(env),'redirect_host');
  assert.equal(read().state.failures,2);
  const requests=read().count;
  assert.equal(await sync(env),'redirect_host');
  assert.equal(read().count,requests);
});

test('reuse uploaded parts and still verify their public bytes',async()=>{
  const {env,read}=fixture('resume');
  assert.equal(await sync(env),'verified');
  assert.equal(read().manifest.giteePartSize,83886080);
});

test('independent readback is bound to exact manifest, repository, release and attachment',async()=>{
  const part={id:71,name:'Cheems-Launcher-cheems.39.8.apk.001',size:bytes.length,sha256:feed.sha256};
  const receipt={...feed,repository:repo,releaseId:32,parts:[part],giteePartSize:83886080};
  for (const bad of [{sha256:'0'.repeat(64)},{releaseId:33},{repository:'private/other'},
    {parts:[]},{parts:[{...part,id:72}]},{parts:[{...part,size:1}]},{parts:[{...part,name:'other'}]}]){
    const {env,read}=fixture('damaged',{...receipt,...bad});
    assert.equal(await sync(env),'readback_changed');
    assert.equal(read().manifest?.giteePartSize,undefined);
  }
  const {env,read}=fixture('ok',receipt);
  assert.equal(await sync(env),'verified');
  assert.equal(read().manifest.giteePartSize,83886080);
});

test('1428 migrates a verified Gitee feed exactly once without touching APKs',async()=>{
  const current={...feed,code:1428,version:'cheems.39.24'};
  const {env,read}=fixture('ok',null,current,{...current,giteePartSize:83886080});
  await env.STATE.put('sync/gitee-v1',JSON.stringify({...current,status:'verified',next:0}));
  assert.equal(await sync(env),'verified');
  assert.deepEqual(read().manifest,current);
  assert.equal(read().state.directOnly,true);
  const requests=read().count;
  assert.equal(requests,5); // Project, file, PUT, raw redirect, public JSON.
  await sync(env);
  assert.equal(read().count,requests);
});
test('1428 compatibility routing never overrides a conflicting or newer release',async()=>{
  const current={...feed,code:1428,version:'cheems.39.24'};
  for(const old of [{...current,size:1},{...current,code:1429}]){
    const {env,read}=fixture('ok',null,current,old);
    assert.equal(await sync(env),'stale_or_conflicting');
    assert.deepEqual(read().manifest,old);
  }
});
test('later releases still verify and advertise volumes',async()=>{
  const next={...feed,code:1429,version:'cheems.39.25'};
  const {env,read}=fixture('ok',null,next,{...feed,code:1428,version:'cheems.39.24'});
  assert.equal(await sync(env),'verified');
  assert.deepEqual(read().manifest,{...next,giteePartSize:83886080});
});
