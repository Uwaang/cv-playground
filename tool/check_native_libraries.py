"""Fail when a built app does not contain its native vision libraries."""

import sys
import tarfile
from pathlib import Path
from zipfile import ZipFile

ANDROID_ABIS = ('armeabi-v7a', 'arm64-v8a', 'x86_64')
EXPECTED = {
    'linux': ('linux.tar.gz', ['lib/libvision_engine.so', 'lib/libonnxruntime.so']),
    'windows': ('windows.zip', ['vision_engine.dll', 'onnxruntime.dll']),
    'macos': (
        'macos.tar.gz',
        ['vision_engine.framework/vision_engine', 'onnxruntime.framework/onnxruntime'],
    ),
    # ONNX Runtime is not bundled on iOS yet.
    'ios': ('ios-unsigned.tar.gz', ['vision_engine.framework/vision_engine']),
    'android': (
        'app-production-profile.apk',
        [f'lib/{abi}/lib{name}.so' for abi in ANDROID_ABIS for name in ('vision_engine', 'onnxruntime')],
    ),
}


def missing_libraries(target, directory):
    file_name, expected = EXPECTED[target]
    path = Path(directory) / file_name
    if file_name.endswith('.tar.gz'):
        with tarfile.open(path) as archive:
            names = archive.getnames()
    else:
        with ZipFile(path) as archive:
            names = archive.namelist()
    return [library for library in expected if not any(('/' + name).endswith('/' + library) for name in names)]


if __name__ == '__main__':
    target_name = sys.argv[1]
    if target_name in EXPECTED:
        missing = missing_libraries(target_name, 'ci-artifacts')
        if missing:
            sys.exit(f'{target_name} build lacks native libraries: {", ".join(missing)}')
        print(f'{target_name} build contains its native libraries')
