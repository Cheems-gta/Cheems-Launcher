"""Offline tests with synthetic metadata; no client executable is downloaded."""
import json
import unittest

if __package__:
    from . import shaders
else:
    import shaders


class ShaderEvidence(unittest.TestCase):
    def setUp(self):
        self.file = {
            "filename": "test.jar", "size": 1, "hashes": {"sha512": "a" * 128},
            "url": "https://cdn.modrinth.com/data/YL57xq9U/versions/12345678/test.jar",
        }
        self.version = {
            "id": "12345678", "project_id": "YL57xq9U", "status": "listed",
            "version_type": "release", "version_number": "test", "date_published": "2000-01-01",
            "game_versions": ["1.18"], "loaders": ["fabric"], "files": [self.file],
            "dependencies": [{"project_id": "AANobbMI", "version_id": "example1",
                              "dependency_type": "required"}],
        }
        self.rows = [{"mc": mc, "loader": "Iris"} for mc in ("1.18", "1.18.1")]

    def collect(self):
        return shaders.collect(self.rows, lambda url: json.dumps([self.version]).encode())

    def test_exact_game_and_dependencies(self):
        matches = self.collect()
        self.assertEqual(set(matches), {("1.18", "Iris")})
        record, = matches["1.18", "Iris"]
        self.assertEqual(record["platform"], "fabric")
        self.assertEqual(record["dependencies"], ["Sodium@example1"])
        self.version["project_id"] = "GchcoXML"
        self.assertFalse(self.collect())

    def test_require_listed_release_and_real_file(self):
        self.version["status"] = "draft"
        self.assertFalse(self.collect())
        self.version["status"] = "listed"
        self.file["url"] = "https://example.invalid/data/YL57xq9U/versions/12345678/test.jar"
        self.assertFalse(self.collect())
        self.assertFalse(shaders.collect(self.rows, lambda _: b"not valid json"))

    def test_optifine_requires_shader_evidence_for_the_same_game(self):
        rows = [{"mc": "1.8", "loader": "OptiFine"}, {"mc": "1.8", "loader": "ShadersMod"}]
        catalog = b"""<a href='changelog?f=OptiFine_1.8.0_HD_U_I7.jar'>Changelog</a>"""
        log = b"OptiFine 1.8.0_HD_U_I7\n - internal changes\nOptiFine 1.8.8_HD_U_F2\n - integrated support for shaders\n"
        def check(url):
            return catalog if url == shaders.OPTIFINE else log
        self.assertFalse(shaders.collect(rows, check))
        log = b"OptiFine 1.8.0_HD_U_I7\n - fixed shader packs\n"
        self.assertEqual(set(shaders.collect(rows, check)), {("1.8", "OptiFine")})

    def test_missing_or_replaced_pin_invalidates_refresh(self):
        pin = {"id": "12345678", "project_id": "YL57xq9U", "file": self.file}
        recipes = {"1.18-fabric": [pin]}
        data = json.dumps([self.version]).encode()
        snapshot = shaders.recipe_snapshot(recipes, lambda _: data)
        self.assertEqual(snapshot["12345678"]["loaders"], ["fabric"])
        with self.assertRaises(ValueError):
            shaders.recipe_snapshot(recipes, lambda _: b"[]")
        self.file["size"] += 1
        with self.assertRaises(ValueError):
            shaders.recipe_snapshot(recipes, lambda _: data)


if __name__ == "__main__":
    unittest.main()
