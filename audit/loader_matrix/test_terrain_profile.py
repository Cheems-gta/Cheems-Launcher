"""Exercise the actual native profile with disposable files from the asset inventory."""
from pathlib import Path
import ctypes
import json
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]


@unittest.skipUnless(shutil.which('cc'), 'requires C compiler')
class TerrainProfile(unittest.TestCase):
    def setUp(self):
        temp=tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root=Path(temp.name)
        self.load_profile(True)

    def load_profile(self, lab):
        library=self.root/('fixture.so' if lab else 'regular.so')
        flags=['-DCHEEMS_TERRAIN_LAB=1'] if lab else []
        subprocess.run(['cc',*flags,'-x','c','-','-std=c11','-Wall','-Wextra','-Werror','-fPIC',
                        '-shared','-I',str(ROOT/'runtime'),'-o',str(library)],
                       input=b'''#include "terrain-profile.h"
bool use(const char *dir, bool compatibility, bool fixed) {
    return terrain_pair(dir,compatibility,fixed);
}
bool sodium(const char *dir) { return lab_sodium_121(dir,false,false); }
bool config(const char *root, char *out, size_t size) {
    return terrain_settings(root,out,size);
}
''', check=True)
        native=ctypes.CDLL(str(library))
        self.use=native.use
        self.use.argtypes=[ctypes.c_char_p,ctypes.c_bool,ctypes.c_bool]
        self.use.restype=ctypes.c_bool
        self.sodium=native.sodium
        self.sodium.argtypes=[ctypes.c_char_p]
        self.sodium.restype=ctypes.c_bool
        self.config=native.config
        self.config.argtypes=[ctypes.c_char_p,ctypes.c_char_p,ctypes.c_size_t]
        self.config.restype=ctypes.c_bool

    def test_sodium_without_iris_is_lab_only(self):
        instance=self.root/'1.21.1-fabric'
        mods=instance/'mods'
        mods.mkdir(parents=True)
        jar=mods/'sodium-fabric-0.6.13+mc1.21.1.jar'
        jar.touch()
        self.assertFalse(self.sodium(bytes(instance)))
        jar.write_bytes(b'x')
        self.assertTrue(self.sodium(bytes(instance)))
        self.assertFalse(self.use(bytes(instance),False,False))
        self.load_profile(False)
        self.assertFalse(self.sodium(bytes(instance)))

    def test_iris_embedded_sodium(self):
        instance=self.root/'1.17-fabric'
        mods=instance/'mods'
        mods.mkdir(parents=True)
        jar=mods/'iris-mc1.17-1.1.1.jar'
        jar.touch()
        self.assertFalse(self.use(bytes(instance),False,False))
        jar.write_bytes(b'fixture')
        self.assertTrue(self.use(bytes(instance),False,False))
        self.assertFalse(self.use(bytes(instance),True,False))
        self.load_profile(False)
        self.assertFalse(self.use(bytes(instance),False,False))

    def test_active_pair_only(self):
        data=json.loads((ROOT/'cheems_ui/assets/forge/shaders.json').read_text())
        data.update(json.loads((ROOT/'cheems_ui/assets/forge/neoculus.json').read_text()))
        for profile in ['1.21.1-neoforge','1.19-forge','1.19.2-forge','1.19-fabric','1.19.1-fabric','1.19.3-fabric','1.20-fabric','1.20.1-fabric','1.21-fabric','1.21.1-fabric','1.17.1-fabric','1.18-fabric','1.18.1-fabric','1.19.2-fabric','1.19.4-fabric','1.18.2-fabric','1.18.2-forge','1.16.5-forge','1.16.5-fabric']:
            with self.subTest(profile=profile):
                instance=self.root/profile
                mods=instance/'mods'
                mods.mkdir(parents=True)
                files=[mods/rec['file']['filename'] for rec in data[profile]]
                self.assertEqual(len(files),2)
                fixed=profile.startswith("1.16.5-")
                name=bytes(instance)
                self.assertFalse(self.use(name,False,fixed))
                files[0].write_bytes(b'x')
                self.assertFalse(self.use(name,False,fixed))
                files[1].write_bytes(b'x')
                self.assertTrue(self.use(name,False,fixed))
                self.assertFalse(self.use(name,True,fixed))
                self.assertFalse(self.use(name,False,not fixed))
                files[0].rename(files[0].with_suffix('.jar.disabled'))
                self.assertFalse(self.use(name,False,fixed))

    def test_1191_mismatched_rubidium_pin_is_not_a_profile(self):
        data=json.loads((ROOT/'cheems_ui/assets/forge/shaders.json').read_text())
        instance=self.root/'1.19.1-forge'
        (instance/'mods').mkdir(parents=True)
        for rec in data[instance.name]:
            (instance/'mods'/rec['file']['filename']).write_bytes(b'x')
        self.assertFalse(self.use(bytes(instance),False,False))

    def test_regular_build_does_not_enable_unverified_profiles(self):
        self.load_profile(False)
        data=json.loads((ROOT/'cheems_ui/assets/forge/shaders.json').read_text())
        data.update(json.loads((ROOT/'cheems_ui/assets/forge/neoculus.json').read_text()))
        for profile in ['1.21.1-neoforge','1.19-forge','1.19.2-forge','1.19-fabric','1.19.1-fabric','1.19.3-fabric','1.20-fabric','1.20.1-fabric','1.21-fabric','1.21.1-fabric','1.16.5-forge','1.18.2-fabric']:
            instance=self.root/profile
            (instance/'mods').mkdir(parents=True)
            for rec in data[profile]:
                (instance/'mods'/rec['file']['filename']).write_bytes(b'x')
            self.assertFalse(self.use(bytes(instance),False,profile.startswith('1.16.5-')))

    def test_rejected_driver_not_staged_in_normal_lab(self):
        args=['bash',str(ROOT/'runtime/stage-ng-gl4es.sh'),str(self.root),'arm64-v8a','device']
        for lab,probe in [('false','true'),('true','false')]:
            env={'LAB':lab,'NG_GL4ES_TEST':probe}
            subprocess.run(args,env=env,check=True)
        # Never ship the experimental library from a reused output directory.
        lib=self.root/'graphics/libng_gl4es.so'
        lib.parent.mkdir()
        lib.touch()
        error=subprocess.run(args,env={'LAB':'true'},capture_output=True)
        self.assertNotEqual(error.returncode,0)
        self.assertIn(b'Unexpected NG-GL4ES',error.stderr)

    def test_renderer_directory_is_private(self):
        settings=self.root/'mg201/config.json'
        settings.parent.mkdir()
        settings.write_text('{"existing":true}')
        buf=ctypes.create_string_buffer(1024)
        self.assertFalse(self.config(bytes(self.root),buf,5))
        for _ in range(2):
            self.assertTrue(self.config(bytes(self.root),buf,len(buf)))
            current=Path(buf.value.decode())/'config.json'
            self.assertEqual(json.loads(current.read_text()),
                             {'multidrawOrderElementsBaseVertex':'basevertex,unroll'})
            self.assertEqual(settings.read_text(),'{"existing":true}')
