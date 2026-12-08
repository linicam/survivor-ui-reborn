# Releasing Survivor UI Reborn

## Versions

The addons share one version, `MAJOR.MINOR.PATCH`, in `SurvivorUI/SurvivorUI.toc` and `SurvivorPlates/SurvivorPlates.toc` (`## Version:`). It shows in the game's addon list, in the options window's title, and in diagnostic sessions (`addonVersion`).

| Change | Example | What it is |
|---|---|---|
| PATCH | 1.0.0 → 1.0.1 | A test build: a GitHub prerelease, never offered in the game |
| MINOR | 1.0.3 → 1.1.0 | A release |
| MAJOR | 1.4.2 → 2.0.0 | A release with a large or incompatible change |

A version whose PATCH is 0 is a release; any other is a test build.

`python3 scripts/validate_addon.py` fails when the two `.toc` versions differ or are not `MAJOR.MINOR.PATCH`, so CI fails too.

## Publishing a version

1. Raise the version on `main`:

   ```sh
   python3 scripts/version.py bump patch     # a test build
   python3 scripts/version.py bump minor     # a release
   python3 scripts/version.py bump major     # a release
   python3 scripts/version.py bump 1.2.0     # an exact version
   ```

   For a release, add its entry at the top of "Changes" in `README.md`.
2. Commit, push, and wait for CI on `main`.
3. Tag that commit `v<version>` and push the tag:

   ```sh
   git tag v1.1.0 <commit>
   git push origin v1.1.0
   ```

4. The tag's CI run builds the addons again. It first checks that the tag matches the `.toc` version (`scripts/version.py check --tag`), then creates the GitHub release "Survivor UI Reborn v<version>" with two assets:
   - `SurvivorUI-Reborn-v<version>.zip`, the addons;
   - `SurvivorUI-Reborn-Diagnostics-Helper-v<version>.zip`, the diagnostics helper.

   A test build's release is marked as a prerelease.

A published release's files are never replaced. The game's addon index pins each zip by size and SHA-256 and refuses changed bytes. To fix a release, publish a new version.

The `.toc` files are CRLF (`.gitattributes`), and `scripts/version.py` keeps their line endings in the working tree.
- `SurvivorUI/SurvivorUI.toc` is stored in Git with mixed line endings: 71 CRLF lines and 2 LF lines.
- Staging the file therefore normalizes it, and the commit rewrites every line.
- Until the stored copy is normalized once, `v1.0.0` staged only the changed lines, with `git update-index --cacheinfo` on an edited copy of the stored blob.

## The game's addon index

The game's AddOns window offers third-party addons from [Syiana/azs-addons](https://github.com/Syiana/azs-addons). An entry there names a repository. Once a day, that repository's pin workflow finds the newest release whose asset matches the entry. A draft or a prerelease is skipped. The workflow checks the zip and opens a pull request. A maintainer merges it, and the game's maintainers sign the index.

The index already lists `survivor-ui`, the original Survivor UI (`morderous/survivor-ui`), with the folders `SurvivorUI` and `SurvivorPlates`. The index refuses a folder that belongs to two entries (`tools/pin.py`, `check_set`: "folder … belongs to two addons"). A separate entry for Survivor UI Reborn with the same folders therefore fails the index's own check.

The way in is the existing entry. Ask the index's maintainers, and the original author, to point `survivor-ui` at this repository for Reborn, or to replace it with an entry for this fork. The index's maintainers ask an addon's author before listing it. Its fields would be:

```toml
name = "Survivor UI Reborn"
author = "morderous, linicam"
repo = "linicam/survivor-ui-reborn"
description = "Survivor UI for Azeroth Survivors Reborn: run tracker, build list, damage meter, boss bars, guardians and nameplates. Replaces the original Survivor UI: both use the folders SurvivorUI and SurvivorPlates."
category = "Unit Frames"
license = "GPL-3.0"
folders = ["SurvivorUI", "SurvivorPlates"]

[source]
type = "release"
asset = "SurvivorUI-Reborn-v*.zip"
```

Renaming the folders would avoid the clash but costs more than it saves:
- The game turns its own interface off only for a folder named `SurvivorUI` (`AzerothSurvivorsUI/Core/Conflicts.lua`).
- Each player's settings live in a SavedVariables file named after the folder.
- The art paths (`Interface\AddOns\SurvivorUI\…`) and the diagnostics helper name the folder too.

The index's rules for the zip, all of which `scripts/package.sh` and `scripts/validate_addon.py` already meet:
- At the top: only the entry's folders, each with its own `.toc`, and optionally `LICENSE`.
- `## Interface` is 11200.
- No program file.
- At most 5,000 entries, 256 MiB unpacked and a 64 MiB zip.
- Exactly one release asset matches `source.asset`. The diagnostics helper's name does not match it.

