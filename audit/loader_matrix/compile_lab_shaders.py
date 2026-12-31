"""Host GL checks for pinned Modrinth JARs. No Android or game grade is inferred.

python compile_lab_shaders.py DIRECTORY /absolute/path/libOSMesa.so.8
DIRECTORY contains <game>-<loader>.jar from shaders.json, named by recipe key.
"""
from pathlib import Path
from hashlib import sha512
import ctypes as c
import json
import os
import re
import sys
import subprocess
import tempfile
import zipfile

ROOT=Path(__file__).resolve().parents[2]
INT,VOID,STR=c.c_int,c.c_void_p,c.c_char_p


def jar(key):
    records=json.loads((ROOT/'cheems_ui/assets/forge/shaders.json').read_text())[key]
    f,=[r['file'] for r in records if r['file']['filename'].startswith(('iris','oculus'))]
    p=Path(sys.argv[1])/(key+'.jar')
    assert sha512(p.read_bytes()).hexdigest()==f['hashes']['sha512']
    print(f['filename'],'SHA512 verified')
    return zipfile.ZipFile(p)


def gl(name,ret,*params):
    return c.CFUNCTYPE(ret,*params)(proc(name.encode()))


def check(vertex,fragment):
    program=gl('glCreateProgram',INT)()
    for kind,src in [(0x8B31,vertex),(0x8B30,fragment)]:
        shader=gl('glCreateShader',INT,INT)(kind)
        gl('glShaderSource',None,INT,INT,VOID,VOID)(shader,1,c.byref(STR(src)),None)
        gl('glCompileShader',None,INT)(shader)
        status=INT()
        gl('glGetShaderiv',None,INT,INT,VOID)(shader,0x8B81,c.byref(status))
        if not status.value:
            buf=c.create_string_buffer(4096)
            gl('glGetShaderInfoLog',None,INT,INT,VOID,VOID)(shader,len(buf),None,buf)
            return buf.value.decode()
        gl('glAttachShader',None,INT,INT)(program,shader)
    gl('glLinkProgram',None,INT)(program)
    gl('glGetProgramiv',None,INT,INT,VOID)(program,0x8B82,c.byref(status))
    if not status.value:
        buf=c.create_string_buffer(4096)
        gl('glGetProgramInfoLog',None,INT,INT,VOID,VOID)(program,len(buf),None,buf)
        return buf.value.decode()
    return 'PASS'


def driver():
    print(*[gl('glGetString',STR,INT)(i).decode() for i in (0x1F01,0x1F02,0x8B8C)])


def color():
    global proc
    os.environ['GALLIUM_DRIVER']='softpipe'
    lib=c.CDLL(sys.argv[2])
    proc=lib.OSMesaGetProcAddress
    proc.restype=VOID
    lib.OSMesaCreateContextExt.restype=VOID
    ctx=lib.OSMesaCreateContextExt(0x1908,24,8,0,None)
    pixels=(INT*64)()
    assert ctx and lib.OSMesaMakeCurrent(VOID(ctx),pixels,0x1401,8,8)
    driver()
    with jar('1.16.5-forge') as z:
        src=z.read('colorSpace.csh')
        assert b'#version 430 core' in src
        frag=b'#version 330 core\n#define CURRENT_COLOR_SPACE 2\n#define SRGB 0\n#define DISPLAY_P3 2\n'+src.split(b'#version 330 core\n#endif',1)[1]
        result=check(z.read('colorSpace.vsh'),frag)
        print('GLSL 330 fragment conversion compile and link',result)
        assert result=='PASS'
    # Compile both stages on a real GL 3.3 driver. The invalid program must
    # still produce a compiler error, not a substituted or cached program.
    with tempfile.TemporaryDirectory() as tmp:
        so=Path(tmp)/'core.so'
        subprocess.run(['cc','-shared','-fPIC','-I',str(ROOT/'runtime'),'-x','c','-','-o',str(so)],
                       input=b'#include "lab-iris.h"\nchar *fix(const char *s,int n){return iris_core330_source(s,n);}\nchar *packed(const char *s,int n){return iris_packed_fallback(s,n);}',check=True)
        adapt=c.CDLL(str(so)).fix
        adapt.restype=VOID
        def transform(s):
            out=adapt(s,len(s))
            if out:
                fixed=c.string_at(out)
                c.CDLL(None).free(VOID(out))
                return fixed
        v=b'#version 410 core\nin vec4 iris_Position;void main(){gl_Position=iris_Position;}'
        f=b'#version 410 core\nout vec4 iris_FragData0;void main(){iris_FragData0=vec4(1.);}'
        for other in (v[:10],v+b'\0',v+b'\n#if __VERSION__>330\n#endif',v+b'\n#extension GL_ARB_gpu_shader5 : require',
                      v.replace(b'iris_',b'user_'),v.replace(b'410',b'430'),v.replace(b'core',b'compatibility')):
            assert transform(other) is None
        assert transform(v)==v.replace(b'410',b'330')
        assert transform(f)==f.replace(b'410',b'330')
        # Compiled on a real 3.3 context, including a negative control
        # for the exact signed/unsigned error in the Android Iris trace.
        draw=(b'#version 410 core\nin ivec4 a_LightAndData;\nuint _draw_id;\n'
              b'in vec4 iris_Position;void main(){_draw_id = a_LightAndData[3];'
              b'gl_Position=iris_Position+vec4(float(_draw_id));}')
        wrong=check(draw.replace(b'410',b'330'),transform(f))
        fixed=transform(draw)
        assert fixed==draw.replace(b'410',b'330').replace(b'in ivec4',b'in uvec4')
        assert b'in ivec4' in transform(draw.replace(b'[3]',b'[2]'))
        assert b'in ivec4' in transform(draw.replace(b'uint _draw_id;',b'int _draw_id;'))
        assert transform(fixed) is None
        result=check(fixed,transform(f))
        print('Sodium draw ID fixture',wrong.splitlines()[0],'unsigned input',result)
        assert 'uint' in wrong and result=='PASS'
        # Read actual UTF-8 shader constants from the already verified jar.
        with jar('1.20.1-fabric') as z:
            cls=z.read('net/irisshaders/iris/pipeline/SodiumTerrainPipeline.class')
        programs=[]
        for match in re.finditer(b'#version 330 core',cls):
            at=match.start()
            size=int.from_bytes(cls[at-2:at],'big')
            assert cls[at-3]==1
            programs.append(cls[at:at+size])
        vert,=[s for s in programs if b'a_PosId' in s]
        frag,=[s for s in programs if b'out_FragColor' in s]
        adapt=c.CDLL(str(so)).packed
        adapt.restype=VOID
        packed=transform(vert)
        assert packed and b'a_Position' in packed and b'a_LightAndData' in packed and b'a_PosId' not in packed
        for src in (packed,frag,vert[:-500],vert.replace(b'a_PosId',b'a_Custom'),
                    vert.replace(b'4.8828125E-4f',b'1.0'),vert+b'\0'):
            assert transform(src) is None
        result=check(packed,frag)
        print('Iris fallback with packed terrain and original fragment',result)
        assert result=='PASS'
        adapt=c.CDLL(str(so)).fix
        adapt.restype=VOID
        named=f.replace(b'void main()',b'float far_double=2.0;vec2 double_pixels=vec2(1.);void main()')
        assert check(transform(v),transform(named))=='PASS'
        assert transform(f+b'\ndouble exactValue;') is None
        print('Identifier boundary and genuine double guard PASS')
        before=check(v,f)
        after=check(transform(v),transform(f))
        negative=check(transform(v),transform(f+b'\nvoid broken('))
        print('Core fixture',before.splitlines()[0],'retargeted',after,'invalid',negative.splitlines()[0])
        assert '4.10' in before and after=='PASS' and 'error' in negative.lower()
    lib.OSMesaDestroyContext(VOID(ctx))


