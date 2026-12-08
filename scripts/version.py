#!/usr/bin/env python3
"""The addons' version: MAJOR.MINOR.PATCH, the same in every .toc.

Usage:
    python3 scripts/version.py                 print it
    python3 scripts/version.py bump patch      a test build: 1.0.0 -> 1.0.1
    python3 scripts/version.py bump minor      a release: 1.0.3 -> 1.1.0
    python3 scripts/version.py bump major      a release: 1.4.2 -> 2.0.0
    python3 scripts/version.py bump 1.2.0      an exact version
    python3 scripts/version.py check [--tag v1.2.0]

A version whose PATCH is 0 is a release; any other is a test build, which
the release workflow publishes as a GitHub prerelease, so the game's addon
index (Syiana/azs-addons) never pins it. See docs/RELEASING.md.
"""
import argparse
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TOCS = [ROOT / "SurvivorUI" / "SurvivorUI.toc", ROOT / "SurvivorPlates" / "SurvivorPlates.toc"]
# The .toc files are CRLF (.gitattributes): read and written as they are.
LINE = re.compile(r"^(## Version:[ \t]*)([^\r\n]*?)([ \t]*\r?)$", re.MULTILINE)
SEMVER = re.compile(r"^(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)$")


def read(path):
    with open(path, encoding="utf-8", newline="") as handle:
        return handle.read()


def versions():
    found = {}
    for toc in TOCS:
        match = LINE.search(read(toc))
        found[toc.relative_to(ROOT).as_posix()] = match.group(2) if match else None
    return found


def problems(tag=None):
    found = versions()
    errors = [f"{toc}: no '## Version:' line" for toc, value in found.items() if value is None]
    values = {value for value in found.values() if value is not None}
    if len(values) > 1:
        errors.append("the .toc versions differ: " + ", ".join(f"{toc} {value}" for toc, value in found.items()))
    for value in values:
        if not SEMVER.match(value):
            errors.append(f"version {value!r} is not MAJOR.MINOR.PATCH")
    if tag is not None and values and tag != "v" + next(iter(values)):
        errors.append(f"tag {tag!r} does not match the .toc version {next(iter(values))!r}")
    return errors


def current():
    errors = problems()
    if errors:
        sys.exit("FAIL: " + "; ".join(errors))
    return next(iter(versions().values()))


def bumped(version, part):
    if SEMVER.match(part):
        return part
    major, minor, patch = (int(n) for n in version.split("."))
    if part == "major":
        return f"{major + 1}.0.0"
    if part == "minor":
        return f"{major}.{minor + 1}.0"
    if part == "patch":
        return f"{major}.{minor}.{patch + 1}"
    sys.exit(f"FAIL: {part!r} is not patch, minor, major or MAJOR.MINOR.PATCH")


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = parser.add_subparsers(dest="command")
    bump = sub.add_parser("bump")
    bump.add_argument("part")
    check = sub.add_parser("check")
    check.add_argument("--tag")
    args = parser.parse_args()

    if args.command == "check":
        errors = problems(args.tag)
        for error in errors:
            print(f"FAIL: {error}")
        if not errors:
            print(f"version {current()} OK")
        return 1 if errors else 0
    if args.command == "bump":
        old = current()
        new = bumped(old, args.part)
        for toc in TOCS:
            text = LINE.sub(lambda match: match.group(1) + new + match.group(3), read(toc), count=1)
            with open(toc, "w", encoding="utf-8", newline="") as handle:
                handle.write(text)
        kind = "release" if new.split(".")[2] == "0" else "test build (prerelease)"
        print(f"{old} -> {new}, a {kind}")
        return 0
    print(current())
    return 0


if __name__ == "__main__":
    sys.exit(main())
