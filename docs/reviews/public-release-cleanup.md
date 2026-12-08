# Releases with the addons only; the original's launcher and images removed

- Repository: linicam/survivor-ui-reborn, pushed directly to `main` (base `aa556bb`), no PR.

## Request

Before the project is shared: keep the diagnostics helper out of the public releases, and remove what is left of the original project that this one does not use.

## Change

- Releases carry `SurvivorUI-Reborn-v<version>.zip` only. The diagnostics helper uploads only to the private diagnostics repository, so a player cannot use it; it stays in each CI run's `SurvivorUI-Reborn` artifact. `.github/workflows/reborn.yml` no longer renames or attaches it.
- `README.md`, `README.zh-CN.md`: Diagnostics points players at the issues, and mentions recording for testing.
- `DIAGNOSTICS.md`, `tools/diagnostics-helper/README.md`: where the helper comes from, and the request for an analysis without naming an assistant.
- `docs/RELEASING.md`: the release's single asset.
- Removed:
  - `installer/`, the original's Windows launcher. Its source fetches its lists from `morderous/survivor-ui`, not this repository, and it was never built or published here.
  - `docs/screenshot.jpg`, `docs/screenshot-collection.jpg`, `docs/banner.png`, `docs/logo.png`, the original's images, referenced by nothing since the README rewrite.
  - The `.gitignore` entry for the launcher's build, the launcher from `validate_addon.py`'s list of folders a ZIP must not hold, and from the ZIP layout note in `REBORN_COMPATIBILITY.md`.
- The addons themselves are unchanged.

## Validation

- `validate_addon.py` on the tree and on the built ZIP, `test_reborn_compat.lua` (348 passed); the workflow parses as YAML.
- No file outside `docs/reviews` and `docs/research` refers to the launcher or the removed images.
- The release job runs on the next tag. v1.1.0's release keeps its two assets: published files are not replaced (`docs/RELEASING.md`).
