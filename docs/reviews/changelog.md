# Changes in their own file, the release notes from it

- Repository: linicam/survivor-ui-reborn, pushed directly to `main` (base `e9ae1a0`), no PR.

## Request

Keep the list of changes out of the README: in the releases, or in a file of its own.

## Decision

Both: `CHANGELOG.md` (and `CHANGELOG.zh-CN.md`) is the source, kept in Git and reviewed with the code; each release's notes on GitHub are built from it by the tag's CI run. Writing the notes only on the releases page would keep them out of Git and out of review, and they would have to be typed by hand at each release.

## Change

- `CHANGELOG.md`, `CHANGELOG.zh-CN.md`: the v1.1.0 and v1.0.0 entries, moved from the READMEs unchanged (`## v<version>, <date>`).
- `README.md`, `README.zh-CN.md`: "Changes" is one line linking the changelog and the releases.
- `scripts/version.py`:
  - `notes v<version>` prints the version's entries from both changelogs, under "Changes" and "更新内容"; nothing when there are none.
  - `check --tag` fails for a release (PATCH 0) without an entry in both changelogs. A test build needs none.
- `.github/workflows/reborn.yml`: the release job writes `dist/notes.md` (how to install, then `version.py notes`) and the release takes it as `body_path`. The old fixed text pointed at `REBORN_COMPATIBILITY.md`; it now points at the README.
- `docs/RELEASING.md`: the step to add the entries, and where the notes come from.

## Validation

- `version.py notes v1.1.0` and `v1.0.0` print both languages' entries; `notes v1.0.1` prints nothing.
- `version.py check --tag v1.1.0` passes; `problems("v1.2.0")` reports the tag mismatch and both missing entries.
- The workflow's notes script, run locally for v1.1.0, prints the install text then both entries; the workflow parses as YAML.
- `validate_addon.py` passes. The tag path runs only on the next release; the v1.1.0 release's notes are as published.
