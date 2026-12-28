import tempfile
import unittest
from pathlib import Path
from zipfile import ZipFile

from check_native_libraries import missing_libraries


class CheckNativeLibrariesTest(unittest.TestCase):
    def check(self, names):
        with tempfile.TemporaryDirectory() as directory:
            with ZipFile(Path(directory) / 'windows.zip', 'w') as archive:
                for name in names:
                    archive.writestr(name, '')
            return missing_libraries('windows', directory)

    def test_accepts_complete_bundle(self):
        self.assertEqual(self.check(['vision_engine.dll', 'onnxruntime.dll']), [])

    def test_reports_missing_library(self):
        self.assertEqual(self.check(['old_vision_engine.dll', 'onnxruntime.dll']), ['vision_engine.dll'])


if __name__ == '__main__':
    unittest.main()
