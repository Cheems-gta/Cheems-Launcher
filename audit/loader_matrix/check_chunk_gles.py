"""Headless Linux Mesa regression. Draw twice and compare the complete framebuffer.

Independent of Android and the game. Requires cc, Mesa EGL and GLES 3.2.
"""
import ctypes as c
from hashlib import sha256
import os
from pathlib import Path
import struct
import subprocess
from tempfile import TemporaryDirectory

os.environ['EGL_PLATFORM']='surfaceless'
os.environ['LIBGL_ALWAYS_SOFTWARE']='true'
ROOT=Path(__file__).resolve().parents[2]
P,I,U,S=c.c_void_p,c.c_int,c.c_uint,c.c_char_p
B=c.c_ubyte
egl=c.CDLL('libEGL.so.1')

def bind(f,ret,*args):
    f.argtypes=args
    f.restype=ret
    return f

display=bind(egl.eglGetDisplay,P,P)(None)
assert display and bind(egl.eglInitialize,I,P,P,P)(display,None,None)
assert bind(egl.eglBindAPI,I,I)(0x30a0)
cfg,n=P(),I()
attrs=(I*9)(0x3033,1,0x3040,0x40,0x3024,8,0x3021,8,0x3038)
assert bind(egl.eglChooseConfig,I,P,P,P,I,P)(display,attrs,c.byref(cfg),1,c.byref(n)) and n.value
ctx=bind(egl.eglCreateContext,P,P,P,P,P)(display,cfg,None,(I*3)(0x3098,3,0x3038))
surface=bind(egl.eglCreatePbufferSurface,P,P,P,P)(display,cfg,(I*5)(0x3057,64,0x3056,64,0x3038))
assert surface and ctx and bind(egl.eglMakeCurrent,I,P,P,P,P)(display,surface,surface,ctx)
address=bind(egl.eglGetProcAddress,P,S)

def gl(name,ret,*args):
    ptr=address(('gl'+name).encode())
    assert ptr, name
    return c.CFUNCTYPE(ret,*args)(ptr)

print(gl('GetString',S,U)(0x1f01),gl('GetString',S,U)(0x1f02))
program=gl('CreateProgram',U)()
for kind,source in [(0x8b31,b'''#version 300 es
layout(location=0) in uvec2 position;
layout(location=1) in vec4 tint;
layout(location=2) in uvec2 uv;
layout(location=3) in uvec4 light;
out vec4 color;
void main(){
  gl_Position=vec4(vec2(position)/32.0-1.0,0.,1.);
  color=tint*float(uv.x)*float(light.x);
}'''),(0x8b30,b'''#version 300 es
precision highp float;
in vec4 color;
out vec4 frag;
void main(){frag=color;}''')]:
    shader=gl('CreateShader',U,U)(kind)
    gl('ShaderSource',None,U,I,P,P)(shader,1,c.byref(S(source)),None)
    gl('CompileShader',None,U)(shader)
    status=I()
    gl('GetShaderiv',None,U,U,P)(shader,0x8b81,c.byref(status))
    assert status.value
    gl('AttachShader',None,U,U)(program,shader)
gl('LinkProgram',None,U)(program)
gl('GetProgramiv',None,U,U,P)(program,0x8b82,c.byref(status))
assert status.value
gl('UseProgram',None,U)(program)
gl('Viewport',None,I,I,I,I)(0,0,64,64)
vao=U()
gl('GenVertexArrays',None,I,P)(1,c.byref(vao))
gl('BindVertexArray',None,U)(vao)
buffers=(U*2)()
gl('GenBuffers',None,I,P)(2,buffers)
vertices=bytearray(70004*20)
for base,x,color in [(70000,0,0xff0000ff),(1,32,0xff00ff00)]:
    for i,(dx,y) in enumerate([(0,0),(32,0),(32,64),(0,64)]):
        struct.pack_into('<IIIHHI',vertices,(base+i)*20,x+dx,y,color,1,0,1)
indices=struct.pack('<12H',0,1,2,2,3,0,3,0,1,1,2,3)
for target,buffer,data in [(0x8892,buffers[0],bytes(vertices)),(0x8893,buffers[1],indices)]:
    gl('BindBuffer',None,U,U)(target,buffer)
    gl('BufferData',None,U,c.c_ssize_t,P,U)(target,len(data),data,0x88e4)
for i,(num,kind,offset) in enumerate([(2,0x1405,0),(4,0x1401,8),(2,0x1403,12),(4,0x1401,16)]):
    gl('EnableVertexAttribArray',None,U)(i)
    if i==1:
        gl('VertexAttribPointer',None,U,I,U,B,I,P)(i,num,kind,1,20,offset)
    else:
        gl('VertexAttribIPointer',None,U,I,U,I,P)(i,num,kind,20,offset)
gl('BindBuffer',None,U,U)(0x8892,0)

def read():
    pixels=c.create_string_buffer(64*64*4)
    gl('ReadPixels',None,I,I,I,I,U,U,P)(0,0,64,64,0x1908,0x1401,pixels)
    assert gl('GetError',U)()==0
    return pixels.raw

def reference():
    gl('Clear',None,U)(0x4000)
    for offset,base in [(0,70000),(12,1)]:
        gl('DrawElementsBaseVertex',None,U,I,U,P,I)(4,6,0x1403,offset,base)
    return read()

expected=reference()
assert expected==(b'\xff\x00\x00\xff'*32+b'\x00\xff\x00\xff'*32)*64
with TemporaryDirectory() as tmp:
    lib=Path(tmp)/'check.so'
    subprocess.run(['cc','-x','c','-','-std=c11','-Wall','-Werror','-fPIC','-shared',
                    '-I',ROOT/'runtime','-o',lib],check=True,input=b'''
#include "chunk-draw.h"
int check(const DrawOps *ops) {
    const int counts[]={6,6};
    const int bases[]={70000,1};
    const void *indices[]={NULL,(void *)12};
    return draw_chunks(ops,4,counts,0x1403,indices,2,bases);
}
''')
    ops=(P*8)(None,*[address(('gl'+n).encode()) for n in (
        'DrawElements','GetIntegerv','GetVertexAttribiv','GetVertexAttribPointerv',
        'BindBuffer','VertexAttribIPointer','VertexAttribPointer')])
    gl('Clear',None,U)(0x4000)
    assert bind(c.CDLL(str(lib)).check,I,P)(ops)
    result=read()
    assert result==expected
    gl('GetIntegerv',None,U,P)(0x8894,c.byref(status))
    assert status.value==0 and reference()==expected
    print('PASS native and rebased output matched, VAO and binding restored',sha256(result).hexdigest())
