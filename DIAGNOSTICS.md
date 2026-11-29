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
`record start|stop|status|clear|mark <text>|auto on|auto off|combat on|combat off`.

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

### Combat and growth calibration

These observations collect inputs for cooldown, haste, extra-cast, duration,
coverage, Luck and experience models. Each one is recorded when a native line
arrives and its value changed. The recorder sends no request and polls
nothing, except the opt-in combat text drain on the existing 2-second
observation tick. Every event carries the usual `seq`, `t` (seconds since the
session started on the client clock) and `run`. The new events add `runTime`
(the run clock, `AZS_GetRunTime()` or the line's own `t`, in seconds, rounded
to 0.1) and `phase` (`AZS_RUN.ph`: `paused` and `choosing` stop the run
clock). A run change resets every comparison, so the first observation in a
run has no previous values. The new events have ordinary priority: in the
tenth segment they stop at 90% of the budget, before critical and terminal
events.

| Event | Trigger | Fields | Units and source |
| --- | --- | --- | --- |
| `native_stats` | `AZSSTATS` when a listed field changes | `stats`: `dmg`, `buff`, `crit`, `critd`, `cdr`, `echo`, `double`, `area`, `tgt`, `luck`, `xp`; `previous` (prior value of each changed field, `false` when it was absent); `level` | Whole percent from `AZS_RUNSTATS`, except `tgt` (extra targets, a count). Values are as the server sends them, already held to the caps. `xp` is the experience gain bonus |
| `card_caps` | `AZSCAPS` (new) or `AZSCARDS`, when the caps change | `caps` (`cdr`, `crit`, `red`, `echo`, `haste`), `previous`, `trigger` (`AZSCAPS` or `AZSCARDS`) | Whole percent from `AZS_CAPS`. `haste` is the most a haste buff takes off a cooldown |
| `level_up` | `AZSRUN` when `lvl` rises within one run | `from`, `to`, `runTime` (the line's `t`), `xp`, `xpn`, `stored` (`sl`), `endless`, `xpGain` (`AZS_RUNSTATS.xp`), `before` (`runTime`, `xp`, `xpn`, `stored` of the previous `AZSRUN` line) | Experience points from `AZS_RUN`. The level-up happened between `before.runTime` and `runTime`. `before.xpn` is the requirement of the level just completed |
| `native_end` | `AZSEND` (existing) | adds `level` and `txp` | `AZS_END.lvl`, `AZS_END.txp` (total experience) |
| `effect_edge` | `AZSBUFFS`, `AZSPLAYERBUFFS`, `AZSSPELLS`, `AZSTIMERS` when an edge occurs | `source`, `edges` (at most 16), each with `edge` and the row's key | See below |
| `summon_state` | `AZSPETS` or `AZSTOTEMS` when a group count or a totem count or cap changes | `total`, `groups` (`key`, `kind`, `count`, `permanent`, `temporary`, `remaining`), `totems` (`key`, `spell`, `count`, `cap`, `duration`, `remaining`) | `AZS_GetSummonGroups()` and `AZS_GetTotems()`; at most 16 rows each; seconds. Names, icons and unit IDs are omitted. A refresh without a count change is not recorded |
| `combat_window` | Opt-in; see below | | `AZS_GetCombatTextEvents` |
| `combat_log_census` | Opt-in with combat text: once per run, 60 s after its first playing `AZSRUN` line | `seconds`, `total`, `counts` (subevent name → count, at most 32 names), `other` | `COMBAT_LOG_EVENT_UNFILTERED` events whose source is the hero's GUID or carries the "mine" affiliation flag; counts only, no payload. Settles whether `SPELL_AURA_*` and `SPELL_CAST_SUCCESS` reach the client |

`effect_edge` rows:

- `AZS_BUFFS` (keyed by `spell`) and `AZS_PLAYER_BUFFS` (keyed by `key`):
  `present` for each buff in the first packet of a run, then `start`,
  `refresh` (the expiry on the run clock moved later by more than 1.5 s),
  `stacks` (with `priorStacks`) and `end` (with `expected`, the remaining
  seconds the last packet implied; near zero means natural expiry). `left`
  is the remaining seconds; player buffs also carry the native `duration`.
- `AZS_SPELLS` (keyed by `spell`, with `key`) and `AZS_TIMERS` (keyed by
  `name`, with `kind`): `cooldown` when a cooldown of at least 10 s
  restarts. `cd` and `cdmax` are seconds left and the effective cooldown,
  `cast` the estimated start on the run clock (`expiry - cdmax`) and
  `sinceLast` the interval since the previous estimated start.
- Metamorphosis (47241) and Demonic Empowerment (47193) cooldown edges, and
  their `AZS_BUFFS` edges other than `present`, carry `auras`: the client's
  `UnitAura` rows for those two spells on the player and the pet (`unit`,
  `spell`, `stacks`, `duration`, `left` in seconds), at most 8. An empty list
  means no client aura. This settles whether Demonic Empowerment, which never
  appears in `AZSBUFFS`, exists as a client aura.
- `AZS_DEBUFFS` (opt-in with combat text): the hero's spells on bosses and
  lair guardians, keyed `unit:spell` with a session-local unit number, with
  the same `present`, `start`, `refresh`, `stacks` and `end` edges. Unit IDs
  and names are not kept. This settles reapplication, refresh and Agony's
  stacks on single targets.

Already recorded, and unchanged: `damage_context` (the damage forecast's
`dmg`, `buff`, `crit`, `critd`, crit cap and buff signatures), `abilities_update`
(the effective `cdmax` and description of each ability whenever a `cdmax` or
text changes), `native_spell_tip` (each changed native description, the
source for duration and attack-interval text), `progression_choice` (each
affix's before and after amounts, including cooldown affixes), `rank_change`,
`card_offer` (`dmg`, `buff`, `crit`, `critd`), `buff_observation` and
`boss_transition` (the full `AZS_RUN`, with `xp` and `xpn`, at each boss
transition). The native game exposes no source for an experience gain, so
none is recorded. `AZS_RUNSTATS` has no haste stat; haste shows only as
the cap, haste buffs in `effect_edge` and changes in `cdmax`.

#### Combat damage summaries (opt-in)

`/sui reborn record combat on|off` toggles the preference, which persists and
is off by default. `record status` shows it as `combat=`. `session_start`
carries `combatText`, and a toggle during a recording is a `capture_note`.

When it is on, the recorder reads the native combat text ring with its own
cursor (four pages of 128 at most per 2-second tick; the ring keeps 512 hits
for 3 s). The native reader only copies from its ring, so other addons'
cursors are unaffected. Damage hits are kept in a local ring of 512 recent
hits by run second; heals are ignored. A level-up pick, a `rank_change` or an
`effect_edge` other than `present` opens a window when none is open and the
previous window opened at least 20 run seconds earlier. Later edges are
counted as `suppressed`, or listed in `triggers` (at most 8, as
`trigger@offset#seq`) when they fall inside an open window. The window closes
8 run seconds after the edge and records one `combat_window`:

- `trigger`, `triggerSeq` (the capture-wide sequence of the edge event),
  `runTime`, `window` (8);
- `before` and `after`, each with `from`, `to`, `hits` and `skills`, compact
  rows in the order of `format`:
  `spell,pet,hits,sum,min,max,crits,critSum,periodic,targets`. `spell` is the
  spell ID or `melee`, `pet` is 1 for a source other than the hero, and
  `targets` counts distinct targets (at most 255). The non-critical sum is
  `sum - critSum`. At most 24 skills, the rest in `other` and `otherSum`.
  `before.truncated` marks a local ring that could not cover the full 8 s;
- `sample`: the newest eight hits before the edge in the order of
  `sampleFormat` (`dt,spell,pet,amount,crit,periodic,target`), with `target` a
  window-local index;
- `counters` for the capture: `seen`, `gaps` (the cursor had fallen out of the
  native ring), `backlog` (a tick ended with hits still unread), `errors`,
  `suppressed`, `abandoned` (a run change closed a window early) and
  `windows`.

No names, GUIDs or unit IDs are recorded. Window bounds use the run clock, so
a pick made while the run is paused compares fighting before the pause with
fighting after it.

#### Payload

Sizes are the recorder's own estimate (`EstimateSize`, which counts the event
data and not its `seq`, `t`, `run` and `type` envelope), and the SavedVariables
growth comes from a WoW-style serialization of the same simulated capture.
The simulation replays the recorded Session 037 events (1,449 s, zhCN Warlock)
and adds the new events at assumed per-run counts: 150 `native_stats`, 45
`level_up`, 4 more `card_caps`, 350 `effect_edge` (about 230 buff edges, in line
with Session 037's 228 buff-signature changes, and 120 cooldown starts for
two 22–25 s cooldowns), 120 `summon_state` and, opt-in, 72 `combat_window`
(one per 20 s). The counts are estimates until a native session records them.

| Event | Estimated bytes each |
| --- | --- |
| `native_stats` | about 525 |
| `level_up` | about 420 |
| `card_caps` | about 260 |
| `effect_edge` (one edge) | about 280 |
| `summon_state` (two groups) | about 550 |
| `combat_window` (10 skills before and after, 8 samples) | about 2,650 |

| Session 037 simulation | Events | Estimated bytes | SavedVariables bytes | Segments |
| --- | --- | --- | --- | --- |
| Before | 2,787 | 1,866,701 | 2,148,838 | 1 |
| New events, combat off | 3,456 (+24%) | 2,129,235 (+14%) | 2,474,801 (+15%) | 2 |
| New events, combat on | 3,528 (+27%) | 2,319,675 (+24%) | 2,658,479 (+24%) | 2 |

At the Session 036 pace (598 s), the same rates add 277 events and 135 KB of
SavedVariables, or 307 events and 212 KB with combat summaries. The helper's
parser took 5.6, 6.5 and 6.9 s for the three Session 037 files and produced
3, 4 and 4 upload chunks (1.19, 1.35 and 1.46 MB of JSON) on the development
Mac with PowerShell 7.7. Because the event count usually fills a segment
first, a ten-segment capture holds about a fifth fewer runs.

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
