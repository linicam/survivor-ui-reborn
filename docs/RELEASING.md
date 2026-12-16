# Releasing Survivor UI Reborn

## Versions

The addons share one version, `MAJOR.MINOR.PATCH`, in `SurvivorUI/SurvivorUI.toc` and `SurvivorPlates/SurvivorPlates.toc` (`## Version:`). It shows in the game's addon list, in the options window's title, and in diagnostic sessions (`addonVersion`).

| Change | Example | What it is |
|---|---|---|
| PATCH | 1.0.0 → 1.0.1 | A test build: a GitHub prerelease |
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

   For a release, add its entry at the top of `CHANGELOG.md` and `CHANGELOG.zh-CN.md` (`## v<version>, <date>`). The tag's check fails without them.

   Every version's entry, a test build's too, opens with the Azeroth Survivors Reborn version it was built and checked against, so its release notes carry it:

   ```markdown
   For Azeroth Survivors Reborn 0.8.21.
   ```

   ```markdown
   适用于 Azeroth Survivors Reborn 0.8.21。
   ```

   Take the live version from the game's update manifest (`version` in <https://dl.azreborn.com/update/manifest.json>) when publishing. If it is newer than the version the changes were checked against, check them against it first, or name the older one.
2. Commit, push, and wait for CI on `main`.
3. Tag that commit `v<version>` and push the tag:

   ```sh
   git tag v1.1.0 <commit>
   git push origin v1.1.0
   ```

4. The tag's CI run builds the addons again. It first checks that the tag matches the `.toc` version (`scripts/version.py check --tag`), then creates the GitHub release "Survivor UI Reborn v<version>" with `SurvivorUI-Reborn-v<version>.zip`, the addons. The diagnostics helper is only in the run's `SurvivorUI-Reborn` artifact: it uploads to the private diagnostics repository, which players cannot reach.

   The release's notes are how to install it, then its entries in both changelogs (`scripts/version.py notes v<version>`). A test build's release is marked as a prerelease; its notes have its changelog entries only if it has any.

A published release's files are never replaced: a version names one set of bytes. To fix a release, publish a new version.

The `.toc` files are CRLF in a checkout and LF in Git (`.gitattributes`). `scripts/version.py` keeps their line endings.

## The game's addon index

The addons are not listed in the game's addon index ([Syiana/azs-addons](https://github.com/Syiana/azs-addons)). That index already lists the original Survivor UI with the folders `SurvivorUI` and `SurvivorPlates`, and its check refuses a folder that belongs to two entries (`tools/pin.py`, `check_set`). Players install a release's ZIP by hand.
