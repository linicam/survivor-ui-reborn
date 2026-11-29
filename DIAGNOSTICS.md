# SurvivorUI Reborn Diagnostics

## Setup (once)

1. Install `SurvivorUI-Reborn.zip` into `Interface/AddOns/`.
2. Extract `SurvivorUI-Reborn-Diagnostics-Helper.zip` anywhere.
3. In game: `/sui reborn record auto on`
4. Run `Test-Diagnostics.bat` once (no gameplay needed). It uploads a
   synthetic session to `test/` in the private diagnostics
   repository and never touches `latest.json`.

## Normal use

1. Open AZ Reborn and play normally.
2. Complete one run and briefly start a second.
3. Exit the game completely.
4. Double-click `Upload-Diagnostics.bat`.
5. Ask Muse or ChatGPT to analyze the latest diagnostic session.

## Recording

Automatic recording starts a session at game start and finalizes it
on logout; a session left active by a crash or reload is marked
`interrupted` and remains uploadable. Manual commands:
`record start|stop|status|clear|mark <text>|auto on|auto off`.

Each session records the game's server build from the native `AZSHELLO`
handshake (`gameBuild`, `gameProto`) and the interface protocol
(`interfaceProto`). A session that starts before the handshake takes it when
it arrives. `gameBuild` is the first observed build and `gameBuilds` lists
every distinct build in arrival order. A later, different build sets
`gameBuildChanged`, and every handshake is also a `native_hello` event.
Sessions recorded before these fields existed have none of them, or only
`gameBuild` and `gameBuildChanged`.

Sessions live in the `SurvivorUIRebornDiagnostics` SavedVariables
database, bounded by event count and approximate serialized size;
low-priority events drop first and drops are counted per type.

### Segments and retention

