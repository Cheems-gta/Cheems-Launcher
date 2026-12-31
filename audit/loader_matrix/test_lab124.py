from pathlib import Path
import ctypes
import shutil
import subprocess
import tempfile
import unittest

ROOT=Path(__file__).resolve().parents[2]


@unittest.skipUnless(shutil.which('cc'), 'requires C compiler')
class Lab124(unittest.TestCase):
    def setUp(self):
        tmp=tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root=Path(tmp.name)

    def build(self,source,lab=True):
        path=self.root/('lab.so' if lab else 'regular.so')
        subprocess.run(['cc','-x','c','-','-std=gnu11','-Wall','-Wextra','-Werror',
                        '-DCHEEMS_TERRAIN_LAB='+str(int(lab)),'-fPIC','-shared',
                        '-I',str(ROOT/'runtime'),'-o',str(path)],input=source.encode(),check=True)
        return ctypes.CDLL(str(path))

    def test_softpipe_view_defaults(self):
        src='#include "lab-softpipe.h"\nint seed(const char *dir){return lab_view_defaults(dir);}'
        seed=self.build(src).seed
        folder=self.root/'1.21.1-fabric'
        folder.mkdir()
        path=bytes(folder)
        options=folder/'options.txt'
        original=b'autoJump:true\n'
        options.write_bytes(original)
        self.assertEqual(self.build(src,False).seed(path),0)
        self.assertEqual(seed(path),1)
        self.assertEqual(seed(path),0)
        self.assertEqual(options.read_bytes(),original+b'renderDistance:4\nsimulationDistance:5\n')
        for value in [b'renderDistance:16',b'simulationDistance:9',b'version:123',b'bad\x00data']:
            options.write_bytes(value)
            self.assertEqual(seed(path),0)
            self.assertEqual(options.read_bytes(),value)
        options.unlink()
        external=self.root/'external'
        external.write_bytes(original)
        options.symlink_to(external)
        self.assertEqual(seed(path),0)
        self.assertEqual(external.read_bytes(),original)
        options.unlink()
        options.write_bytes(original)
        (folder/'saves').mkdir()
        self.assertEqual(seed(path),0)
        self.assertEqual(options.read_bytes(),original)

    def test_legacy_iris_sampling(self):
        lib=self.build('#include "lab-iris.h"\nchar *adapt(const char *s,int n){return iris_legacy_source(s,n);}')
        lib.adapt.restype=ctypes.c_void_p
        signature=b'vec4 texture2D(sampler2D sampler, vec2 coord) { return texture(sampler, coord); }'
        call=b'\nvoid main(){frag=texture2D(a,b);} // mytexture2D texture2DLod texture2D_foo'
        original=signature+call
        self.assertFalse(lib.adapt(call,-1))
        self.assertFalse(lib.adapt(original,32))
        self.assertFalse(lib.adapt(original+b'\x00x',len(original)+2))
        ptr=lib.adapt(original+b'trailing',len(original))
        self.assertTrue(ptr)
        result=ctypes.string_at(ptr)
        ctypes.CDLL(None).free(ctypes.c_void_p(ptr))
        self.assertEqual(result,original.replace(b'texture2D(',b'chIrise2D('))
        self.assertFalse(lib.adapt(result,-1))

    def test_integer_sampler_coordinates(self):
        lib=self.build('#include "lab-iris.h"\nchar *adapt(const char *s,int n){return iris_legacy_source(s,n);}')
        lib.adapt.restype=ctypes.c_void_p
        source=(b'vec4 texture2D(sampler2D sampler, vec2 coord) { return texture(sampler, coord); }\n'
                b'ivec4 texture2D(isampler2D sampler, ivec2 coord) { return texture(sampler, coord); }\n'
                b'uvec4 texture2D(usampler2D sampler, uvec2 coord) { return texture(sampler, coord); }')
        ptr=lib.adapt(source,-1)
        self.assertTrue(ptr)
        result=ctypes.string_at(ptr)
        ctypes.CDLL(None).free(ctypes.c_void_p(ptr))
        self.assertEqual(result.count(b'return texture(sampler, vec2(coord));'),2)
        self.assertEqual(result.count(b'return texture(sampler, coord);'),1)
        self.assertEqual(len(result),len(source)+12)

    def test_iris330_profile_guards(self):
        lib=self.build('#include "lab-iris.h"\nchar *core(const char *s,int n){return iris_core330_source(s,n);}')
        lib.core.restype=ctypes.c_void_p
        original=b'#version 410 core\nin vec4 iris_Position;void main(){gl_Position=iris_Position;}'
        for bad in (original[:5], original.replace(b'iris_',b'custom_'),original+b'\n#if __VERSION__>330',
                    original+b'\n#extension GL_ARB_gpu_shader5 : require',original.replace(b'410',b'430'),
                    original+b'\x00data',original+b'\n#version 330'):
            self.assertFalse(lib.core(bad,len(bad)))
        ptr=lib.core(original+b'ignored',len(original))
        self.assertTrue(ptr)
        self.assertEqual(ctypes.string_at(ptr),original.replace(b'410',b'330'))
        ctypes.CDLL(None).free(ctypes.c_void_p(ptr))

    def test_sodium_light_attribute_guards(self):
        lib=self.build('#include "lab-iris.h"\nchar *core(const char *s,int n){return iris_core330_source(s,n);}')
        lib.core.restype=ctypes.c_void_p
        declaration=b'in ivec4 a_LightAndData;'
        source=(b'#version 410 core\nin vec3 iris_Position;\n'+declaration+
                b'\nuint _draw_id;\nvoid main(){_draw_id=a_LightAndData[3];}')
        for raw in (source, source.replace(b'uint _draw_id;',b'int _draw_id;'),
                    source.replace(b'[3]',b'[2]'), source+b'\n'+declaration,
                    source.replace(b'ivec4',b'uvec4'), source.replace(b'a_LightAndData',b'a_other')):
            with self.subTest(raw=raw):
                ptr=lib.core(raw+b'ignored',len(raw))
                self.assertTrue(ptr)
                try:
                    expected=raw.replace(b'410',b'330')
                    if raw==source:
                        expected=expected.replace(b'ivec4',b'uvec4')
                    self.assertEqual(ctypes.string_at(ptr),expected)
                    self.assertFalse(lib.core(expected,-1))
                finally:
                    ctypes.CDLL(None).free(ctypes.c_void_p(ptr))
