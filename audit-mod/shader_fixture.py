"""Stage only publisher files in the private temporary directory of one disposable test."""
import html, hashlib, json, re, subprocess, sys
from pathlib import Path
folder=Path(sys.argv[1])
assert folder.name=='1.12.2-forge'
def get(url):
    return subprocess.check_output(['curl','-fsSL','--proto','=https','--max-time','50','--retry-all-errors','--retry-delay','6','--retry','4','--max-filesize','33554432',url])
name='OptiFine_1.12.2_HD_U_G5.jar'
page=get('https://optifine.net/adloadx?f='+name).decode()
link=html.unescape(re.search(r'downloadx\?f=OptiFine_1.12.2_HD_U_G5.jar[^"\'<> ]*',page).group(0))
data=get('https://optifine.net/'+link)
assert hashlib.sha256(data).hexdigest()=='3b0006797771feb97f2d0d2908ae7c9a78cefb2e730af1c2e85d08a839ba271e'
(folder/'mods'/name).write_bytes(data)
if __import__('os').getenv('SHADER_TEST')=='engine':sys.exit(0)
item=json.loads(Path('app/cheems_ui/assets/forge/components.json').read_text())['1.21.1-fabric']['BSL'][0]['file']
assert item['url'].startswith('https://cdn.modrinth.com/') and item['filename']=='BSL_v10.1.9.zip'
data=get(item['url'])
assert hashlib.sha512(data).hexdigest()==item['hashes']['sha512']
(folder/'shaderpacks').mkdir()
(folder/'shaderpacks'/item['filename']).write_bytes(data)
(folder/'optionsshaders.txt').write_text('shaderPack='+item['filename']+'\n')
