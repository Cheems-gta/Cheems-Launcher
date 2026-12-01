import unittest
from verify_app_links import statement, matches, PACKAGE, RELATION


class AppLinksTests(unittest.TestCase):
    def test_expected_and_unrelated(self):
        doc = statement(b"synthetic public certificate")
        expected = doc[0]["target"]["sha256_cert_fingerprints"][0]
        self.assertRegex(expected, r"^(?:[0-9A-F]{2}:){31}[0-9A-F]{2}$")
        self.assertTrue(matches(doc, expected))
        self.assertFalse(matches(statement(b"other"), expected))
        doc[0]["target"]["package_name"] = "other"
        self.assertFalse(matches(doc, expected))

    def test_malformed(self):
        for doc in ({}, [None], [{"target": []}], [{"relation": RELATION, "target": {}}]):
            self.assertFalse(matches(doc, "00"))


if __name__ == "__main__":
    unittest.main()
