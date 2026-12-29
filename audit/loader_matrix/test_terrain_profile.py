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
        library=self.root/'fixture.so'
        subprocess.run(['cc','-x','c','-','-std=c11','-Wall','-Wextra','-Werror','-fPIC',
                        '-shared','-I',str(ROOT/'runtime'),'-o',str(library)],
                       input=b'''#include "terrain-profile.h"
bool use(const char *dir, bool compatibility, bool fixed) {
    return terrain_pair(dir,compatibility,fixed);
}
bool config(const char *root, char *out, size_t size) {
    return terrain_settings(root,out,size);
}
''', check=True)
        native=ctypes.CDLL(str(library))
        self.use=native.use
        self.use.argtypes=[ctypes.c_char_p,ctypes.c_bool,ctypes.c_bool]
        self.use.restype=ctypes.c_bool
        self.config=native.config
        self.config.argtypes=[ctypes.c_char_p,ctypes.c_char_p,ctypes.c_size_t]
        self.config.restype=ctypes.c_bool

    def test_active_pair_only(self):
        data=json.loads((ROOT/'cheems_ui/assets/forge/shaders.json').read_text())
        for profile in ['1.21.1-fabric','1.18.2-fabric','1.18.2-forge','1.16.5-forge','1.16.5-fabric']:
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
