import unittest

from android_release_version import parse_release_tag


class AndroidReleaseVersionTest(unittest.TestCase):
    def test_versions_increase_for_obtainium_updates(self):
        releases = ["v1.0.0", "v1.0.1", "v1.1.0", "v2.0.0"]
        codes = [parse_release_tag(tag)[1] for tag in releases]
        self.assertEqual(codes[0], 10_000_000)
        self.assertEqual(codes, sorted(codes))
        self.assertEqual(len(set(codes)), len(codes))
        self.assertEqual(parse_release_tag("v1.0.1"), ("1.0.1", 10_000_001))

    def test_nonstable_or_ambiguous_tags_rejected(self):
        for tag in ["1.0.0", "v1.0", "v01.0.0", "v1.0.0-beta", "v1.1000.0",
                    "v1.0.10000", "v999.0.0"]:
            with self.subTest(tag=tag):
                with self.assertRaises(ValueError):
                    parse_release_tag(tag)


if __name__ == "__main__":
    unittest.main()
