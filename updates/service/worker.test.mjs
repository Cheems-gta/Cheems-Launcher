import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import test from 'node:test';

const block = 16 * 1024 * 1024;
const version = 'cheems.39.14', size = block * 2 + 23, sha256 = 'a'.repeat(64);
const source = (await readFile(new URL('worker.mjs', import.meta.url), 'utf8'))
  .replace('__RELEASES__', JSON.stringify([{version, size, sha256, code:1418}]))
  .replace('__CURRENT__', JSON.stringify(version));
const {default:worker} = await import('data:text/javascript;base64,' + Buffer.from(source).toString('base64'));
globalThis.FixedLengthStream = class extends TransformStream {
  constructor(expected) {
    super({
      transform(chunk,c) {
        expected -= chunk.byteLength;
        assert.ok(expected >= 0);
        c.enqueue(chunk);
      },
      flush() { assert.equal(expected,0); }
    });
  }
};

const url = 'https://updates.cheems.win/android/Cheems-Launcher-' + version + '.apk';
async function check(range, start, end, types, headers={}, method='GET', staged=false) {
  const calls=[], waits=[];
  const env={APK:{get:async(key,{type})=>{
    const i=Number(key.split('/')[1]);
    assert.equal(key,sha256+'/'+i);
    calls.push(type);
    const bytes = new Uint8Array(Math.min(block,size-block*i)).fill(i+1);
    if (type==='arrayBuffer'||staged) return bytes.buffer;
    return new ReadableStream({start(c){
      c.enqueue(bytes.subarray(0,7));
      c.enqueue(bytes.subarray(7));
      c.close();
    }});
  }}};
  const res=await worker.fetch(new Request(url,{headers:{...(range?{Range:range}:{}),...headers},method}),
    env,{waitUntil(p){waits.push(p);}});
  const code=start<0?416:end-start+1===size?200:206;
  assert.equal(res.status,code);
  if(code===206) assert.equal(res.headers.get('Content-Range'),'bytes '+start+'-'+end+'/'+size);
  if(code!==416) assert.equal(res.headers.get('Content-Length'),String(end-start+1));
  const bytes=new Uint8Array(await res.arrayBuffer());
  await Promise.all(waits);
  assert.deepEqual(calls,types);
  if(start<0||method==='HEAD')return assert.equal(bytes.length,0);
  assert.equal(bytes.length,end-start+1);
  for (let i=0;i<bytes.length;i+=16381) assert.equal(bytes[i],Math.floor((start+i)/block)+1);
  assert.equal(bytes.at(-1),Math.floor(end/block)+1);
}

test('aligned block, short final block and staged import',async()=>{
  await check('bytes=0-'+(block-1),0,block-1,['stream']);
  await check('bytes='+2*block+'-',2*block,size-1,['stream']);
  await check('bytes='+2*block+'-',2*block,size-1,['stream'],{},'GET',true);
});
test('resume, cross-block range and full file',async()=>{
  await check('bytes=101-'+(block-1),101,block-1,['arrayBuffer']);
  await check('bytes='+(block-7)+'-'+(2*block+4),block-7,2*block+4,['arrayBuffer','stream','arrayBuffer']);
  await check(null,0,size-1,['stream','stream','stream']);
  await check('bytes=9-',0,size-1,['stream','stream','stream'],{'If-Range':'"stale"'});
});
test('HEAD and invalid ranges never read KV',async()=>{
  await check(null,0,size-1,[],{},'HEAD');
  await check('bytes='+size+'-',-1,-1,[]);
});
