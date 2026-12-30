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
