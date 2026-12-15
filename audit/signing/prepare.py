"""Prepare the public signing block from a locally signed build. No key material is read here."""
import argparse, base64, gzip, hashlib, json, struct, zipfile
from pathlib import Path

def digest(path):
    with path.open('rb') as file:
        return hashlib.file_digest(file,'sha256').hexdigest()

def block(path):
    with zipfile.ZipFile(path) as apk:
        offset=apk.start_dir
    with path.open('rb') as stream:
        stream.seek(offset-24)
        size,magic=struct.unpack('<Q16s',stream.read(24))
        assert magic==b'APK Sig Block 42' and 32<size<1024*1024
        start=offset-size-8
        stream.seek(start)
        assert struct.unpack('<Q',stream.read(8))[0]==size
        return start,offset

def compare(a,b,limit):
    with a.open('rb') as first, b.open('rb') as second:
        while limit>0:
            length=min(limit,1024*1024)
            assert first.read(length)==second.read(length), 'signing changed APK contents'
            limit-=length

def prepare(original,signed,recipe):
    start,offset=block(original)
    new_start,new_offset=block(signed)
    # apksigner can add NUL padding before the new signing block.
    compare(original,signed,min(start,new_start))
    with signed.open('rb') as after, original.open('rb') as before:
        after.seek(min(start,new_start))
        prefix=after.read(new_start-min(start,new_start))
        assert not prefix.strip(b'\0')
        signature=after.read(new_offset-new_start)
        after.seek(new_offset)
        before.seek(offset)
        directory=before.read()
        updated=after.read()
        end=directory.rfind(b'PK\x05\x06')
        assert end>=0 and directory[:end+16]==updated[:end+16] and directory[end+20:]==updated[end+20:]
        assert struct.unpack_from('<I',updated,end+16)[0]==new_offset
        info={'original':digest(original),'signed':digest(signed),'start':new_start,
              'block':base64.b64encode(gzip.compress(signature,mtime=0)).decode('ascii')}
        recipe.write_text(json.dumps(info,indent=2)+'\n')

def apply(original,recipe,signed):
    info=json.loads(recipe.read_text())
    assert digest(original)==info['original']
    start,offset=block(original)
    new_start=info['start']
    assert abs(start-new_start)<65536
    signature=gzip.decompress(base64.b64decode(info['block'],validate=True))
    assert len(signature)<1024*1024 and signature.endswith(b'APK Sig Block 42')
    with original.open('rb') as source, signed.open('xb') as target:
        remaining=min(start,new_start)
        while remaining:
            part=source.read(min(remaining,1024*1024))
            assert part
            target.write(part)
            remaining-=len(part)
        target.write(b'\0'*max(0,new_start-start))
        target.write(signature)
        source.seek(offset)
        directory=bytearray(source.read())
        end=directory.rfind(b'PK\x05\x06')
        assert end>=0
        struct.pack_into('<I',directory,end+16,target.tell())
        target.write(directory)
    assert digest(signed)==info['signed']

if __name__=='__main__':
    parser=argparse.ArgumentParser()
    parser.add_argument('action',choices=['prepare','apply'])
    parser.add_argument('original',type=Path)
    parser.add_argument('signed',type=Path)
    parser.add_argument('recipe',type=Path)
    args=parser.parse_args()
    if args.action=='prepare':
        prepare(args.original,args.signed,args.recipe)
    else:
        apply(args.original,args.recipe,args.signed)
