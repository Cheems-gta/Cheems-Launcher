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
                profiles=[(v+'-fabric','sodium') for v in
                          ('1.17.1','1.18.1','1.18.2','1.19','1.19.1','1.19.3','1.20','1.19.2','1.19.4')]
                profiles.extend((v+'-forge','rubidium') for v in ('1.19','1.19.2'))
                profiles.extend([('1.18.2-forge','rubidium'),('1.18.2-forge-40.3.11','rubidium')])
                for profile,mod in profiles:
                    instance=folder/profile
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
                    (instance/'saves').rmdir()
                    options=instance/'config'/(mod+'-options.json')
                    options.touch()
                    self.assertEqual(seed(instance),0)
                    self.assertFalse(target.exists())
                    options.unlink()
                    target.parent.rmdir()
                    target.parent.symlink_to(folder, target_is_directory=True)
                    self.assertEqual(seed(instance),-1)
                    self.assertFalse((folder/target.name).exists())
            for profile in ('1.17-fabric','1.18-fabric','1.19.1-forge','1.21.1-fabric','1.20.1-fabric','1.21-fabric','1.18.1-forge','1.16.5-fabric'):
                other=folder/profile
                other.mkdir()
                self.assertEqual(seed(other),0)
                self.assertFalse((other/'config').exists())
