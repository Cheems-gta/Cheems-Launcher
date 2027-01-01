import json
import unittest
from device_evidence import inspect

class Rendering(unittest.TestCase):
    def test_no_hardware_inference(self):
        for signature in ("softpipe","llvmpipe","Android Emulator (SwiftShader)",
                          "Adreno using Lavapipe"):
            line=f"[01:02:03] [Render thread/INFO]: OpenGL Renderer: {signature}"
            self.assertEqual(inspect(line, False)["backend"], "software")
        self.assertEqual(inspect("Env: DRIVER_GPU=adreno",False)["backend"],"unconfirmed")
        self.assertEqual(inspect("[01:02:03] [Render thread/INFO]: [CHAT] OpenGL Renderer: Mali",False)["backend"],"unconfirmed")

    def test_renderer_is_not_acceptance(self):
        line="[01:02:03] [Render thread/INFO]: OpenGL Renderer: Adreno (TM) 750"
        self.assertEqual(inspect(line, True)["backend"],"emulator")
        report=inspect(line, False)
        self.assertEqual(report["backend"],"mobile-hardware-reported")
        self.assertTrue(report["needs_visual_review"])
        self.assertFalse(report["joined"])

    def test_redaction(self):
        sample=("[01:02:03] [Render thread/INFO]: OpenGL Renderer: Mali PrivateValue\n"
                "[01:02:03] [Server thread/INFO]: PrivateValue joined the game\n"
                "CheemsHMCL resolved upstream=62858009 java=21 libraries=97 components=1")
        report=inspect(sample,False)
        self.assertTrue(report["upstream_core"] and report["joined"])
        self.assertNotIn("PrivateValue",json.dumps(report))

if __name__=="__main__":
    unittest.main()
