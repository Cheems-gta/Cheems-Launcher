from pathlib import Path
import gzip,json,base64,zipfile,struct,hashlib
meta=json.loads(Path(__file__).with_name('signature.json').read_text())
src=Path('helper.apk')
assert hashlib.sha256(src.read_bytes()).hexdigest()==meta['unsigned']
offset=zipfile.ZipFile(src).start_dir
raw=src.read_bytes()
block=gzip.decompress(base64.b64decode(meta['block']))
assert block.endswith(b'APK Sig Block 42')
result=bytearray(raw[:offset]+block+raw[offset:])
struct.pack_into('<I',result,result.rfind(b'PK\x05\x06')+16,offset+len(block))
assert hashlib.sha256(result).hexdigest()==meta['signed']
Path('signed-test.apk').write_bytes(result)