A recording that reaches 90% of the 3,000-event or 2 MiB budget continues in
a new segment. Segments share a `captureId` and carry their `segment` number,
`seqBase` (the events recorded in earlier segments), `previous` (the earlier
segment's ID) and `captureStartedAt`. A capture has at most ten segments.
In the tenth segment, ordinary events stop at 90% of the budget, critical
events (card, tooltip, boss, phase and native observations) at 95%, and
terminal events (stop, run transition, revive, end and marks) can use the
rest. Drops set `truncated` and are counted in `dropped`.

The database keeps the ten newest sessions and segments together and
discards the oldest first, counting discards in `droppedSessions`. The addon
does not know which sessions were uploaded, so a long capture or a new
recording can discard the first segments of an earlier capture, uploaded or
not. Upload after each play session to keep complete captures. SavedVariables
are written only on logout or reload. A segment left active by a crash or
disconnect, if the client saved it, becomes `interrupted` at the next login;
earlier segments of that capture stay `completed`. Events after the last
save are lost.
Owner identifiers are replaced with stable session-local pseudonyms
(`player-1`, ...). Recording is off by default.
Native card payloads, spell descriptions, and manual marks can contain
free-form text. Review any data you choose to share.

### Historical Gear & Difficulty recordings

The legacy analyzer is suspended. The following fields describe existing
recordings from the pre-0.8.0 planner. General diagnostics still records
`native_gear` when it receives `AZSGEAR`.

`gear_analyzer` events distinguish the wire fields of `AZSZONE` from
the native parsed fields, the analyzer's normalized context, and
its map, tier, equipment, baseline and plan reason codes. Ordering
numbers show world entry, latest zone and armor observations, and which
armor event was associated. A late start also captures the current
snapshot and can make one documented read-only `sync` request if the
selection is unresolved and the recorder has missed the zone wire.
Direct reads of selected CVar candidates are diagnostic observations.
The analyzer does not use their values to resolve a map or tier.

Armor evidence consists of slot, rarity and star numbers from
`AZS_ARMOR` (`AZSARMOR`), with availability and association reported
separately. The existing `native_gear` event describes `AZS_GEAR`
(`AZSGEAR`), the run's jewelry feed. An empty jewelry event says
nothing about worn armor. The targeted event omits item and hero names,
icons, free-text payloads and unrelated native fields. Candidate
selection field names and numeric or known-map values are bounded.
Repeated equivalent evidence is deduplicated within the recording.

## Upload

The helper parses SavedVariables as data (never executes Lua),
verifies the destination repository is private, uploads
`sessions/<id>/` with the manifest last, verifies every remote file
hash, and updates `latest.json` only for the newest verified
session. Identical re-uploads create no commits; conflicting
contents for an existing session ID are refused.
New exports include per-event `dropped` counts in `metadata.json` when
available. Existing complete uploads keep their original manifests.

### Version provenance

Exports keep three kinds of version evidence apart:

| Evidence | Fields | Confidence |
| --- | --- | --- |
| Observed runtime build | `gameBuild` and `gameProto` for one build; `gameBuilds` and `gameBuildChanged` when the build changed | Runtime-reported by the game's handshake during the session |
| Installation manifest | `installation` with `provenance` `upload_time_manifest`: `version`, `serial`, `manifestModifiedAt` | Read from disk when the helper runs, which can be after a game update |
| Association | `installation.association` and `installation.associationBasis` | Derived. `manifest_mtime` means inferred from the manifest's modification time, which the launcher does not report and a copy or restore can change |

When a session observed more than one build, metadata has no `gameBuild`:
it lists `gameBuilds` (sessions recorded before that list fall back to their
`native_hello` events) and sets `gameBuildChanged`, and the association is
`multiple_builds`. No single build or serial is attributed to such a session.

The helper reads the launcher's `<game root>\.azs\installed.json`, where the
game root is the folder holding the SavedVariables path's `WTF` folder.
`association` is:

- `multiple_builds` when the handshake reported more than one build (basis `runtime_handshake`);
- `different_build` when the handshake names another version (basis `runtime_handshake`);
- `same_installation` when the manifest has not changed since the capture
  started (basis `runtime_handshake+manifest_mtime`, or `manifest_mtime`
  without a handshake build). A later segment is judged from
  `captureStartedAt`, and an older segment without it is never
  `same_installation`;
- `version_match` when the versions agree but the installation changed later (basis `runtime_handshake`);
- `unverified` otherwise (basis `none`).

Only `same_installation` ties the serial to the session, and it remains an
inference from the modification time. A missing, unreadable or malformed
manifest is reported as such and the upload continues. The helper never
writes the manifest. `summary.md` labels each line as runtime-reported, read
from the manifest at upload, or inferred.

### Re-uploads, repairs and local copies

An uploaded session's metadata is never rewritten: a re-upload is checked
by its events. Repairing a damaged remote copy keeps the uploaded metadata
and summary when the remote copy, or else the local export copy, still
matches the remote manifest. When the original metadata cannot be
recovered, the replacement records `installation.status`
`original_unavailable` with `reason` `missing`, `corrupted` or `not_listed`,
and the summary says so. The current installation is never written as the
original attribution. The session's own fields still come from the recording.

The local `export/<id>` folder mirrors the verified remote copy. A session
verified remotely after a game update gets the remote files, not a
regeneration with the current installation. A warm verification that finds
the local copy missing or changed downloads the verified files. It then
removes stray `events-*.json` files that replay would otherwise read. The
local verification index fingerprints only the session's own metadata and
events, so a game update or an in-game discard does not send verified
sessions back through a full remote check. With an intact local copy a warm
verification is one directory listing. The first run of a helper with this
fingerprint checks each kept session against the remote once, without
uploading it.

### Segment chains

A segment's metadata records `segmentChain` with `status`:

- `first`;
- `previous_retained` when the previous segment is in the same SavedVariables
  file with continuous `seqBase`;
- `previous_uploaded` when the game already discarded it but the remote
  repository has its manifest;
- `gap` with `reason` `previous_missing`, `offset_mismatch` or
  `link_missing`. The summary and the console then report the capture as
  incomplete.

The status is recorded at the first upload and links only to the immediate
predecessor; follow the links to check a whole capture. The console also
reports `droppedSessions`.

## Replay

```sh
python3 scripts/replay_session.py <session-dir> fixture.lua
lua tests/replay_runner.lua fixture.lua
```

Replay validates the manifest and hashes first, then feeds recorded
raw payloads through production logic with a simulated clock.
Recorded output is evidence, not ground truth; native rendering and
protected actions cannot be replayed.

## Known limitations

- Curses taken before a `/reload` cannot be reconstructed (no
  banner history in the retell list).
- Ability upgrade effects are only as complete as the native
  tooltip data the client exposes.
- Windows behavior is validated by the self-test on the user's
  machine; CI validates Lua, packaging, and synthetic replay.
