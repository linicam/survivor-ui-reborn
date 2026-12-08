# Survivor UI Reborn's own versions

- Repository: linicam/survivor-ui-reborn, pushed directly to `main` (base `8901344`), no PR.
- Implementation: `cb6e98d`. The release process is in [docs/RELEASING.md](../RELEASING.md).

## Request

The user asked for version management and for releases of specific addon packages. They want the fork listed in the game's addon store as an addon of its own, stating that it cannot be installed with another Survivor UI because the folders share names.

They chose the numbering:
- versions start at 1.0.0;
- a test build raises the third number;
- a release raises the first or the second.

They also chose to show the fork's name, both authors and the fork's website.

## Findings

- The game's AddOns window installs third-party addons from the index [Syiana/azs-addons](https://github.com/Syiana/azs-addons).
  - Once a day, its pin workflow takes the newest non-draft, non-prerelease GitHub release whose asset matches an entry.
  - It checks the zip's structure, then pins the zip by size and SHA-256.
  - A maintainer merges the pin, and the game's maintainers sign the index.
- The index already lists `survivor-ui` (`morderous/survivor-ui`, pinned at v3.0.68, "untested" on Reborn) with the folders `SurvivorUI` and `SurvivorPlates`.
- The index's `tools/pin.py`, `check_set`, refuses a folder that belongs to two entries. A second entry with the same folders therefore fails the index's check, whatever its description says. This was read from the source; the script was not run.
- The game turns its own interface off only for an addon folder named `SurvivorUI` (`AzerothSurvivorsUI/Core/Conflicts.lua`, 0.8.14, `GetAddOnInfo("SurvivorUI")`). Renaming the folders would lose that, as well as each player's settings file.
- Before this change, the fork's `.toc` files still said Survivor UI 3.0.68, author morderous, and gave the original's website. Diagnostic sessions recorded the fixed string "3.0.68". The repository had no tags or releases.

## Change

- Both `.toc` files now read:
  - `## Title: Survivor UI Reborn` and `Survivor Plates Reborn`;
  - `## Author: morderous, linicam`;
  - `## X-Website: https://github.com/linicam/survivor-ui-reborn`;
  - `## Version: 1.0.0`.
- New `scripts/version.py`:
  - prints the version;
  - `bump patch|minor|major|X.Y.Z` writes it to both `.toc` files and keeps their CRLF line endings;
  - `check [--tag vX.Y.Z]` fails when the versions differ, are not MAJOR.MINOR.PATCH, or do not match the tag.
- `scripts/validate_addon.py` checks the same rules, in the tree and in the ZIP.
- `.github/workflows/reborn.yml`, on a `v*` tag:
  - checks the tag against the `.toc` version;
  - names the assets `SurvivorUI-Reborn-v<version>.zip` and `SurvivorUI-Reborn-Diagnostics-Helper-v<version>.zip`;
  - titles the release "Survivor UI Reborn v<version>";
  - marks a version whose PATCH is not 0 as a prerelease, which the index never pins.
  - The helper's asset name does not match `SurvivorUI-Reborn-v*.zip`.
- `SurvivorUI/RebornDiagnostics.lua`: a session's `addonVersion` comes from the `.toc` (`GetAddOnMetadata`).
- `README.md` and `README.zh-CN.md` state:
  - the new name and the numbering;
  - that it cannot be installed with another Survivor UI;
  - a v1.0.0 entry under "Changes".
- `docs/RELEASING.md` covers:
  - the steps to publish a version;
  - the index's rules for the zip;
  - why a separate entry fails;
  - the fields for the existing entry, should the index's maintainers and the original author agree.

## `SurvivorUI.toc` line endings

- The stored `SurvivorUI/SurvivorUI.toc` has mixed line endings: 71 CRLF lines and 2 LF lines. This is the known line-ending artifact.
- `cb6e98d` stages only its four changed lines, with `git update-index --cacheinfo` on an edited copy of the stored blob.
- A checkout therefore still shows the file as modified until the stored copy is normalized once.

## Validation

- `python3 scripts/version.py check` and `check --tag v1.0.0` pass; `check --tag v3.0.68` fails as expected (before the bump).
- `python3 scripts/validate_addon.py` passes, in the tree and on the built ZIP, which reads version 1.0.0 in both `.toc` files.
- All CI mocked suites and replay fixtures pass. `test_hud_layout` (Lua 5.1) passes 142629 checks, and `test_reborn_diagnostics` passes 299.
- CI on `main` passed. The tag path (tag check, asset names, prerelease flag) runs only on a tag and has not run yet.

## Pending

- Tagging `v1.0.0` and publishing the release need the user's approval.
- The index entry needs the index's maintainers, and the original author, to agree to point `survivor-ui` at this fork or to replace it.
