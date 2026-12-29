from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]


@unittest.skipUnless(shutil.which("cc"), "requires C compiler")
class ChunkDraw(unittest.TestCase):
    def test_offsets_and_exclusive_profile(self):
        with tempfile.TemporaryDirectory() as tmp:
            folder=Path(tmp)
            binary=folder/'check'
            def seed(path):
                return int(subprocess.check_output([binary,path]))
            for lab in [0,1]:
                subprocess.run(['cc','-std=c11','-Wall','-Wextra','-Werror',
                                '-DCHEEMS_TERRAIN_LAB='+str(lab),'-I',ROOT/'runtime',
                                ROOT/'audit/chunk-draw-test.c','-o',binary],check=True)
                subprocess.run([binary],check=True)
                for loader,mod in [('fabric','sodium'),('forge','rubidium')]:
                    instance=folder/('1.18.2-'+loader)
                    instance.mkdir(exist_ok=True)
                    self.assertEqual(seed(instance),lab)
                    target=instance/'config'/(mod+'-mixins.properties')
                    if not lab:
                        self.assertFalse(target.exists())
                        continue
                    self.assertEqual(target.read_text(),'mixin.features.chunk_rendering=false\n')
                    target.write_text('existing')
                    self.assertEqual(seed(instance),0)
                    self.assertEqual(target.read_text(),'existing')
                    target.unlink()
                    (instance/'saves').mkdir()
                    self.assertEqual(seed(instance),0)
                    self.assertFalse(target.exists())
            other=folder/'1.21.1-fabric'
            other.mkdir()
            self.assertEqual(seed(other),0)
            self.assertFalse((other/'config').exists())