def iris():
    global proc
    e=c.CDLL('libEGL.so.1')
    e.eglGetPlatformDisplay.restype=e.eglCreateContext.restype=VOID
    display=VOID(e.eglGetPlatformDisplay(0x31DD,None,None))
    assert e.eglInitialize(display,None,None)
    attrs=(INT*5)(0x3033,1,0x3040,64,0x3038)
    config,count=VOID(),INT()
    assert e.eglChooseConfig(display,attrs,c.byref(config),1,c.byref(count)) and count.value
    ctx=VOID(e.eglCreateContext(display,config,None,(INT*3)(0x3098,3,0x3038)))
    assert ctx and e.eglMakeCurrent(display,None,None,ctx)
    proc=e.eglGetProcAddress
    proc.restype=VOID
    driver()
    with tempfile.TemporaryDirectory() as tmp:
        so=Path(tmp)/'adapt.so'
        subprocess.run(['cc','-shared','-fPIC','-I',str(ROOT/'runtime'),'-x','c','-','-o',str(so)],
                       input=b'#include "lab-iris.h"\nchar *fix(const char *src){return iris_legacy_source(src,-1);}',check=True)
        adapt=c.CDLL(str(so)).fix
        adapt.restype=VOID
        failures=[]
        for game in ('1.17.1-fabric','1.18-fabric','1.18.1-fabric','1.17-fabric','1.19-forge','1.19.1-forge'):
            with jar(game) as z:
                name,=[n for n in z.namelist() if n.endswith('/TriforcePatcher.class')]
                cls=z.read(name)
            funcs=re.findall(rb'(?:[iu]?vec4) (?:texture|texelFetch|shadow)\w+\([^\n{}]+\) \{ return [^{}]+; \}',cls)
            assert len(funcs)>=3
            vertex=b'#version 300 es\nvoid main(){gl_Position=vec4(0.);}'
            src=b'#version 300 es\nprecision highp float;\nprecision highp sampler3D;\nprecision highp sampler2DShadow;\nprecision highp isampler2D;\nprecision highp usampler2D;\n'
            src+=b'\n'.join(funcs)+b'\nuniform sampler2D image;out vec4 frag;void main(){frag=texture2D(image,vec2(.5));}'
            ptr=adapt(src)
            assert ptr
            fixed=c.string_at(ptr)
            c.CDLL(None).free(VOID(ptr))
            result=check(vertex,fixed)
            original=check(vertex,src)
            print(game,len(funcs),'helpers, original:',original.splitlines()[0],'adapted:',result[:420])
            if result!='PASS':
                failures.append(game)
    assert not failures,failures


if __name__=='__main__':
    if len(sys.argv)==4 and sys.argv[3]=='egl':
        iris()
    else:
        color()
        subprocess.run([sys.executable,*sys.argv,'egl'],check=True)
