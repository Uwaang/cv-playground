"""Parse release tags to stable Android versionName/versionCode.

Tag vM.m.p -> versionCode M*10,000,000 + m*10,000 + p.
This keeps v1.0.0 at the template's previous code 10,000,000.
"""

import argparse
import re
from pathlib import Path


def parse_release_tag(tag: str) -> tuple[str, int]:
    match = re.fullmatch(r"v([1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)", tag)
    if match is None:
        raise ValueError("Use a plain stable tag vMAJOR.MINOR.PATCH, such as v1.0.1")
    major, minor, patch = map(int, match.groups())
    if minor >= 1000 or patch >= 10000:
        raise ValueError("MINOR must be < 1000 and PATCH must be < 10000")
    version_code = major * 10_000_000 + minor * 10_000 + patch
    if version_code > 2_100_000_000:
        raise ValueError("Android versionCode exceeds supported limit")
    return f"{major}.{minor}.{patch}", version_code


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("tag", help="GitHub tag of the form v1.0.1")
    parser.add_argument("--github-output", type=Path)
    args = parser.parse_args()
    version_name, version_code = parse_release_tag(args.tag)
    print(f"Android version: {version_name}+{version_code}")
    if args.github_output:
        with args.github_output.open("a", encoding="utf-8") as file:
            file.write(f"name={version_name}\ncode={version_code}\n")


if __name__ == "__main__":
    main()
