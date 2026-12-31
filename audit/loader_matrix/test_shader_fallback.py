import unittest

from third_party import FAILURE_WORDS


class PipelineLog(unittest.TestCase):
    def test_shader_failure_after_successful_pack_selection(self):
        for reason in (
            "Couldn't load NewWorldRenderingPipeline, falling back to vanilla shaders.",
            "Couldn't compile vertex program (<iris shaderpack shaders>, gbuffers_sky_basic)",
            "OpenGL debug message: id=2, source=SHADER COMPILER, type=ERROR",
            "Failed to create shader rendering pipeline, disabling shaders!",
            "ShaderCompileException: deferred.fsh",
        ):
            log = "Using shaderpack: miniature-shader-2.19.zip\n" + reason
            self.assertTrue(any(s in log.lower() for s in FAILURE_WORDS), reason)

    def test_no_failure_from_normal_selection_or_optional_fallback(self):
        log = "Using shaderpack: pack.zip\nSelecting fallback texture\nShader compilation log for test: warning"
        self.assertFalse(any(s in log.lower() for s in FAILURE_WORDS))
