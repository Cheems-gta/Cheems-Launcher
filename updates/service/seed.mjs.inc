  // Only used to import already published releases. Never trust arbitrary URLs.
  if (file.blocks) {
    const start = index * block, end = Math.min(start+block,file.size)-1;
    const origin = 'https://github.com/Cheems-gta/Cheems-Launcher/releases/download/cheems-autonomy-'+
      file.version.slice(7)+'/Cheems-Launcher-'+file.version+'.apk';
    const r = await fetch(origin,{headers:{Range:'bytes='+start+'-'+end,'User-Agent':'Cheems-Launcher-Release-Sync'}});
    if (r.status!==206 || r.headers.get('Content-Range')!=='bytes '+start+'-'+end+'/'+file.size ||
        Number(r.headers.get('Content-Length'))!==end-start+1) {
      await r.body?.cancel();
      throw new Error('Import response '+r.status);
    }
    const data=await r.arrayBuffer();
    const hash=Array.from(new Uint8Array(await crypto.subtle.digest('SHA-256',data)),n=>n.toString(16).padStart(2,'0')).join('');
    if (hash!==file.blocks[index]) throw new Error('Import checksum');
    await env.APK.put(key,data);
    return data;
  }
