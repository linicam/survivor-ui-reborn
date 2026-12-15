# SurvivorUI Reborn Diagnostics

## Setup (once)

1. Install `SurvivorUI-Reborn.zip` into `Interface/AddOns/`.
2. Extract `SurvivorUI-Reborn-Diagnostics-Helper.zip` anywhere. It is in the `SurvivorUI-Reborn` artifact of a CI run, not in the releases: it uploads only to the maintainer's private diagnostics repository.
3. In game: `/sui reborn record auto on`
4. Run `Test-Diagnostics.bat` once (no gameplay needed). It uploads a
   synthetic session to `test/` in the private diagnostics
   repository and never touches `latest.json`.

## Normal use

1. Open AZ Reborn and play normally.
2. Complete one run and briefly start a second.
3. Exit the game completely.
4. Double-click `Upload-Diagnostics.bat`.
5. Ask for an analysis of the latest diagnostic session.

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
In the tenth segment, bulk observations (`guardian_lairs`,
`abilities_request`, `racial_cooldown`, `buff_observation`, `extra_button`,
`reset_watchers`, `native_gear_damage`, `native_hex`) stop at
80% of the budget, ordinary events (including the research events below) at
90%, critical events (card offers and actions, choices, descriptions, tooltips,
sheets and caps, level-ups, boss and phase observations and the other native
observations) at 95%, and terminal events (stop, run transition, revive, end and
marks) can use the rest. Earlier segments still continue at 90% for every
event that is not critical or terminal. Drops set `truncated` and are counted
in `dropped`. `guardian_lairs` was critical before this change.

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
nothing, except the opt-in combat research drain on its own existing
`OnUpdate` ticker (see below). Every event carries the usual `seq`, `t`
(seconds since the session started on the client clock) and `run`. The new
events add `runTime` (the run clock, `AZS_GetRunTime()` or the line's own `t`,
in seconds) and `phase` (`AZS_RUN.ph`: `paused` and `choosing` stop the run
clock). A run change resets every comparison, so the first observation in a
run has no previous values. `native_stats`, `card_caps` and `level_up` are
critical (95% of the last segment); the other new events are ordinary (90%).

Clock domains are kept apart. `AZS_SPELLS.cd` and `AZS_BUFFS.left` count on
the client clock (`GetTime`) from `AZS_SPELLS_AT` and `AZS_BUFFS_UPDATED`;
player buffs (`ends`), summons (`ends`), talent clocks (`ready`) and boss
debuffs (`ends`) are run seconds. Times named `t`, `at`, `prev` or `cast` in a
spell row are client seconds since the session started, like the event `t`;
`runTime` and timer `cast` values are run seconds.

