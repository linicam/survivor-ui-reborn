# Released again as v1.0.0

- Repository: linicam/survivor-ui-reborn, pushed directly to `main` (base `32c2c77`), no PR.

## Request

Before the project is shared, delete the existing releases and publish the current addons as v1.0.0.

## Decision and its cost

The user chose this over keeping v1.1.0 as the first public release, knowing it breaks the rule that a version names one set of bytes (`docs/RELEASING.md`):

- The deleted v1.0.0 (tagged on an earlier commit) and v1.1.0 packages, and any copies already downloaded for testing, share version numbers with this release.
- Diagnostic sessions in the private repository recorded `addonVersion` 1.0.0 or 1.1.0 from those builds; their dates and commit references tell them apart from this release.

Nothing had been shared publicly, so no player has either package.

## Change

- Both `.toc` files: 1.1.0 back to 1.0.0 (`scripts/version.py bump 1.0.0`).
- `CHANGELOG.md`, `CHANGELOG.zh-CN.md`: the two entries merged into one v1.0.0 entry, the first release forked from Survivor UI v3.0.68.
- The GitHub releases v1.0.0 and v1.1.0 and their tags are deleted; v1.0.0 is tagged on this commit and published by the tag's CI run.
- The addons' code is unchanged since the deleted v1.1.0.

## Validation

- `version.py check --tag v1.0.0` passes, and `version.py notes v1.0.0` prints both languages' entry.
- `validate_addon.py`, `test_reborn_compat.lua`, and CI on `main` before the tag.
