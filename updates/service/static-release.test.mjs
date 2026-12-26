import test from "node:test";
import assert from "node:assert/strict";
import {readFileSync} from "node:fs";
const raw=readFileSync(new URL("worker.mjs",import.meta.url),"utf8");
const origin="https://updates.cheems.win";
const size=16*1024*1024;
const older={version:"cheems.39.14",size:51,code:1418,sha256:"a".repeat(64)};
const next={version:"cheems.39.19",size:size+7,code:1423,sha256:"b".repeat(64),assets:true};
const rendered=raw.replace("__RELEASES__",JSON.stringify([older,next])).replace("__CURRENT__",JSON.stringify(next.version));
const worker=(await import("data:text/javascript,"+encodeURIComponent(rendered))).default;
globalThis.FixedLengthStream=class extends TransformStream { constructor(n) {
  let left=n;
  super({transform(bytes,c){left-=bytes.byteLength;assert.ok(left>=0);c.enqueue(bytes)},flush(){assert.equal(left,0)}});
}};
function mock(data,type){
  return type==="stream"?new Response(data).body:data.buffer;
}
const env={APK:{async get(key,{type}){
  assert.equal(key,older.sha256+"/0");return mock(new Uint8Array(older.size).fill(8),type);
}},BIN:{async fetch(req){
  const i=req.url.endsWith("/1.bin")?1:0;
  assert.equal(req.url,origin+"/signed/"+next.sha256+"/"+i+".bin");
  return new Response(new Uint8Array(i?7:size).fill(2+i));
}}};
async function run(file,headers={},method="GET"){
  let task;
  const path=typeof file==="string"?file:"/android/Cheems-Launcher-"+file.version+".apk";
  const response=await worker.fetch(new Request(origin+path,{headers,method}),env,{waitUntil(p){task=p}});
  const body=new Uint8Array(await response.arrayBuffer());
  await task;
  return {status:response.status,body,headers:response.headers};
}
test("manifest is compatible with existing clients and hides storage metadata",async()=>{
  const res=await run("/android.json");
  assert.equal(res.status,200);
  const {assets,...expected}=next;
  assert.deepEqual(JSON.parse(new TextDecoder().decode(res.body)),expected);
  assert.equal(res.headers.get("cache-control"),"no-store");
  assert.equal((await run("/signed/"+next.sha256+"/0.bin")).status,404);
});
test("old APKs retain their KV route",async()=>{
  const res=await run(older,{range:"bytes=9-15"});
  assert.equal(res.status,206);assert.equal(res.body.length,7);assert.equal(res.body[0],8);
});
test("first block, cross-boundary resume, final block and out of range",async()=>{
  assert.equal((await run(next,{range:"bytes=0-"+(size-1)})).body.length,size);
  const resume=await run(next,{range:"bytes="+(size-3)+"-"+(size+1)});
  assert.equal(resume.status,206);
  assert.equal(resume.headers.get("content-range"),"bytes "+(size-3)+"-"+(size+1)+"/"+(size+7));
  assert.deepEqual([...resume.body],[2,2,2,3,3]);
  assert.equal((await run(next,{range:"bytes="+size+"-"})).body.length,7);
  assert.equal((await run(next,{range:"bytes="+next.size+"-"})).status,416);
});
test("full responses stream in order, HEAD is bodyless, If-Range respects ETag",async()=>{
  const res=await run(next,{range:"bytes=4-7","if-range":"bad"});
  assert.equal(res.status,200);assert.equal(res.body.length,next.size);
  assert.equal(res.body[size-1],2);assert.equal(res.body[size],3);
  assert.equal((await run(next,{},"HEAD")).body.length,0);
});
