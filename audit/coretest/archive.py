"""Check the Android payload without executing or unpacking native code."""
import hashlib, io, re, sys, tarfile, zipfile
from pathlib import Path

apk = Path(sys.argv[1])
abi = sys.argv[2]
arch, machine = {'arm64-v8a': ('arm64',183), 'x86_64':('x86_64',62)}[abi]
def verify(message, valid):
    if not valid:
        raise ValueError(message)
    print("OK",message)
def elf(data):
    return data[:6]==b'\x7fELF\x02\x01' and int.from_bytes(data[18:20],'little')==machine
print(apk.name, hashlib.file_digest(apk.open('rb'),'sha256').hexdigest())
with zipfile.ZipFile(apk) as z:
    verify('no private signing files', not any(n.lower().endswith(('.jks','.pepk','.keystore','.p12')) for n in z.namelist()))
    for java in [8,17,21,25]:
        prefix=f'assets/app_runtime/java/jre{java}/'
        with tarfile.open(fileobj=z.open(prefix+f'bin-{arch}.tar.xz'),mode='r|xz') as tf:
            found=set()
            for member in tf:
                if not member.isfile(): continue
                name=Path(member.name).name
                if name in ('libjli.so','libjvm.so'):
                    verify(f'Java {java} {member.name} {abi}',elf(tf.extractfile(member).read(20)))
                    found.add(name)
            verify(f'Java {java} launch pair',len(found)==2)
    for module in ['fcl','pojavexec','openal','EGL_mesa','mobileglues','gl4es_114','ng_gl4es','zink_dri','awt_xawt','vkshim','EGL_angle','GLESv2_angle']+(['vulkan_freedreno'] if arch=='arm64' else []):
        path=f'lib/{abi}/lib{module}.so'
        with z.open(path) as stream:
            verify(path,elf(stream.read(20)))
    for rev in ['3.3.3','3.4.1']:
        base=f'assets/app_runtime/lwjgl/{rev}/'
        classes=set()
        for name in z.namelist():
            if name.startswith(base) and name.endswith('.jar'):
                with zipfile.ZipFile(io.BytesIO(z.read(name))) as dep:
                    classes.update(dep.namelist())
        for name in ['org/lwjgl/glfw/GLFW.class','org/lwjgl/opengl/Display.class']:
            verify(rev+' '+name,name in classes)
    for name in sorted(z.namelist()):
        if name.startswith('assets/app_runtime/') and name.endswith('.so'):
            with z.open(name) as f:
                verify(name, '/natives/'+abi+'/' in name and elf(f.read(20)))
    for group, prefix, expected in [
        ('caciocavallo','net/java/openjdk/cacio/', ['ctc/CTCToolkit','ctc/CTCGraphicsEnvironment']),
        ('caciocavallo17','com/github/caciocavallosilano/cacio/',
         ['ctc/CTCToolkit','ctc/CTCGraphicsEnvironment','agent/CTCJavaAgent','peer/CacioToolkit'])
    ]:
        classes=set()
        for name in z.namelist():
            if name.startswith(f'assets/app_runtime/{group}/') and name.endswith('.jar'):
                with zipfile.ZipFile(io.BytesIO(z.read(name))) as jar:
                    verify(name+' CRC',jar.testzip() is None)
                    classes.update(jar.namelist())
        for cls in expected:
            verify(group+' '+cls,prefix+cls+'.class' in classes)
        if group=='caciocavallo':
            verify(group+' CacioToolkit','sun/awt/peer/cacio/CacioToolkit.class' in classes)
    for name in sorted(z.namelist()):
        if name.startswith('assets/licenses/') or name in ('assets/FCL-LICENSE','assets/HMCL-LICENSE'):
            print('NOTICE',name,hashlib.sha256(z.read(name)).hexdigest())
