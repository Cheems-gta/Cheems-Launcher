import unittest
from markers import argument_counts


class Markers(unittest.TestCase):
    def test_count_only(self):
        marker = "CheemsHMCL upstream game arguments=26"
        self.assertEqual(argument_counts([
            marker, "D/FCL Debug( 1122): " + marker,
            marker + " --accessToken SECRET", "user: " + marker + "0 secret",
            marker + "1234567", "game arguments=26", "CheemsHMCL upstream game arguments=0",
        ]), [marker])


if __name__ == "__main__":
    unittest.main()