| Event | Trigger | Fields | Units and source |
| --- | --- | --- | --- |
| `native_stats` | `AZSSTATS` when a listed field changes | `stats`: `dmg`, `buff`, `crit`, `critd`, `cdr`, `echo`, `double`, `dot`, `area`, `tgt`, `luck`, `xp`; `previous` (prior value of each changed field, `false` when it was absent); `level` | Whole percent from `AZS_RUNSTATS`, except `tgt` (extra targets, a count). Values are as the server sends them, already held to the caps. `dot` is how much faster damage over time ticks (the character window's "Damage over time" row); `xp` is the experience gain bonus |
| `card_caps` | `AZSCAPS` (new) or `AZSCARDS`, when the caps change | `caps` (`cdr`, `crit`, `red`, `echo`, `haste`), `previous`, `trigger` (`AZSCAPS` or `AZSCARDS`) | Whole percent from `AZS_CAPS`. `haste` is the most a haste buff takes off a cooldown |
| `level_up` | `AZSRUN` when `lvl` rises within one run | `from`, `to`, `runTime` (the line's `t`), `xp`, `xpn`, `stored` (`sl`), `endless`, `xpGain` (`AZS_RUNSTATS.xp`), `before` (`runTime`, `xp`, `xpn`, `stored` of the previous `AZSRUN` line) | Experience points from `AZS_RUN`. The level-up happened between `before.runTime` and `runTime`. `before.xpn` is the requirement of the level just completed |
| `native_end` | `AZSEND` (existing) | adds `level` and `txp` | `AZS_END.lvl`, `AZS_END.txp` (total experience) |
| `effect_edge` | `AZSBUFFS`, `AZSPLAYERBUFFS`, `AZSSPELLS`, `AZSTIMERS`, `AZSDEBUFFS` when an edge occurs | `source`, `edges` (at most 16), each with `edge` and the row's key | See below |
| `summon_edge` | `AZSPETS` when a summon appears, ends or changes | `total` (summons in the line), `edges` (at most 16; `overflow` counts the rest), each with `edge`, `n` (run-local summon number), `key`, `kind`, `entry`, `dur`, `ends`, `left`, or for an end `expected` and `replaced` | `AZS_PETS` rows (`id, entry, key, kind, ends, dur`), run seconds. Edges: `present` (first line of a run), `appear`, `temporary` or `permanent` (`ends` switched from or to -1), `extend` (`ends` moved later by more than 1.5 s), `expire` (gone at its end) and `gone` (earlier; `replaced` when a summon of the same key appeared in the same line). A countdown is never an edge. At most 600 edges a run. Unit IDs, names and icons are omitted |
| `summon_state` | `AZSPETS` or `AZSTOTEMS` when a totem count or cap changes, or a group count where `AZS_PETS` is unavailable | `total`, `groups` (`key`, `kind`, `count`, `permanent`, `temporary`, `remaining`), `totems` (`key`, `spell`, `count`, `cap`, `duration`, `remaining`) | `AZS_GetSummonGroups()` and `AZS_GetTotems()`; at most 16 rows each; seconds. With `AZS_PETS` rows the groups are left to `summon_edge`, which carries the same counts per summon |
| `combat_window` | Opt-in research; see below | | `AZS_GetCombatTextEvents` |
| `spell_cd` | Opt-in research: casts and readies of short cooldowns | `format`, `rows`, `run`, `dropped` (`spacing`, `cap`) | See below |
| `aura_log` | Opt-in research: observed aura and cast events of Metamorphosis and Demonic Empowerment | `format`, `rows`, `run`, `dropped` (`cap`) | See below |
| `combat_log_census` | Opt-in research: once per run, 60 s after its first playing `AZSRUN` line | `seconds`, `total`, `counts` (subevent name → count, at most 32 names), `other`, `shapes` | `COMBAT_LOG_EVENT_UNFILTERED` events whose source is the hero's GUID or carries the "mine" affiliation flag. Settles whether `SPELL_AURA_*` and `SPELL_CAST_SUCCESS` reach the client. `shapes` lists the first four of the hero's damage events as "subevent n=<argument count> 9:<value> …" from the ninth argument on: numbers as values, other arguments by type only, so no GUID or name. Session 038 (0.8.4) read no hit from the native feed from the start of combat; the shapes show whether the amount reaches the combat log at all |
| `frame_pacing` | Always while recording, once a minute | `seconds`, `frames`, `worstMs`, `hitches` (frames of 250 ms or more), `stalls` (1 s or more), `memoryKb` (Lua), `runTime`, `phase`, `zeroHits` (combat lines without an amount, when any) | The gap between consecutive recorder updates, which `GetTime` advances once a frame. A loading screen or a minimized client also counts. Added after Session 038's unrecorded freezes |
| `zero_hit` | While recording, the first three per session | `line` (the native combat line), `runTime` | A damage line whose amount reads 0, as Session 038's late-run demon hits did. Needs the damage numbers option on. The line names the pet or spell and the enemy |
| `perf_report` | When recording stops with `/sui perf` running | The `SurvivorUIDB.perf` report: frame totals, the heaviest scripts and events, and frames over 50 ms with their heaviest script | Frame and addon names only. The monitor wraps every script with a stopwatch, so it adds cost of its own while it runs: in Session 039 frames per minute fell from about 3,400 to 2,200–2,650 and the longest frame rose from 50–70 ms to 113–178 ms once it started |

`effect_edge` rows:

- `AZS_BUFFS` (keyed by `spell`) and `AZS_PLAYER_BUFFS` (keyed by `key`):
  `present` for each buff in the first packet of a run, then `start`,
  `refresh` (the expiry on the run clock moved later by more than 1.5 s),
  `stacks` (with `priorStacks`) and `end` (with `expected`, the remaining
  seconds the last packet implied; near zero means natural expiry). `left`
  is the remaining seconds; player buffs also carry the native `duration`.
  When the damage forecast records its `damage_context` buff signature for the
  same line (`event` `buffs` or `playerBuffs`, same client frame), the edges
  are recorded in that event instead, as `edges`, `runTime` and `phase`
  beside the signature. Only edges without such an event (a `refresh`, which
  leaves the signature unchanged, or a line outside a forecast context) are
  separate `effect_edge` events, one frame later.
- `AZS_SPELLS` (keyed by `spell`, with `key`) and `AZS_TIMERS` (keyed by
  `name`, with `kind`): `cooldown` when a cooldown of at least 10 s
  restarts, detected on the run clock so that a pause or choice hold, frozen
  or counting, is never a restart. `cd` and `cdmax` are seconds left and the
  effective cooldown, `cast` the estimated start and `sinceLast` the interval
  since the previous estimated start. For `AZS_SPELLS` they are client seconds
  (`AZS_SPELLS_AT + cd - cdmax`, in session seconds like `t`): a run-clock
  estimate from a line read during a hold would place the cast early by the
  time the cooldown ran while held. For `AZS_TIMERS` they are run seconds
  (`ready - wait`). `hold` marks an edge seen while the phase was not
  `playing`. Recordings before this change have run-clock `cast` values for
  `AZS_SPELLS`.
- Metamorphosis (47241) and Demonic Empowerment (47193) cooldown edges, and
  their `AZS_BUFFS` edges other than `present`, carry `auras`: the client's
  `UnitAura` rows for those two spells on the player and the pet (`unit`,
  `spell`, `stacks`, `duration`, `left` in seconds), at most 8. An empty list
  means no client aura. This settles whether Demonic Empowerment, which never
  appears in `AZSBUFFS`, exists as a client aura.
- `AZS_DEBUFFS` (opt-in research): the hero's spells on bosses and lair
  guardians, keyed `unit:spell` with a run-local unit number, with the same
  `present`, `start`, `refresh`, `stacks` and `end` edges and `copies` (the
  number of rows of that spell on that unit, with an edge when it changes).
  The expiry is the row's `ends` (run seconds) and, for a server without it,
  `secs` from the line. Unit IDs and names are not kept. Ownership limit:
  `AZSDEBUFFS` rows carry no caster. "The hero's" means a spell the hero
  knows (`AZS_SPELLS`), so in a group another hero's copy of the same spell on
  the same boss is indistinguishable from the hero's own.

`abilities_update` (existing: the effective `cdmax` and description of each
ability whenever a `cdmax` or text changes) now carries `cooldowns` when any
`cdmax` changed within the run: `changes` rows in the order of `format`
(`key,from,to,interval,skill`: the previous and new native `cdmax`, the
interval the learned description states, and the skill's cumulative
cooldown line from the last card offer as `total:offer`, or after a pick as
`total:pick`), `cdr` (the sheet), `capCdr`, `capHaste`, `buffs` (spell IDs in
`AZS_BUFFS`), `playerBuffs` (keys), `runTime` and `phase`. This is the
evidence for the 20%-of-base floor. Base cooldowns are not in the addon; the
analysis takes them from the private research. The description grammar is
the forecast's (zhCN `每X秒施放一次`, English `Every X sec`).

Already recorded, and unchanged: `damage_context` (the damage forecast's
`dmg`, `buff`, `crit`, `critd`, crit cap and buff signatures),
`native_spell_tip` (each changed native description, the source for duration
and attack-interval text), `progression_choice` (each affix's before and
after amounts, including cooldown affixes), `rank_change`, `card_offer`
(`dmg`, `buff`, `crit`, `critd`), `buff_observation` and `boss_transition`
(the full `AZS_RUN`, with `xp` and `xpn`, at each boss transition). The
native game exposes no source for an experience gain, so none is recorded.
`AZS_RUNSTATS` has no haste stat; haste shows only as the cap, haste buffs in
`effect_edge` and changes in `cdmax`.

#### Combat research (opt-in)

`/sui reborn record combat on|off` toggles research mode, which persists and is
off by default. `record status` shows it as `combat=`. `session_start` carries
`combatText`, and a toggle during a recording is a `capture_note`. While it is
off nothing below runs: no combat text read, no combat log listener, no raw
cooldown samples and no boss debuff edges.

**Draining.** The recorder reads the native combat text ring
(`AZS_GetCombatTextEvents`, 512 events kept at most 3 s) with its own cursor,
from its existing `OnUpdate` ticker: every second, or every 0.5 s while a window
is open, for the first 10 s of research and for 10 s after a drain read more
than 128 hits a second, left hits unread or met a native gap. Each drain makes
at most two calls of 256 events, so one tick processes at most 512 events.
The slow interval alone survives a
sudden rise to 512 hits a second; fast draining keeps up with about 1,000. The
native reader only copies from its ring, so other addons' cursors are
unaffected. Damage hits are kept in a local ring of 5,120 hits by run second
(8.5 s at 600 hits a second); heals are counted, not kept.

**Windows.** A level-up pick, a `rank_change`, an edge other than `present`
(`effect_edge`, or edges merged into `damage_context`), a short-cooldown cast
of Metamorphosis or Demonic Empowerment (`spell_cd`), or an observed aura or
cast event of either (`aura_log`) opens a window when none is open. A window
opens at most once per 20 run seconds, or 12 after a research edge (a Demonic
Knowledge rank change or a Metamorphosis or Demonic Empowerment edge), and at
most 20 times in any 300 run seconds. Later edges are counted as
`suppressed`, or listed in `triggers` (at most 8, as `trigger@offset#seq`)
inside an open window. The window covers 8 run seconds before and after the
edge and records one `combat_window`:

- `trigger`, `triggerSeq`, `triggers`, `run` (the window's own run), `runTime`
  of the edge, `window` (8), `format`, `status`, `reasons`, `sources` and
  `targets` (pseudonyms used), `context` (`meta`: Metamorphosis `left` in
  `AZS_BUFFS`; `deAgo`: client seconds since the latest Demonic
  Empowerment cast estimate, from a short-cooldown sample or a cooldown edge; `dk`: Demonic Knowledge rank; `summons`: rows in
  `AZS_PETS`), `loss` and `counters`.
- `before` and `after`, each with `from` and `to` (the observed run-clock
  range, 0.01 s), `hits`, `series`, `times`, `ticks`, `other`/`otherSum` and
  `heals`. Pseudonyms are window-local and the same in both halves: source 0
  is the hero, summons and other sources 1 to 15 and targets 1 to 64 in order
  of first sight (`x` past the cap). No names, GUIDs or unit IDs are recorded.
- `series`: one row per source, spell and periodic flag, in the order of
  `format`:
  `src,spell,periodic,hits,sum,crits,critSum,min,max,critMin,critMax,targets,blows,maxTargets,amounts`.
  `spell` is the spell ID or `melee`. `min`/`max` are non-critical,
  `critMin`/`critMax` critical (empty when none); the non-critical sum is
  `sum - critSum`. A blow is the hits of one source and spell at one run
  second (a multi-target blow arrives in one frame): `blows` counts them and
  `maxTargets` is the most hits in one blow. `amounts` is the three
  non-critical amounts nearest the edge. At most 32 series a half, the rest in
  `other`.
- `times`: for every summon series, the blow times relative to the edge
  (`src,spell,periodic:dt[/hits] ...`, 0.01 s, the 24 nearest the edge in each
  half); several demons with the same attack stay separate series.
- `ticks`: for the hero's Drain Life (689), Corruption (172) and Curse of
  Agony (980), tick times per target (`src,spell,periodic,target:dt ...`, the
  first four targets seen from the edge, the 16 ticks nearest it).

**Completeness.** `status` is `complete` when the window observed all 16 s
with no loss, `partial` with `reasons`, and `unsuitable` when the feed errored,
either half observed less than 2 s, or more hits were lost than observed.
Reasons and their evidence:

| Reason | Meaning | Evidence |
| --- | --- | --- |
| `gap` | The native ring dropped hits before the recorder read them | `loss.lost` (exact, from the native sequence numbers, summed over every gap overlapping the window) and `loss.gaps` (`from,to,lost` relative to the edge: the run seconds of the last hit before and the first hit after; the first 8, with `loss.gapCount` when there were more) |
| `gaps_dropped` | More than 64 native gaps fell in 17 run seconds (a safeguard: timed drains alone give at most about 34; more needs extreme rates with frequent edge-triggered drains), so some were discarded before the window was written: the loss is unknown and the window is `unsuitable` | `loss.lost` is absent; `loss.gapCount` is a lower bound |
| `ring` | The local ring did not reach 8 s before the edge | `before.from` is the oldest hit kept |
| `start` | Observation began after the window's start (research on, a run change or a settlement) | `before.from` |
| `cut:stop`, `cut:run`, `cut:end`, `cut:segment`, `cut:research_off` | Recorded early at a stop or logout, a run change, the settlement (`AZSEND`), a new segment or research off | `after.to` is where observation ended |
| `backlog` | The window closed while hits were still unread | Hits up to `after.to` may be missing |
| `series`, `sources`, `targets` | Aggregate caps were reached | `loss.series` (hits in `other`), `loss.sources`, `loss.targets` |
| `errors` | `AZS_GetCombatTextEvents` failed | `loss.errors` |

Two limits do not change the status: `loss.times` counts blows or ticks past
the time caps (the aggregates still include them; `blows` against the number
of times shows the truncation), and `loss.omitted` counts ticks of targets past
the first four, which are sampled deliberately. Heals are omitted deliberately
and counted in `heals`. Missing hits are never zero damage, and an interval
that spans a gap range or ends at `before.from`/`after.to` is not a beat.

`counters` cover the capture: `seen`, `lost`, `gaps`, `backlog`, `fast`
(fast-interval ticks), `calls`, `errors`, `heals`, `suppressed`, `cut` and
`windows`.

**Boundaries.** At a stop or logout, the settlement, a run change, a new
segment and research off, an open window is recorded at once as above, buffered
`spell_cd` and `aura_log` rows are written, and pending buff edges are flushed.
A run change or settlement also clears the local ring and the window spacing,
so a new run (or Endless after Campaign) never reuses earlier hits or
pseudonyms. These events are ordinary, so in the last segment they never use
the terminal reserve: a window cut by the stop is dropped and counted there
rather than displacing `session_stop`.

**`spell_cd` rows** (`key,edge,cd,cdmax,at,prev,t,runTime,phase,cast`): casts
and readies of every spell on the `AZSSPELLS` line, any class, while its
`cdmax` is below 10 s (longer cooldowns are `effect_edge`
cooldown edges). `cast` is a `cd` above the previous line's `cd` less the run
seconds since, by more than 0.25 s: a hold stops the run clock, so neither a
frozen nor a counting `cd` in a hold is a cast. `ready` is `cd` reaching 0. `at`
is `AZS_SPELLS_AT`, `prev` the previous line's stamp (a ready happened between
them), `t` the client time of the observation, all client session seconds, and
`cast` the estimate `at + cd - cdmax` on the same clock. At most one row per
key every 0.5 client seconds (`dropped.spacing`), eight casts and eight
readies per key and effective `cdmax`, and 1,200 rows a run (`dropped.cap`).
Rows are written 32 at a time, after 30 s, or at a boundary.

**`aura_log` rows** (`event,spell,src,dst,t,runTime,phase`):
`SPELL_AURA_APPLIED`, `SPELL_AURA_REFRESH`, `SPELL_AURA_REMOVED` and
`SPELL_CAST_SUCCESS` of 47241 and 47193 from `COMBAT_LOG_EVENT_UNFILTERED`
(3.3.5a arguments: timestamp, subevent, source GUID, name and flags,
destination GUID, name and flags, spell ID), as `applied`, `refresh`,
`removed` and `cast`. `src` and `dst` are run-local numbers (0 the hero, `m`
for the "mine" affiliation flag), `t` client session seconds. These are
observed events, as distinct from activations estimated from cooldown resets
(`spell_cd`, `effect_edge`). At most 400 rows a run; the listener is
registered only while research mode records.

#### Payload

Sizes are the recorder's own estimate (`EstimateSize`, event data without its
envelope). Representative sizes from the synthetic captures below:

| Event | Estimated bytes each |
| --- | --- |
| `native_stats` | about 525 |
| `level_up` | about 390 |
| `card_caps` | about 330 |
| `effect_edge` (one edge) | about 280 |
| `summon_edge` | about 340 |
| `spell_cd` (32 rows) | about 1,650 |
| `aura_log` (up to 32 rows) | about 500 |
| `combat_window`, light play (5 series, 2 summons) | about 1,700 |
| `combat_window`, Warlock with 3 demons on 10 targets (12 series, 3 summon time series, 8 tick lists) | about 5,500–7,000 (before: about 2,700 without time series) |

**Combat text overflow.** A 120 s host simulation at 60 frames a second
streams the hero and three demons on ten targets through a native-contract
ring (512 events, 3 s), with Metamorphosis edges and a pick every 25 s. Loss
is the share of native events between the first and last delivered that the
recorder never received. CPU is `os.clock` around recorder calls on the
development Mac (Lua 5.4; the WoW client's Lua 5.1 is slower), and the
largest single call is the window opening that scans the local ring.

| Hits a second | Loss before | Loss after | CPU before (ms per s) | CPU after (ms per s) | Largest call before / after (ms) | Native calls a second after |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 100 | 0% | 0% | 0.21 | 0.28 | 0.60 / 0.70 | 1.7 |
| 200 | 0% | 0% | 0.32 | 0.43 | — | 2.1 |
| 300 | 12.0% | 0% | 0.46 | 0.64 | 1.13 / 1.56 | 2.1 |
| 400 | 29.8% | 0% | 0.47 | 0.81 | — | 2.1 |
| 600 | 50.2% | 0% | 0.49 | 1.21 | 1.22 / 2.50 | 4.0 |

Before, the 2 s drain with four 128-event pages fell behind above about 256
hits a second and the windows did not say so. After, all windows were
`complete` at every rate, at 600 a second with `loss.times` and
`loss.omitted` set by the time caps and tick sampling. The regression suite
also checks an exact native gap of 388 events, a 338-a-second stream without
loss with at most two calls per tick, a local ring truncation at 800 a
second, and that research off makes no call.

**Long capture retention.** A three-hour synthetic Campaign (1,500 s) and
Endless (9,300 s) capture replays Session 037's module events at their full
recorded rate (3.7 events a second, counting the events that capture dropped)
and drives the native lines the recorder observes: sheet changes every 25 s,
`AZSSPELLS` every second for eight Warlock spells, Metamorphosis buffs, three
permanent demons and a recurring temporary imp, boss debuffs, a talent clock
and, in research mode, about 80 combat text hits a second and Demonic
Empowerment combat log events. Priority evidence is card offers and actions,
choices, descriptions, sheets and caps, level-ups, rank changes, scheduling
edges, summon edges, ability updates, research events, transitions,
settlement, provenance and the stop. The helper's parse time is
`ParseDiagnostics` on the serialized file with PowerShell 7.7 on the
development Mac.

| Capture | Events kept | Estimated bytes | SavedVariables bytes | Segments | Priority events kept | Last priority evidence | Helper parse |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Before, research off | 27,194 | 18,226,873 | 20,920,520 | 10 | 17,469 of 24,914 (70.1%) | 7,612 s | 56.8 s |
| After, research off | 27,184 | 18,054,447 | 20,771,316 | 10 | 18,367 of 25,917 (70.9%) | 7,695 s | 55.4 s |
| Before, research on | 27,179 | 18,280,743 | 20,935,590 | 10 | 18,110 of 27,455 (66.0%) | 7,113 s | 56.1 s |
| After, research on | 26,643 | 18,853,419 | 21,419,434 | 10 | 18,726 of 29,246 (64.0%) | 6,894 s | 55.8 s |

Ten segments hold about two hours of play at this pace (2.1 hours, or 1.9 in
research mode); after that only terminal events are kept, as before. The after
recorder keeps 898 (research off) and 616 (research on) more priority events
although it records new ones (`summon_edge` in both modes, `spell_cd` and
`aura_log` in research mode). In the first 1,800 s without research,
`effect_edge` falls from 390 to 313 events (77 buff edges joined their
`damage_context` signature) and `summon_state` from 180 to 1 while 180
`summon_edge` events carry the same summon changes per summon; the capture is
6,354 events and 4,923,365 SavedVariables bytes against 6,430 and 4,955,879
before. In the last segment lair and other bulk observations stop first. In
research mode the larger windows bring the last priority evidence 219 s
earlier. Parse time follows the file size (about 2.7 s per MB), so the
differences are within run-to-run variation; the helper then split each file
into 30 upload chunks (11.4–12.0 MB of JSON) in 6.1–6.8 s. Upload after each
long session; the ten-segment cap is deliberate and unchanged.

### Namesake plates

`plate_namesakes` samples two or more units of one name projected while a plate of that name shows (two frost wyrm elites and a guardian of their name in Icecrown Citadel), every 3 s and at most 60 a run. Each sample holds:

- each plate of the name: center in WorldFrame units, stock health minimum, maximum and value, alpha, claim and kind;
- each unit: kind, unit id, projected feet and overhead spots, state, yards from the hero, whether it took a plate;
- the game's list of units of that name, with its health;
- the target's unit id (its GUID's low 24 bits), name, kind and health;
- the client's `spreadnameplates`.

It is research for telling namesakes' plates apart, not a regression input.

`plate_snapshot` is taken as a hand of level-up cards comes up and at each goblin treasury stage, and again 2 s later. It records the client's plates on screen, how many Survivor Plates draws, their kinds, the anchors, the names known and the phase. It tells the client's plates gone from ours hidden.

`rift_places` is recorded once for each new set of rift marks (`AZS_RIFT.m`). It holds the marks, the map's yards, the place they are reckoned from (the hero outdoors, else the nearest cache or lair), the hero's world and map place, and the world points found.

### Rift steps

`boss_transition` is recorded also at each change of the rift's state (`AZS_RIFT.st`: `wait`, `seek`, `sealed`, `open`, `boss`, `done`, `off`) or crystal count, with the full `AZS_RUN` and `AZS_RIFT` as at a boss transition, on the 2-second observation tick. The server draws when the rift portal comes and does not send it; these records are what the rule can be fitted from.

### Unlisted bosses

`unlisted_boss` records, once a run per unit, a world anchor of kind `boss` whose unit the game's `AZS_UNITS` does not list: the anchors call any creature of a boss's rank a boss. Each holds the unit id (its GUID's low 24 bits), name, state, world position, the run time and the game's list of units then (kind, id, name). It is research into what such a unit is (one named Maloriak came with Blackwing Descent's Nefarian), not a regression input.

### Effect keys

`effect_key` is recorded at each change of the Set Effect or Trinket key's state (the game's `AZSSET` and `AZSTRINKET` lines, 0.8.20): whether it has something to press (`has`), is ready, is on or is automatic. The cooldown counting down does not record. Each holds the key (`AZSSET` or `AZSTRINKET`), the line's fields as sent, the run time and the phase.

### Historical Gear & Difficulty recordings

The legacy analyzer was removed. The following fields describe existing
recordings from the pre-0.8.0 planner; current builds no longer record
`gear_analyzer` events. General diagnostics still records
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
