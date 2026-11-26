# Waves 8 to 11, master design: the living world and the student week

Date 2026-11-17. Branch `w8-design` from main bc5c8d8. Documents only: no game code was changed and Godot was not run.

This spec covers packages 3 to 8 of `docs/REVIEW_CAI_THIEN_2026-11-17.md` (audio, feel, the night and the street, the
open-world loop, story pacing, the study stages), which the owner approved in full. The builder briefs are:

- `docs/superpowers/plans/2026-11-17-wave8-brief.md` (the world gets a voice, a look and a loop: nothing here depends on
  the story structure);
- `docs/superpowers/plans/2026-11-17-wave9-brief.md` (the student week: daytime slot, classes, allies, the first shops,
  the dojo, the hearing).

The packages add up to about 90 agent-days by the reviewers' own sizes (S under a day, M one to three days). Twelve
streams of a few days each hold about half of that. So every package ships a complete first slice in Wave 8 or 9, and the
later slices are scheduled as Waves 10 and 11 in section 19. Everything in those later slices is designed here too.

## 0. How to use this document

- A builder reads the section its brief points to, plus sections 1 and 2 (rules and shared foundations).
- Binding rules: `docs/dev/AGENT_RULES.md`. The quality bar for anything playable: section 2 of
  `docs/superpowers/specs/2026-10-29-quality-overhaul-and-phase-d-plan.md`.
- Evidence with `path:line` is in the reviewers' reports, in the MAIN checkout (git-ignored):
  `C:/Users/nguye/.gemini/antigravity-ide/scratch/fptu-godot4-simulator/.claude/reviews/2026-11-17/`
  (`openworld.md`, `missions.md`, `stages.md`, `references.md`, `graphics.md`, `graphics_visual.md`, `audio.md`,
  `feel.md`, `ux.md`, `ux_visual.md`, `tech.md`). Screenshots of the game before these waves:
  `.../docs/shots/2026-11-17/` (`manifest.md`, `sheets/`).
- Every existing file, function and constant named here was checked at bc5c8d8. Line numbers are from that commit and
  will have moved after Wave 7: search by name. Names marked "(Wave 7)" come from the Wave 7 plans
  (`docs/superpowers/plans/2026-11-17-w7-*.md` on the `w7-*` branches) and must be checked on main before use.
- Names marked "(new)" do not exist yet. Use exactly these names, because other streams call them.
- All UI strings are final Vietnamese text, without emoji or decorative symbols, and with "..." written as three dots.
- Map coordinates are metres, x east and z south, origin at the campus centroid (`scripts/MapData.gd`).
- Every number that can only be judged by playing has a tuning rule next to it. The project tunes with the sloppy bot
  (`tests/sim_*.gd`): 1 to 3 fails per mission on Thường, near 0 on Dễ.

## 1. Decisions and constraints

### 1.1 The owner's decisions (final)

| # | Decision | Where it is designed |
|---|---|---|
| D1 | Build everything in packages 3 to 8, no further gates | whole document, schedule in 19 |
| D2 | "Ban ngày tự do", the full version: after each day's morning scene a daytime slot (a class, a hangout with an ally by text message, or sleep until night); old saves migrate; CHỌN CẢNH knows the new beats | 5, 6, 7 |
| D3 | The Cóc Vàng economy, the full version: side activities, rank cards and mischief pay; stalls, a bike garage, bus fares, a clothes shop, fun weapons and room decoration take the money | 3, 12, 13 |
| D4 | Study stages as the review proposes: the Màn 2 parking duel is retired (the run stays as a short event), Màn 3 and Màn 4 are redone, Màn 1, 5, 6 and the Extra are polished, the stages become classes with levels | 7, 8 |
| D5 | Real brands become funny fictional names; real place names stay | 18 |
| D6 | No asset downloads yet: code-drawn textures, code-built models, synthesized sound effects. CC0 packs that would do better are listed in Appendix A and no task depends on them | Appendix A |

### 1.2 Hard constraints (from `docs/dev/AGENT_RULES.md`, repeated because they shape the design)

- No AI-generated images. No real person's likeness, name or voice. No real brand assets.
- No code-synthesized music. Every music slot is one of the owner's local tracks in `user://music`; a missing slot is
  silent. A bike radio may only play those tracks. Synthesized sound effects are fine.
- No gore. "Giảm hù dọa" softens every scare, including any new one.
- UI text in Vietnamese, no emoji, no decorative symbols.
- Every heavy scene stays under 3 ms per physics frame. Every new free-roam system updates at 4 Hz or less, or on a
  signal, and does no node lookup or allocation in `_process` / `_physics_process`.
- The Vice City look, the real map and the TOOL ĐEN story and tone stay.
- The owner's priorities: readability first; fights and rides that feel good; a game that is not dull or easy; BE6 is
  home and must be big with "nhiều trò nghịch"; people matter most among the graphics.

### 1.3 What Wave 7 leaves us to build on (assumed merged; verify names on main)

| Wave 7 piece | Use it for |
|---|---|
| `HudSlots` (`scripts/ui/HudSlots.gd`): `claim(control, slot, order, opts)`, `hold(owner)`, `drop(owner)`, `quiet()` | every new HUD element claims a slot; nothing sets pixel positions |
| `RoadNav` (`scripts/roam/RoadNav.gd`): `route(from, to)`, `route_len` | GPS to a class, a stall, a side activity, a waypoint |
| `StoryTravel` (`scripts/story/StoryTravel.gd`): the beam, the GPS line, the xe ôm trip skip (`skip_state()`, hold [T]), zone flags `rode_campus` / `rode_canal` | class markers and "Gọi xe ôm tới lớp"; the bus is the paid, any-mode cousin |
| `FreeRoam.travel_to` and `RoamLoading` | bus arrival, room entry fades, loading cards |
| `UserPrefs`, `SettingsPanel` (four tabs), `SaveFile.write` / `read` (`scripts/settings/`) | new settings rows; every new save file goes through `SaveFile` |
| `GameFX.set_music_duck(owner, db)` | the only way to duck music (section 15.8 builds the bus structure on top) |
| `tools/gdtest.sh tests/test_x.gd [log]` (sandboxed `user://`) | every headless test run |
| the counter cue, `CombatData.perfect_block_s()`, input buffers, the roll with a gun | the dojo teaches exactly these |
| the rank card (holds for a key, positive headline, next-rank line) and the fail card (tip, "CHẾ ĐỘ DỄ") | class results and payouts appear on the same card |

Not planned here, because they belong to packages 1 and 2: physics interpolation, the benchmark ride, keeping the world
in memory, gamepad support, an English translation. The zoomable map with waypoints (a package 1 leftover) is taken in
as a late slice because the side activities need it (section 11.2).

## 2. Shared foundations (Wave 8, step 0)

One agent builds these before the Wave 8 streams fork, so that six streams can add content without editing each other's
files. All are small. Tests: `tests/test_progress.gd`, `tests/test_roam_extras.gd`, `tests/test_interact.gd`,
`tests/test_phone_pages.gd` (new).

### 2.1 `Progress`: one unlock registry, one save file (new, `scripts/progress/Progress.gd`)

A static class in the style of `StoryChapters` and `SideRecords`: static functions over one `ConfigFile`, a static
`path` that tests point at a temp file, the same headless guard (the real file is never read or written headless), and
all writes through `SaveFile.write` (Wave 7).

**File** `user://profile.cfg`:

| Section | Key = value | Holds |
|---|---|---|
| `[meta]` | `version = 1` | format version; `Progress.migrate(cfg, from)` is the chain for later bumps |
| `[unlock]` | `<id> = true` | everything owned or learned: `perk.vovinam_1`, `ally.phuc_2`, `outfit.pijama`, `toy.banana`, `emote.cui_chao`, `decor.poster_coc`, `bike.underglow_pink` |
| `[level]` | `<id> = int` | `class.vovinam = 3`, `ally.linh = 2`, `bike.po = 1`, `bike.nitro = 0`, `bike.lop = 2` |
| `[done]` | `<group> = PackedStringArray` | ticked ids per group: `prank`, `card`, `card_returned`, `substory`, `dish`, `stop`, `gag`, `photo`, `feat`, `milestone` |
| `[stat]` | `<key> = float` | `km_ridden`, `best_chain`, `dep_hits`, `busts`, `escapes`, `clip_likes`, `cv_earned`, `cv_spent`, `meals` |
| `[equip]` | `<slot> = id` | `outfit`, `hat`, `underglow`, `horn`, `paint`, `toy_1` .. `toy_8`, `decor_wall_1` .. , `bag_1` .. `bag_3` |
| `[paid]` | `<source id> = String` | the best rank already paid for a story beat or a side activity (so a replay pays only the difference) |

The wallet stays where it is: `StageManager.wallet`, `earn(amount, reason)`, `spend(amount) -> bool`, saved in
`user://progress.cfg` `[roam] wallet`, shown by `ViceHUD.set_money`. Side records stay in `story_unlocks.cfg` `[side]`
(`SideRecords`), mission ranks in `[ranks]` (`StoryChapters.best_ranks`), stage bests in `progress.cfg`
(`StageManager.best_stats`). `Progress` reads those for the completion page; it does not copy them.

**API** (all static):

```gdscript
Progress.has(id) -> bool                    Progress.unlock(id, silent := false) -> bool   # true when new
Progress.level(id) -> int                   Progress.set_level(id, n) -> void              # only grows
Progress.done(group, id) -> bool            Progress.mark(group, id) -> bool               # true when new
Progress.count(group) -> int                Progress.stat(key) -> float
Progress.add_stat(key, v) / max_stat(key, v)
Progress.equip(slot, id) / equipped(slot) -> String
Progress.earn(amount, reason) -> void       # StageManager.earn + stat cv_earned + a HUD toast "+N Cóc Vàng · <reason>"
Progress.spend(amount, reason) -> bool      # StageManager.spend + stat cv_spent
Progress.pay_once(source, rank, table) -> int   # pays table[rank] minus what [paid] already holds; returns the amount
Progress.register_group(id, title, total, order, count_fn := Callable())   # a ledger group of the completion page
Progress.completion() -> Dictionary         # {"pct": int, "title": String, "groups": [{id, title, done, total}]}
Progress.bus() -> Node                      # a node under /root with signals unlocked(id), marked(group, id), changed()
```

Rules:
- Nothing in the registry is ever removed or lowered. No decay, no missable content.
- The registry is global: it is shared by every story run, by KHÁM PHÁ CAMPUS and by the free days after an ending
  (5.6). A rewind in CHỌN CẢNH never touches it.
- An edited file cannot crash the game: unknown ids are kept and ignored, levels are clamped to the item's maximum.
- `unlock`, `mark` and `set_level` save at once (the file is small) and emit on the bus. `add_stat` saves at most once
  every 10 s and on scene exit.

**Migration.** There is no old file to convert. On the first load, `Progress.seed_from_old()` reads what already
exists so nobody starts from zero: side S ranks and story ranks stay where they are (read live); `[paid]` is filled from
the best ranks already recorded so that Wave 8 does not pay 20 past missions in one burst. Instead the first load grants
one catch-up payment of 40 CV per recorded mission rank and 100 per recorded side record, with one toast
"Truy lĩnh: +N Cóc Vàng cho những gì bạn đã làm".

### 2.2 `Perks`: one place where unlocks become numbers (new, `scripts/progress/Perks.gd`)

Gameplay code never asks "does the player own X". It asks for a tunable by key:

```gdscript
Perks.add(key) -> float        # sum of every active source's additive bonus for key (0.0 when none)
Perks.mul(key) -> float        # product of every active source's multiplier for key (1.0 when none)
Perks.on(key) -> bool          # a switch (false when none)
Perks.TABLE: Dictionary        # source id -> {key: value}; a source is active when Progress.has(source) or Buffs holds it
Perks.enabled: bool            # false in every sim and perf test: the baseline of all tuning is "no perks"
```

Sources are class perks (7.3), ally abilities (6.2), bike upgrades (12.2), outfits with an ability (12.4) and timed
food buffs (12.1, held by the runtime node `Buffs`, not saved). Step 0 ships the mechanism with an empty table; Wave 9
fills it and adds the read lines (the list is in section 7.4). A read line looks like
`var dmg := CombatData.FINISHER_DMG + Perks.add("finisher_dmg")`.

Cap rule, for every stream that adds a source: no single key may move a tuned combat or mission number by more than
15 % in total (all sources stacked), and Thường with every perk active must still average at least 0.7 fails per
mission in the sims. Perks are small sidegrades; the baseline stays "no perks".

### 2.3 Phone pages and the phone in every mode (new, `scripts/story/PhonePages.gd`)

`StoryPhone` has four fixed tabs (`TABS`, `refresh()` with a `match tab`). Step 0 adds a registry so streams add pages
from their own files:

```gdscript
PhonePages.register(id, title, order, build_fn: Callable, when := "always")   # when: "always" | "story" | "free"
# build_fn(list: VBoxContainer, phone: StoryPhone) fills the page; StoryPhone calls it from refresh()
```

Final tab order (the number keys [1] to [8] switch tabs; the tab row scrolls when it does not fit 380 px):

| # | Tab | Shown | Built by |
|---|---|---|---|
| 1 | Tin nhắn | story | exists |
| 2 | Hôm nay | story, Days 1-6 and free days | Wave 9 (5.1) |
| 3 | Nhiệm vụ | story | exists (Wave 7 adds the xe ôm button) |
| 4 | Bằng chứng | story | exists |
| 5 | Việc phụ | always | Wave 8 (11.1) |
| 6 | Sổ tay | always | Wave 8 (9) |
| 7 | Tủ đồ | always | exists; grows in 12.4 |
| 8 | Hồ sơ | always | Wave 8 (4) |

The phone must open in KHÁM PHÁ CAMPUS too. Wave 8 stream world makes `FreeRoam` create a `StoryPhone` when
`story_mode` is false (director = the inactive `StoryDirector` autoload; tabs 1 to 4 hidden). [P] opens it in every mode.

### 2.4 `RoamExtras`: optional free-roam systems without touching `FreeRoam.gd` (new, `scripts/roam/RoamExtras.gd`)

`FreeRoam._ready` gets one line after `_build_mayhem`: `RoamExtras.attach_all(self)`. `RoamExtras.PATHS` is the full,
ordered list of the optional systems of all four waves. A path whose script does not exist yet is skipped
(`ResourceLoader.exists`), so a stream adds a system by adding its file. Each script has
`static func attach(roam: Node3D) -> Node` (return `null` to stay out, for example when `roam.story_mode` does not fit).
`RoamExtras.enabled = false` keeps every extra out of the perf tests that measure the bare world.

```gdscript
const PATHS: Array[String] = [
    "res://scripts/look/LookSwitch.gd",        # W8 city
    "res://scripts/audio/Footsteps.gd",        # W8 sound
    "res://scripts/audio/RoamStingers.gd",     # W8 sound
    "res://scripts/roam/RideFeel.gd",          # W8 ride
    "res://scripts/roam/SideHost.gd",          # W8 world
    "res://scripts/roam/Collectibles.gd",      # W8 world
    "res://scripts/roam/Reactions.gd",         # W8 world
    "res://scripts/mischief/MischiefBook.gd",  # W8 mischief
    "res://scripts/mischief/PrankWheel.gd",    # W8 mischief
    "res://scripts/shops/ShopHost.gd",         # W9 shops
    "res://scripts/roam/StreetLayer.gd",       # W10 street
    "res://scripts/home/BE6Home.gd",           # W10 home
    "res://scripts/audio/RoamAmbience.gd",     # W10 sound2
    "res://scripts/audio/BikeRadio.gd",        # W10 sound2
    "res://scripts/roam/HideSpots.gd",         # W10 world2
    "res://scripts/roam/RoamEvents.gd",        # W10 world2
    "res://scripts/look/SkyDome.gd",           # W11 look3
    "res://scripts/look/RainNight.gd",         # W11 look3
    "res://scripts/roam/PhotoSpots.gd",        # W11 move
]
```

Every extra obeys the same contract: built once in `attach`, updated by its own timer at 4 Hz or less, freed with the
scene, silent while `roam.cine_player != null`, and it asks `roam.mayhem_blocked()` / `roam.story_mission_active()`
before reacting to the player.

### 2.5 `Interact`: one registry for [E] in the open world (new, `scripts/roam/Interact.gd`)

Today [E] is hard-coded per system (hotspots, story markers, side spots). Stalls, bus stops, the lift panel, intercoms,
dogs, substory people and class markers all need it. One static registry:

```gdscript
Interact.add(owner: Node, pos_fn: Callable, radius: float, label_fn: Callable, action_fn: Callable, opts := {}) -> int
#   opts: "priority" (default 0), "mounted" (false: only on foot), "when" (Callable -> bool)
Interact.remove(id) / Interact.clear(owner)
Interact.best(player_pos: Vector3, mounted: bool) -> Dictionary     # the nearest valid entry in range, by priority
```

`FreeRoam._hint_text` shows `"[E] " + label` and the `KEY_E` branch of `FreeRoam._unhandled_input` runs the action.
Order of precedence, unchanged for what exists: a story marker's [E] wins, then a side-activity spot, then `Interact`,
then a stage hotspot. Entries are refused while wanted state is not "free", in a mission, in a cinematic, or with the
phone or map open, unless `opts["always"]` is set.

One colour means "you can play with this": every interactable prop that is not a pink story marker gets the `Readability`
pickup rim (`Readability.rim(root, "pickup")`, gold) while the player is within 12 m. Builders must not invent other
highlight colours.

### 2.6 `BE6Site`: the site plan of home (new, `scripts/roam/BE6Site.gd`)

Constants and static functions only, computed from `MapData.landmark("be6_outer")`, `"be6_center"` (3910.58, -409.06)
and `"spawn"` (3893.22, -424.2, yaw 21.22 degrees, 6 m outside the lobby door, facing away from the tower). The frame:
`fwd` = the spawn's facing (away from the tower), `right` = fwd rotated 90 degrees clockwise, `door` = spawn - fwd * 6.

| Name | Position | Used by |
|---|---|---|
| `door()` | the lobby door (the existing anchor `be6_door`) | lobby build (13), cinematics (do not move) |
| `plaza()` | spawn + fwd * 7 + right * 3 (the existing Màn 1 hotspot spot) | race hotspot, karaoke table |
| `lift()` | the existing anchor `be6_lift` | lift panel prank, room entry |
| `guard_booth()` | door + fwd * 9 - right * 11 | guard, "dắt xe" rule, bus-style barrier |
| `playground()` | door + fwd * 16 + right * 18, a 14 x 10 m pad | swings, slide, bench, đá cầu, substory 8 |
| `bike_rows()` | two rows at door + fwd * 12 - right * 16 and - right * 20, 8 bikes each | domino prank (street page), parked bikes |
| `stall_banh_mi()` | door + fwd * 14 + right * 8 | stall 1 |
| `stall_tra_da()` | door + fwd * 13 - right * 6 | stall 2, karaoke table at night |
| `intercoms()` | the lobby doors of BE6, BE2 (3963.8, -351.7) and BE7 (4014.9, -431.1): the point on each footprint nearest to the road, 1.2 m out | "Bấm chuông rồi chạy" |
| `room_origin()` | be6_center at y = 6 * 3.2 = 19.2 m, inside the tower shell | the room (13.3) |
| `keep_clear()` | every baked cinematic stage point within 60 m (from `NightRoads.cine_clear_points()`), radius 6 m | nothing may be placed inside |

Every position is passed through `FreeRoam.find_free_spot(centre, base_y, 6.0)` at build time, and
`tests/test_be6_site.gd` (new) asserts that each one stands on dry, reachable floor outside every keep-clear circle.
If the real footprint makes an offset land inside a building, the builder changes the offset in `BE6Site.gd` only, and
says so in the report.

### 2.7 HUD, tests and screenshots: the conventions every stream follows

- **HUD.** New on-screen elements claim a `HudSlots` slot: buff row TOP_LEFT order 3; "+N Cóc Vàng" toast TOP_RIGHT
  order 15; the prank, card and substory tick card and the near-miss popup are centre popups (not slot items) that never
  show during a mission hold. Text sizes follow the existing story column.
- **Headless tests.** One `tests/test_<system>.gd` per system, run with `bash tools/gdtest.sh`. They use temp paths for
  `Progress.path`, the story save and the unlock files. Detectors are tested by driving the real signals (for example
  `Pedestrian.take_hit` results, `WantedDirector.cleared`) on `tests/support/mayhem_world.gd` or `stub_roam.gd`.
- **Tuning.** Anything that changes a fight, a chase, a race or a class is re-run on the sloppy bot on Thường and Dễ, and
  the report gives the before and after fail means.
- **Screenshots.** Visual work is proven by before and after pairs taken with `bash tools/shots/run.sh` (rows in
  `tools/shots/shot_table.gd`, group `w8-<stream>`), written to `docs/shots/w8-<stream>/` in the MAIN checkout through
  `SHOTS_OUT`, never into git, and looked at by the builder. Night work reports mean brightness
  (`python tools/shots/contact.py`).
- **Perf.** A stream that adds anything to free roam runs `tests/test_mayhem_perf.gd` and `tests/test_bike_perf.gd` with
  its extras on (alone, on AC power) before its final report; the integrator runs them again after the merge.
- **Cinematic stages.** Nothing new may stand within 45 m of a baked cinematic stage unless the stream re-bakes and
  reruns the stage tests. Use `NightRoads.cine_clear_points()`; it is the rule the lamps already follow.
- **New `class_name` scripts and the autoloads.** A `--script` test compiles `class_name` scripts before the autoloads
  exist, so a new static class (`Progress`, `Perks`, `Interact`, the builders) must not name `GameFX`, `StageManager`
  or `StoryDirector` directly. Reach them through the tree, as `StoryDirector.study_ranks` does
  (`Engine.get_main_loop().root.get_node_or_null("StageManager")`), or through a preloaded script constant, as
  `StoryIntroCards` does. Images and sounds load through `GameFX.load_image_any` / `load_wav`, never from `res://`
  paths made global.

## 3. The economy: Cóc Vàng (CV)

### 3.1 The player's view

- The counter on the HUD finally moves. Finishing a mission, a side activity, a prank, a class or a substory shows
  "+N Cóc Vàng · <lý do>" under the counter and on the result card.
- Money buys food that heals and gives a short buff, bike upgrades, bus rides, clothes, prank tools and things for the
  room. Nothing needed to finish the story costs money.
- One run of the story cannot buy everything. A completionist can.

### 3.2 Sources

| Source | Pay | Count | Most it can pay once | Repeatable |
|---|---|---|---|---|
| Story mission rank (the 31 ranked beats of `StoryRank.MISSIONS`) | C 40 / B 70 / A 110 / S 160 | 31 | 4 960 | a better rank later pays the difference |
| Study stage win outside a class (`StageManager.RANK_COINS`, unchanged) | S 50 / A 30 / B 20 / C 10 | - | - | every win |
| Side activity, first time at a rank | C 100 / B 180 / A 280 / S 400 | 14 | 5 600 | later finishes: C 25 / B 45 / A 70 / S 100 |
| Prank (notebook, section 9) | 50 to 150 | 24 | 2 460 | no |
| Lost student card (11.3) | 25 | 30 | 750 | no |
| Every 5 cards returned to Chú Bảy | 100 | 6 | 600 | no |
| Substory (11.4) | 150 to 200 | 8 | 1 350 | no |
| Class level passed (7.2) | 50 + 25 x level, +25 on A, +50 on S; x1.5 when it is the day's "tiết chính" | 25 | about 3 900 | a passed level again: 30 |
| Ally rank gift (6.2) | 100 | 12 | 1 200 | no |
| Completion milestones 25 / 50 / 75 / 100 % (4) | 300 / 500 / 800 / 1 500 | 4 | 3 100 | no |
| Wanted escape | 40 per star lost by escaping | - | - | at most once per 5 minutes |
| Near-miss chain in free roam | x5: 10, x10: 25 | - | - | at most 100 per 10 minutes |
| Mission feats (17.9, Wave 11) | 30 | 93 | 2 790 | no |
| Photo spots (11.6, Wave 11) | 50 | 10 | 500 | no |

One-time total without the two Wave 11 rows: 23 920 CV.

Rules:
- Every payment goes through `Progress.earn` or `Progress.pay_once` (new, `scripts/progress/Payouts.gd` holds the
  tables as constants so there is one place to tune).
- A replayed mission (CHỌN CẢNH rewind) pays only the difference to a better rank. A skipped or Dễ-switched mission pays
  its rank like any other; ranks already reflect retries.
- Being busted costs nothing in money. At one star a caught player pays a 50 CV fine instead of the chore (10.3); with
  less than 50 CV the chore runs as today.

### 3.3 Sinks

| Sink | What | Prices | Total |
|---|---|---|---|
| Street food (12.1) | 13 dishes at 10 places (9 stalls and Cóc Mart 24h) | 5 to 50 | consumable |
| Bike garage, performance (12.2) | 3 lines x 3 tiers | 250 / 600 / 1 200 per line | 6 150 |
| Bike garage, looks (12.2) | 4 underglows x 200, 3 horns x 250, 5 paints x 300 | | 3 050 |
| Bus fare (12.3) | one ride between two stops you have found | 10 | consumable |
| Clothes shop (12.4) | 8 outfits, 6 accessories | 400 to 900, 100 to 150 | 5 800 |
| Đồ nghịch, the fun weapons (12.5) | 4 prank tools (2 more are earned) | 500 / 600 / 700 / 900 | 2 700 |
| Room decoration (13.3) | 16 items for sale (14 more are earned) | 100 to 700 | 4 400 |
| Emotes (9.5) | 3 for sale (3 more are earned) | 200 | 600 |
| Fine at one star (10.3) | | 50 | consumable |

One-time total: 22 700 CV.

### 3.4 Balance table

| Player | What they did | Earned | Share of the one-time sinks they can buy |
|---|---|---|---|
| Story only (about 2 hours) | 31 missions at a first-run mix (8 C, 14 B, 7 A, 2 S = 2 390), 4 classes (about 440), 2 ally gifts (200), about 300 spent on food | about 2 700 net | 12 %: for example tier 1 of all three bike lines (750), one tier 2 (600), one outfit (600), three room items (500) |
| Curious (4 to 5 hours) | the above, plus 8 side activities at B or A (about 1 840), 10 pranks (1 000), 12 cards and 2 returns (500), 3 substories (500), the 25 % milestone (300) | about 6 800 net | 30 % |
| Completionist | every one-time source at its best | 23 920 | everything (22 700) with about 1 200 left; with weaker ranks, a few repeat races close the gap at about 40 CV a minute |

Why these numbers: the upgrade a first-run player most wants (a bike tier) costs about three good missions; food before
every hard fight costs about a tenth of a run's income; the last garage tier (1 200) is a goal, not an impulse. The
tables live in `Payouts.gd` and `ShopData.gd` (new, 12). Tuning rule: the builder of Wave 9 stream shops plays the sloppy
story soak (`tests/soak_story.gd`) with payouts on and reports the wallet at each bed beat; the target curve is 300 to
500 CV per day on the main path. If it is outside 200 to 700, scale the mission table, not the prices.

### 3.5 Build notes

| | |
|---|---|
| Files | `scripts/progress/Payouts.gd` (new); the pay calls: `StoryDirector.record_rank` (story ranks), `StorySideActivities._on_done` (side), `MischiefBook` (pranks), `Collectibles`, `WantedDirector.cleared` listener in `Reactions.gd`, `RideFeel.gd` (chains) |
| Headless test | `tests/test_payouts.gd` (new): each source pays its table once; a replay pays the difference; the caps hold; the catch-up payment of 2.1 fires once |
| Screenshots | the "+N Cóc Vàng" toast under the counter in free roam and on a rank card, 1600x900 and 1920x1200 |
| Risks | a payout burst after a rewind (covered by `[paid]`); bike upgrades make side races easier (they rank against a fixed par: accepted as the power curve, and the missions swap in their own bike profile so they are not affected) |

## 4. The completion page: "Hồ sơ sinh viên"

### 4.1 The player's view

Phone tab 8, also a line on the main menu under KHÁM PHÁ CAMPUS ("Hồ sơ: hoàn thành 37 %"), also on the end summary.

```
HỒ SƠ SINH VIÊN
Hoàn thành 37 %   ·   Uy tín: Dân chơi khu phố
Mốc kế: 50 % (+500 Cóc Vàng, đèn gầm "Hồng neon")

Nhiệm vụ cốt truyện      31/31     hạng S: 4/31
Kết thúc                  2/6
Việc phụ                  6/14     hạng S: 2/14
Sổ tay nghịch ngợm        5/24
Thẻ sinh viên thất lạc   12/30
Chuyện bên đường          1/8
Lớp học                   4/25
Bạn bè                    3/12
Thực đơn                  6/13
Tiệm sửa xe               3/9
Trạm VèoBus               9/33
...
Năng lực đang có
  Phản đòn chuẩn (Vovinam cấp 3): cửa sổ phản đòn dài hơn 0,04 giây
  Mối ruột (Phúc bậc 1): quán vỉa hè giảm 20 %
Số liệu
  Đã chạy 41,2 km · Chuỗi sát nút dài nhất x7 · Dép trúng 58 người · Bị tóm 3 · Cắt đuôi 5 · Clip được 2,3k tim
```

A tap on a group row opens that group's list (the prank page, the card list with found and missing areas, the dish list).

### 4.2 Rules

- Each ticked item is one point. The percentage is points done over points registered, rounded down. A group counts
  only once its content has shipped: the stream that ships a group calls `Progress.register_group`, and a later slice
  calls it again with the larger total. So the page is always out of 100 % of what exists.
- Groups and their totals when all four waves have landed:

| Group id | Title | Total | Registered by |
|---|---|---|---|
| `story` | Nhiệm vụ cốt truyện | 31 (a beat with any rank) | W8 world |
| `story_s` | hạng S | 31 | W8 world |
| `ending` | Kết thúc | 6 | W8 world |
| `side` | Việc phụ | 14 (9 in Wave 8, 14 after Wave 10) | W8 world |
| `side_s` | hạng S | 14 | W8 world |
| `prank` | Sổ tay nghịch ngợm | 24 (8 in Wave 8) | W8 mischief |
| `card` | Thẻ sinh viên thất lạc | 30 | W8 world |
| `emote` | Emote | 6 | W8 mischief |
| `class` | Lớp học | 25 | W9 week |
| `ally` | Bạn bè | 12 | W9 allies |
| `dish` | Thực đơn | 13 | W9 shops |
| `garage` | Tiệm sửa xe | 9 | W9 shops |
| `stop` | Trạm VèoBus | 33 | W9 shops |
| `substory` | Chuyện bên đường | 8 | W10 world2 |
| `gag` | Trò vặt | 12 | W10 mischief2 |
| `wardrobe` | Tủ đồ | 14 | W11 shops2 |
| `toy` | Đồ nghịch | 6 (2 in Wave 8) | W8 mischief, raised by W11 shops2 |
| `decor` | Đồ trang trí phòng | 30 | W11 shops2 |
| `photo` | Điểm sống ảo | 10 | W11 move |
| `feat` | Thử thách nhiệm vụ | 93 | W11 story2 |

- **Uy tín** is the title of the page, nothing more: 0 % "Tân sinh viên", 10 % "Sinh viên chăm ngoan (trên giấy)",
  25 % "Dân chơi khu phố", 50 % "Trùm BE6", 75 % "Đại ca Thủ Đức", 100 % "Huyền thoại Cóc Vàng". This is the decision on
  the dangling "Uy tín +" of the old win banner: it becomes real as the completion title. The banner text
  `StoryDirector.result_title_for` shows "QUA MÔN!" and adds "Uy tín +N %" only when that result raised the percentage.
- **Milestones** (each once, `[done] milestone`): 25 %: 300 CV and the title; 50 %: 500 CV and the underglow
  `bike.underglow_pink` "Hồng neon"; 75 %: 800 CV and the outfit `outfit.huyen_thoai` "Áo khoác Đại ca"; 100 %: 1 500 CV,
  the bike paint `bike.paint_gold` "Vàng Cóc" and a gold toad for the room shelf (`decor.coc_vang`).
- Other streams add a block to the page with `ProfilePage.add_section(order, build_fn)` (for example the bag of 12.1),
  so nobody edits the page file.
- Stats are counted where the event already happens: kilometres in `RideFeel.gd` (bike distance at 1 Hz),
  `best_chain` from `PlayerBike.near_miss`, `dep_hits` from `WeaponDirector` hits with the dép, `busts` and `escapes`
  from `WantedDirector.busted` / `cleared`, `clip_likes` from 10.1.

### 4.3 Build notes

| | |
|---|---|
| Files | `scripts/progress/ProfilePage.gd` (new, the page and the group lists), `PhonePages` registration, `scripts/MainMenu.gd` (one label), `scripts/story/StoryEndSummary.gd` (one line "Hồ sơ: hoàn thành N %") |
| Headless test | `tests/test_profile_page.gd` (new): groups registered by a fake stream change the denominator; the percentage and the title thresholds; each milestone pays once; no emoji in any row (reuse the story text check) |
| Screenshots | the page at 0 %, a mid state and 100 % (seeded `Progress` files), phone open in story roam and in KHÁM PHÁ CAMPUS |
| Risks | a group registered with the wrong total freezes the page below 100 %: `test_profile_page` asserts every registered total against the content table it comes from |

## 5. The student week: "Ban ngày tự do" (Wave 9, stream week)

### 5.1 The player's view

On Days 1 to 6, after the morning scene, the day is theirs until they say it is night.

1. The morning card ends. The day chip reads "NGÀY 3 · CÒN 4 NGÀY" and under it "BAN NGÀY · Tối nay: Bến container".
   The world is the busy daytime city (full crowd and traffic), not the night.
2. The phone buzzes: tab **Hôm nay** lists the three ways to spend the day's one slot.

```
HÔM NAY · NGÀY 3 · CÒN 4 NGÀY
Tối nay: Bến container (anh Duy hẹn ở bến cạnh kênh)
Buổi ban ngày: CHƯA DÙNG

[1] ĐI HỌC          Tiết chính hôm nay: Lớp học (thưởng x1,5)
      Vovinam · cấp 2 · mở "Phản đòn chuẩn" ở cấp 3            [Chỉ đường] [Gọi xe ôm tới lớp]
      Lớp học · cấp 1 · mở "Chuyên cần"
      Đồ án · cấp 1 · làm ở nhà được                          [Làm luôn]
      Căn tin · cấp 1     Coi thi · cấp 1
[2] NHẮN BẠN        Phúc (bậc 1) · Chú Bảy (bậc 0) · Anh Duy (bậc 0) · Linh: chưa quen
[3] NGỦ TỚI TỐI

GPA tuần: 3,0 (2 buổi) · Học bổng cần 3,2 trên 4 buổi tốt nhất
```

3. They do one of the three:
   - **A class**: ride (or xe ôm, or bus) to the class marker on campus, or do "Đồ án" at home. One level of one class,
     60 to 90 s. A pass gives the level's perk, Cóc Vàng and a grade for the week's GPA.
   - **A hangout**: pick an ally in the phone. A 30 to 60 s chat scene plays inside the phone. The ally's rank goes up
     and an ability unlocks.
   - **Sleep**: the bed marker reads "[E] Ngủ tới tối". If the slot is unused it asks once: "Buổi hôm nay chưa dùng.
     Ngủ tới tối luôn?  [Enter] Ngủ   [Esc] Thôi".
4. After a class or a hangout a card shows the result with two buttons: "TỚI TỐI LUÔN" (default, [Enter]) and
   "ĐI CHƠI TIẾP". The second leaves them in the afternoon world (side activities, pranks, shops are free and cost no
   slot); night then comes from the bed marker or from "Chờ tới tối" in the phone.
5. Night falls with a one-second fade and the card "TỐI NGÀY 3". The pink beam of the night mission appears. From here
   the day is exactly what it is today.

Free roaming, side activities, pranks and shopping never cost the slot. Only a class and a hangout do.

### 5.2 Beat table changes (`scripts/story/StoryMissions.gd`)

A new beat kind `"free"` (add to `KINDS`). Six rows are inserted; each `dN_morning.next` now points at `dN_free`, and
`dN_free.next` is the day's old first mission beat. Day 0 (the prologue) and Day 7 (the countdown day) have no slot.

| Beat | day | tod | after_tod | next | Objective (HUD and phone) |
|---|---|---|---|---|---|
| `d1_free` | 1 | morning | sunset | `d1_stakeout` | Ban ngày tự do. Tối nay 8 giờ: gặp Mr.T ở cổng chính FPTU |
| `d2_free` | 2 | morning | sunset | `d2_chase` | Ban ngày tự do. Tối nay: anh Duy hẹn ở góc sảnh BE6 |
| `d3_free` | 3 | morning | sunset | `d3_sneak` | Ban ngày tự do. Tối nay: bến container cạnh kênh |
| `d4_free` | 4 | morning | noon | `d4_canteen` | Buổi sáng tự do. Trưa nay: Linh hẹn ở căn tin |
| `d5_free` | 5 | morning | sunset | `d5_stealth` | Ban ngày tự do. Tối nay: hầm server, anh Duy đợi ở sảnh BE6 |
| `d6_free` | 6 | morning | sunset | `d6_shop` | Ban ngày tự do. Tối nay: Trà Sữa Lọ |

**The week, beat by beat** (the night chains are the rows of the beat table in `missions.md`, section 1; they do not
change):

| Day | Morning | Daytime slot (tiết chính) | Night chain | Where the night starts | How the slot fits that day |
|---|---|---|---|---|---|
| 0 | wake, the race, the exam, the ride home | none: the prologue | midnight, the call, TOANG (rows 1-6) | BE6 | - |
| 1 | `d1_morning` | `d1_free` (Vovinam) | stake-out, chase, brawl, corridor, choice 1 (rows 7-14) | the FPTU main gate | a campus class leaves the player a short walk from the night marker, so the day costs one ride, not two; the dojo's level 1 is the melee lesson before the first brawl |
| 2 | `d2_morning` | `d2_free` (Đồ án) | bike chase, drift race, bridge walk, Sói Xám (rows 15-20) | the BE6 lobby corner | the night starts at home, so the home class or a hangout needs no ride; Anh Duy can be texted from today |
| 3 | `d3_morning` | `d3_free` (Lớp học) | sneak, gunfight, crates, forklift (rows 21-27) | the yard gate by the canal | the first gunfight is tonight: a class, then the bus or the xe ôm toward the canal |
| 4 | `d4_morning` | `d4_free`, a morning only (Căn tin) | the canteen at noon, the brawl at sunset, the night escape (rows 28-32) | the canteen | the canteen shift is in the same building as the noon mission; Linh can be texted from today |
| 5 | `d5_morning` | `d5_free` (Coi thi) | basement stealth, gunfight, the hack, choice 2, the katana (rows 33-38) | the BE6 lobby corner | home again at night; the typing perks pay off in tonight's hack |
| 6 | `d6_morning` | `d6_free` (any class) | tea shop, back room, boat, choice 3 (rows 39-45) | Trà Sữa Lọ by the canal | the last slot: the GPA line says exactly what one more class would do |
| 7 | `d7_morning` at dawn | none: the 08:00 countdown | the tower and the hearing (rows 46-56) | the BE6 lobby corner | - |

Row shape: `{"day": N, "title": "Ban ngày tự do", "kind": "free", "tod": "morning", "after_tod": "sunset", "anchor":
"be6_bed", "next": ..., "tonight": "<title of the next beat>", "objective": ..., "texts": [...]}`.

- **Texts.** The appointment text of the day's first mission beat moves to the free beat, so the player knows the
  night's plan in the morning (for example Mr.T's "8 giờ tối ra cổng chính trường gặp thầy" moves from `d1_stakeout`
  to `d1_free`). The day-start texts already on the `dN_morning` beats stay there. `d1_free` gains one new text from
  Mr.T: "Hội đồng kỷ luật xem cả bảng điểm tuần này đó em. Ban ngày cứ đi học cho đàng hoàng, tối mình tính."
- **Chain.** `StoryChapters.chain()` follows `next`, so the new beats appear in order with no other change.
- **Cold open.** Stream hearing adds one more beat at the very front, `d0_cold` (17.3); `StoryMissions.FIRST` becomes
  `"d0_cold"`.

### 5.3 Rules

- **Slot state** lives in the story save: `week.slots[N]` is `""` (unused), `"class:<id>:<level>:<rank>"`,
  `"ally:<id>"` or `"sleep"`, written only by `StoryDirector.use_slot(kind, id, info)` (new). One slot per free
  beat. Re-entering a used slot is refused with "Hôm nay đã dùng buổi ban ngày rồi".
- **Time of day.** The free beat starts at its `tod` ("morning"). Using the slot sets `after_tod` ("sunset"; on Day 4
  "noon") through `FreeRoam.set_time_of_day`. Ending the beat enters `next`, whose own `tod` applies as today.
- **Ending the beat**: `StoryDirector.end_free_beat()` (new) = `complete_step(step)`. It is called by the bed marker,
  by "Chờ tới tối" in the phone, and by "TỚI TỐI LUÔN" on the result card. The player stays where they stand; the bike
  stays where it is parked.
- **Markers.** `StoryRoam.MARKER_KINDS` gains `"free"`: the bed marker at `be6_bed` with the label "Ngủ tới tối" (on
  Day 4: "Ngủ tới trưa"). The class markers come from `StoryClasses` (7.1). No pink story beam shows during a free
  beat: the day has no single objective. The objective line shows the nearest thing the player picked in the phone
  (a class), with its distance (Wave 7 guidance), or the "Tối nay" line.
- **Classes while not in a free beat**: the class markers are hidden at night and during missions. In KHÁM PHÁ CAMPUS
  and on free days after an ending every class is open at any time and uses no slot (7.1).
- **Wanted, missions, cinematics**: a class or a hangout cannot start while wanted, mounted, or with a cinematic
  playing (the same checks as `StoryRoam.start_marker`).
- **Travel.** `StoryTravel.skip_state()` (Wave 7) is extended with an optional target: the picked class marker counts
  as a trip-skip destination under the same rules (zone known, not wanted, farther than `MIN_SKIP_M`). The Day 0 race
  already marks the campus as ridden, so "Gọi xe ôm tới lớp" works from Day 1.
- **GPA.** `StoryWeek` (new, `scripts/story/StoryWeek.gd`, static): `POINTS = {"S": 4.0, "A": 3.5, "B": 2.5, "C": 1.5}`,
  `SESSIONS = 4`, `NEED = 3.2`. `gpa(week)` = the sum of the best four class grades of this run divided by four
  (a missing session counts 0). Only classes passed in a story slot count. A failed class can be retried at once; the
  slot is used only by a pass, so leaving after a fail keeps it.
- **Tiết chính** (the class of the day, x1.5 Cóc Vàng): Day 1 Vovinam, Day 2 Đồ án, Day 3 Lớp học, Day 4 Căn tin,
  Day 5 Coi thi, Day 6 any class. It only changes the pay.
- **Day report.** The morning card of the next day (`StoryDayCard`) gains one line about yesterday: "Hôm qua: Vovinam
  cấp 2 · hạng A", "Hôm qua: đi chơi với Linh" or "Hôm qua: ngủ nướng".

### 5.4 Save format and migration

`StoryDirector.to_dict()` gains one key; `from_dict()` reads it with tolerant defaults, as it does for `ranks`:

```gdscript
"week": {
    "slots":    {1: "class:vovinam:1:A", 2: "ally:phuc", 3: ""},      # day -> use
    "classes":  [{"day": 1, "id": "vovinam", "level": 1, "rank": "A"}],  # passed in a slot, this run
    "hangouts": ["phuc"],                                              # this run
    "retake":   false,                                                 # Linh rank 3, used this run
    "revive_day": -1,                                                  # Phúc rank 3, the day it was last used
}
```

- `SAVE_VERSION` goes from 1 to 2. `read_save` no longer refuses an older version: it runs
  `StoryDirector.migrate_dict(d, from_version)` (new), a chain with one step today.
- `migrate_v1_to_v2`: adds the default `week`; sets `flags["legacy_f_rule"] = true` (7.5). Nothing else changes: a
  version 1 save keeps its step. A save at `dN_morning` flows into `dN_free` because `next` changed; a save already at
  or past the day's first mission simply has no slot that day. `StoryMissions.MIGRATE` needs no new entry.
- A save from a newer build than the game knows goes down Wave 7's "other-version save" path (kept copy, clear message).
- The global progress (class levels, ally ranks, perks) is in `profile.cfg` (2.1) and is not part of the story save.

### 5.5 CHỌN CẢNH

- `StoryChapters.REPLAY_KINDS` gains `"free"`: each "Ban ngày tự do" is a row, so a player can rewind to a day's slot
  and spend it differently.
- `StoryChapters.INSERTED` gains `"d1_free": "d1_stakeout"`, `"d2_free": "d2_chase"`, `"d3_free": "d3_sneak"`,
  `"d4_free": "d4_canteen"`, `"d5_free": "d5_stealth"`, `"d6_free": "d6_shop"` (and `"d0_cold": "d0_wake"` from stream
  hearing). An unlock file from before this wave then lists the new beats as reached, and `derived_snapshot` rebuilds
  their state from the next beat's snapshot. `derived_snapshot` gets one more rule for a `"free"` beat: the slot of
  that day is set to `""` and class entries of that day are dropped, so the rewound day really is unspent.
- A rewind restores `week` with the rest of the snapshot. It never lowers anything in `profile.cfg`.
- Row label: "Ban ngày tự do" plus the use, for example "Ban ngày tự do · Vovinam cấp 2".

### 5.6 Free days after an ending: "CHƠI TIẾP SAU KẾT"

A finished save cannot be continued today (`StoryDirector.continue_story` refuses it). New main-menu entry, shown when
a finished save exists: "CHƠI TIẾP SAU KẾT  (ngày tự do: lớp học, bạn bè, việc phụ)".

- It loads the finished save into story roam with a synthetic beat `free_day` (built by `StoryMissions.beat` the way
  `dN_locked` is: kind `"free"`, no `next`, title "Ngày tự do"). `StoryDirector.continue_free_days()` (new).
- A free day is: morning with one slot (class or hangout; no GPA is counted), evening, night, and the bed, which starts
  the next free day after a 3 s card "NGÀY TỰ DO N". There is no mission, no caller, no night scare unless "Sự kiện
  rùng rợn ngẫu nhiên" is on. Everything else (side activities, pranks, shops, collectibles) is open.
- The save keeps its `ending` and gains `flags["free_days"] = N`. TIẾP TỤC on the menu stays hidden for it; the new
  entry replaces it. A new story still asks to overwrite.

### 5.7 How "7 days to clear my name" survives free time

1. The countdown never leaves the screen: the day chip keeps "CÒN M NGÀY", and adds the night's appointment.
2. The day is the other half of the same deadline, not time off. Mr.T says so on Day 1 (the transcript is read at the
   hearing), ending F is keyed to the week's GPA (7.5), and the allies' abilities are what makes the nights easier.
3. The slot is one decision of two to four minutes. Night comes when the player says so, and the default button after
   the activity is "TỚI TỐI LUÔN". Nobody waits for a clock.
4. Sleeping the day away is allowed and costs only the opportunity. The next morning card says "Hôm qua: ngủ nướng".
5. The stalker is awake by day: on Days 3 and 5, after a class, "Số lạ" texts "Học hành chăm chỉ nhỉ. Còn N ngày."
   (a text only; nothing jumps).
6. Day 7 has no slot.
7. Six slots cannot hold twelve hangouts and four good classes: the week forces a choice. Nothing is lost for good,
   because progress is global and the free days of 5.6 exist.

### 5.8 Build notes

| | |
|---|---|
| Files | `scripts/story/StoryMissions.gd` (rows, kind), `StoryDirector.gd` (`week`, `end_free_beat`, `use_slot`, `migrate_dict`, version 2, `continue_free_days`, `day_chip_text`), `StoryRoam.gd` (kind `"free"` in `run_step`, `refresh`, `start_marker`; the bed label), `StoryChapters.gd` (`REPLAY_KINDS`, `INSERTED`, `derived_snapshot`), `StoryDayCard.gd` (yesterday line), `StoryTravel.gd` (target), `MainMenu.gd` (the new entry), new `StoryWeek.gd`, `StoryClasses.gd`, `TodayPage.gd` (phone tab 2) |
| Headless tests | `tests/test_story_week.gd` (new): the chain order for all six days; slot rules; GPA arithmetic; a save round trip; a version 1 save migrated at a morning beat, at a mission beat and at a bed beat; the chapter list has the six rows and an old unlock file opens them; a rewind restores `week` and leaves `profile.cfg` alone; free days start from a finished save. `tests/test_story_full.gd` and `tests/soak_story.gd` walk the new chain (their bot sleeps every day, then a second pass uses every slot). `tests/test_chapter_select.gd` extended |
| Screenshots | the "Hôm nay" tab on Days 1, 4 and 6; the day chip in the daytime; the result card with its two buttons; the "TỐI NGÀY N" card; CHỌN CẢNH with the new rows; the free-day menu entry |
| Risks | the highest of the four waves: the beat chain, the save and the chapter select all change. Mitigations: version 1 saves are never remapped, only extended; every existing story day test must pass unchanged with a bot that sleeps; the stream runs alone on these files |

## 6. Allies (Wave 9, stream allies)

### 6.1 The player's view

- Four people text the hero. Each has three closeness ranks ("bậc"), shown in the phone as "Phúc · bậc 2/3".
- A hangout is a chat scene in the phone: 8 to 12 short bubbles typed with the blip voice, one reply choice of two
  options (flavour only: both answers rank up), then the card "THÂN HƠN: PHÚC · BẬC 2" and the new ability
  "MỞ NĂNG LỰC: Hóng hớt". No travel, no 3D staging, no cinematic bake.
- Ranks are global (2.1): a second story run continues where the first stopped, and the ally greets an old friend.
  Each rank also pays a 100 CV gift ("lì xì").

Who can be texted when (the story introduces them on these days):

| Ally | From | Voice | Blocked when |
|---|---|---|---|
| Phúc | Day 1 | best friend, lives on instant noodles and the energy drink "Quái Thú"; catchphrase "Ổn, tin tao." just before it goes wrong | from Day 2 on if choice 1 was "report": the thread shows "Phúc đã xem." and nothing else, for the rest of that run |
| Chú Bảy | Day 1 | the gate guard, half asleep; texts in capitals without accents ("CHAU OI CHU BAY DAY"); owner of the shiba Lu | - |
| Anh Duy | Day 2 | jargon with a "(Dịch: ...)" line that gets shorter and more honest | - |
| Linh | Day 4 | class monitor; grades everything out of 10 ("7 điểm. Trừ 3 vì trễ.") | - |

In free days after an ending all four are open. Linh from Day 4 means three slots (Days 4, 5, 6) for three ranks: a
player who wants all of Linh in one run gives her the back half of the week.

### 6.2 The twelve ranks

Abilities are small on purpose (the cap rule of 2.2). The keys are read through `Perks`.

| Ally · rank | Scene | What happens (one joke each) | Reply choice | Ability | Effect (Perks key) |
|---|---|---|---|---|---|
| Phúc 1 | "Mì gói lúc nửa đêm" | Phúc swears instant noodles cooked in Quái Thú are "đỉnh nóc". They are not. He knows every stall owner in three wards. | "Nghe ghê quá" / "Cho tao thử" | **Mối ruột** | street food costs 20 % less (`stall_price` x0.8) |
| Phúc 2 | "Hóng biến" | Fourteen messages in a row about the class group chat: someone sold a "tool" that turned out to be a pocket calculator. | "Tóm tắt giùm" / "Kể tiếp" | **Hóng hớt** | lost cards and pranks not yet done show on the radar within 80 m (`collect_radar_m` 80) |
| Phúc 3 | "Xin lỗi mày" | He apologises for buying the tool, in his own way: "Tao nợ mày một mạng. Trả bằng lon Quái Thú được không?" | "Được" / "Hai lon" | **Chí cốt** | once per story day, when the hero would fail a mission by going down, Phúc's can lands: up again with 40 HP (`revive_per_day` 1). The rank still counts it as one fail |
| Linh 1 | "Chấm điểm" | She grades the hero's detective work. "Rình bãi xe: 6/10. Trừ 4 vì hắt xì." Then she sends photos of her notes. | "Oan quá" / "Cho xin vở" | **Vở ghi của Linh** | in any class, the first mistake of the session does not count (`class_free_miss` 1) |
| Linh 2 | "Ôn thi kiểu Linh" | Three flash questions by text. Any answer is accepted and graded: "Sai. Nhưng tự tin. 8/10." | two silly answers per question | **Nhắc bài** | QTE windows 15 % longer (`qte_window` x1.15) and the three big choices get 5 more seconds (`choice_time` +5) |
| Linh 3 | "10 điểm" | She admits she once gave a 10: "Lúc mày không bỏ chạy ở căn tin." Offers to tutor. | "Ghi lại làm bằng chứng" / "Cảm ơn Linh" | **Kèm cặp** | once per week one class may be retaken and the better grade counts for the GPA (`class_retake`); class pay +20 % |
| Anh Duy 1 | "Onboarding" | He explains his "stack". The Dịch lines shrink: "(Dịch: Anh giỏi.)", "(Dịch: Anh đói.)" | "Dạ" / "Dịch giùm em câu vừa rồi" | **Trace** | in stealth missions guards show on the radar and keep a rim through walls within 20 m (`stealth_radar`) |
| Anh Duy 2 | "Standup 3 giờ sáng" | He is "refactoring" the ward's street cameras for fun. | "Anh ngủ đi" / "Cho em xem với" | **Camera phường** | while wanted, the search circle and the pursuers show on the radar, and stars are lost 20 % sooner (`wanted_radar`, `wanted_lose` x0.8) |
| Anh Duy 3 | "Postmortem" | Why he left his start-up: the old CTO paid in "equity 0,01 %". He will not say the name yet. | "Ai vậy anh" / "0,01 % của gì" | **Hotfix** | in typing missions one typo per mission does not break the combo, and the hack clock gets 10 s more (`typo_shield` 1, `hack_time` +10) |
| Chú Bảy 1 | "CHAU OI" | He has just learned to text and sends nine "photos" of Lu: "[hình: một ngón tay]", "[hình: cái đuôi, mờ]". | "Đẹp quá chú" / "Chú che ống kính rồi" | **Người nhà** | on campus the first star is only a telling-off (guards do not chase) and fades twice as fast (`campus_star1_safe`) |
| Chú Bảy 2 | "Lu đi học" | Lu's certificate from obedience school: "TOT NGHIEP LOAI KHA". He teaches the whistle. | "Lu giỏi" / "Loại khá thôi hả chú" | **Chó Lu** | a new item in the prank wheel, "Còi gọi Lu": Lu follows for 90 s on foot outside missions and head-butts the first pursuer who reaches the hero (stunned 3 s); 5 minutes to recharge (`dog_follow`) |
| Chú Bảy 3 | "Thời của chú" | He was the ward's fastest rider. "XE DO CON 11 KY TRA GOP" comes back as a callback. | "Chú đua với con không" / "11 kỳ luôn" | **Đồ nghề của chú** | hold [F] one second to have the bike brought to you when not wanted and not in a mission (`bike_summon`); the garage costs 15 % less (`garage_price` x0.85) |

Writing rules for the builder who writes the bubbles from these gists: at most 60 characters per bubble, one joke per
scene, no real people or brands, nothing that reads as a new story fact except Anh Duy 3 (which foreshadows Za Mẫn
without the name). Chú Bảy's unaccented capitals are a joke about him, kept short enough to read.

### 6.3 Rules and data

- `StoryAllies` (new, `scripts/story/StoryAllies.gd`): `IDS = ["phuc", "linh", "duy", "bay"]`,
  `rank(id)` = `Progress.level("ally." + id)`, `available(id, director) -> String` ("" or the reason),
  `start(id)`, signal `finished(id, new_rank)`.
- `AllyScenes.gd` (new): the twelve scripts as data, each `[[speaker, text], ...]` plus one choice.
- `PhoneChat.gd` (new): plays a script inside the phone's "Tin nhắn" thread (bubbles appear one by one with the
  existing blip voice and typing speed; [E] or a click advances; [Esc] hold skips to the end, the rank still counts).
- A hangout: checks `available`, sets `week.slots[day] = "ally:<id>"`, appends to `week.hangouts`, plays the scene,
  `Progress.set_level("ally.<id>", n)`, `Progress.unlock("ally.<id>_<n>")` (the Perks source), pays 100 CV, shows the
  card, then the two buttons of 5.1.
- Morning invitation: on each free beat the ally with the lowest rank who is available sends one short text ("Rảnh
  không? Nhắn tao." in their voice), so the option is discovered without opening the phone tab.

### 6.4 Build notes

| | |
|---|---|
| Files | new `StoryAllies.gd`, `AllyScenes.gd`, `PhoneChat.gd`; `StoryPhone.gd` (the chat player in the thread view, `SENDER_COLORS` gains Linh and Chú Bảy); `Perks.TABLE` rows; the read lines of 7.4 |
| Headless tests | `tests/test_story_allies.gd` (new): availability by day and by choice 1; a hangout uses the slot and raises the global rank; ranks survive a new story; each scene has 8 to 12 bubbles, one choice, no emoji, no line over 60 characters; each ability's key reads back through `Perks` |
| Screenshots | one chat scene mid-way, the rank card, the "Hôm nay" ally row in each state (bậc, chưa quen, đã xem) |
| Risks | "Chí cốt" and "Hotfix" touch mission difficulty: run the brawl and hack sims with the perk on, and keep Thường at or above 0.7 fails mean |

## 7. Classes, levels, perks and ending F (Wave 9, streams week, class, dojo)

### 7.1 Classes in the world

The study stages stop being a separate mode. Five of them are classes with five levels each; Màn 1 is an event with
medals; Màn 2's run is a short event (8.2).

| Class id | Name on the marker | Stage | Marker place (`FPTUCampusBuilder` locators) | At home |
|---|---|---|---|---|
| `vovinam` | Võ đường Vovinam | Màn 4, redone (8.4) | the pitch, `pitch_center_local` | no |
| `lop_hoc` | Lớp học (điểm danh) | Màn 3, redone (8.3) | the atrium door, `atrium_door_local` | no |
| `do_an` | Đồ án Capstone | Màn 6 (8.6) | the same door at night in KHÁM PHÁ; in the story: the laptop in the room, or "[Làm luôn]" in the phone within 60 m of `BE6Site.door()` | yes |
| `can_tin` | Ca phụ căn tin | Màn 5 (8.5) | `canteen_center` | no |
| `coi_thi` | Trợ giảng coi thi | Extra (8.7) | room 311's courtyard face, `room311_center` | no |

- **Marker.** A cyan class pillar (cyan is the "zone" colour of `Readability`; pink stays the story's) with a label:
  "VÕ ĐƯỜNG VOVINAM · cấp 2/5 · [E] Vào học". Built by `StoryClasses` (new, `scripts/story/StoryClasses.gd`), a child
  of `StoryRoam` in the story and of `FreeRoam` in KHÁM PHÁ CAMPUS, where it replaces the old stage hotspots of
  `FreeRoam._build_hotspots` for these five stages. The Màn 1 hotspot at the BE6 plaza and the Màn 2 hotspot stay as
  events (8.1, 8.2).
- **Start.** [E] runs `StoryDirector.launch_class(id)` (new), modelled on `launch_stage_beat`: it sets
  `StageManager.story_context = {"class": id, "level": L, "beat": step, "win_xf": xf, "fail_xf": xf}` and changes to the
  stage. The stage reads the level from `StageShell.level()` (8.0). In KHÁM PHÁ CAMPUS the same call works with no beat.
- **Level played.** A session plays level `min(Progress.level("class.<id>") + 1, 5)`. In KHÁM PHÁ CAMPUS and on free
  days the marker also lets the player pick any passed level for practice ([Q] / [E] on the entry card).
- **Result.** `StageManager.report_stage_result` forwards to `StoryDirector.on_class_result` (new) when
  `story_context` has `"class"`: on a pass (rank C or better) it raises `Progress.set_level`, unlocks the level's reward,
  pays (3.2), and, inside a story slot, records the grade in `week.classes` and uses the slot. A fail offers "THỬ LẠI"
  and "VỀ" on the shell's card; leaving without a pass does not use the slot.

### 7.2 Levels and what each one gives

Each level changes a rule, never only the speed (the per-stage tables are in section 8). Rewards alternate: levels 1,
3 and 5 give a perk; levels 2 and 4 give Cóc Vàng and an item for the room.

| Class | Level 1 | Level 2 | Level 3 | Level 4 | Level 5 |
|---|---|---|---|---|---|
| Vovinam | perk **Lên đai** | poster "Đai vàng" | perk **Phản đòn chuẩn** | bao cát treo phòng | perk **Đòn chân số 21** |
| Lớp học | perk **Chuyên cần** | bảng tên lớp trưởng | perk **Tỉnh ngủ** | đồng hồ báo thức 6 cái | perk **Mắt cú vọ** |
| Đồ án | perk **Gõ mười ngón** | bàn phím cơ | perk **Chạy deadline** | màn hình thứ hai | perk **Senior** |
| Căn tin | perk **Khách quen căn tin** | tạp dề căn tin | perk **No lâu** | tủ lạnh mini | perk **Bụng thép** |
| Coi thi | perk **Tay máy vững** | thẻ giám thị | perk **Biên bản gọn** | camera giả gắn trần | perk **Uy tín phòng thi** |

Pay per pass: 50 + 25 x level, +25 on A, +50 on S, x1.5 for the day's tiết chính (3.2).

### 7.3 The fifteen class perks

| Perk (source id) | What the player reads | Perks key and value |
|---|---|---|
| Lên đai (`perk.vovinam_1`) | Đòn kết liễu [E] mạnh hơn | `finisher_dmg` +10 (35 to 45) |
| Phản đòn chuẩn (`perk.vovinam_3`) | Cửa sổ phản đòn dài hơn 0,04 giây | `counter_window` +0.04 |
| Đòn chân số 21 (`perk.vovinam_5`) | Kẻ địch cuối của mỗi trận bị hạ bằng đòn kẹp cổ số 21; quật mạnh hơn | `finisher_21` on; `throw_dmg` +6 (14 to 20) |
| Chuyên cần (`perk.lop_hoc_1`) | Mỗi buổi học đậu được thêm 30 Cóc Vàng | `class_bonus_cv` +30 |
| Tỉnh ngủ (`perk.lop_hoc_3`) | Chạy nước rút lâu hơn 25 % | `sprint_time` x1.25 |
| Mắt cú vọ (`perk.lop_hoc_5`) | Khi lén, vạch "sắp bị thấy" đầy chậm hơn 15 % | `stealth_detect` x0.85 |
| Gõ mười ngón (`perk.do_an_1`) | Từ ngắn (4 ký tự trở xuống) gây thêm 20 % sát thương khi gõ | `typing_short_dmg` x1.2 |
| Chạy deadline (`perk.do_an_3`) | Đồng hồ ở các màn gõ phím dài hơn 8 % | `typing_time` x1.08 |
| Senior (`perk.do_an_5`) | Thanh tập trung (bullet time) đầy nhanh hơn 20 % | `focus_refill` x1.2 |
| Khách quen căn tin (`perk.can_tin_1`) | Đồ ăn hồi thêm 20 % máu | `food_heal` x1.2 |
| No lâu (`perk.can_tin_3`) | Hiệu ứng đồ ăn kéo dài thêm 50 % | `buff_time` x1.5 |
| Bụng thép (`perk.can_tin_5`) | Máu tối đa +15 | `max_hp` +15 |
| Tay máy vững (`perk.coi_thi_1`) | Giữ máy ảnh ổn định nhanh hơn 25 % | `photo_steady` x0.75 |
| Biên bản gọn (`perk.coi_thi_3`) | Lao động công ích ngắn còn 80 giây | `service_time` x0.67 |
| Uy tín phòng thi (`perk.coi_thi_5`) | Vòng tìm kiếm của bảo vệ nhỏ hơn 15 % | `wanted_search` x0.85 |

### 7.4 Where the keys are read (Wave 9 stream allies adds these lines; one line each)

| Key | Read in | Sources |
|---|---|---|
| `finisher_dmg`, `finisher_21` | `PlayerCombat._start_finisher` (`CombatData.FINISHER_DMG`) | Vovinam 1, 5 |
| `counter_window` | `CombatData.perfect_block_s()` (Wave 7) | Vovinam 3 |
| `throw_dmg` | `PlayerCombat._start_throw` (`CombatData.THROW_DMG`) | Vovinam 5 |
| `max_hp` | `PlayerCombat.setup` / fight start (`CombatData.PLAYER_HP`) | Căn tin 5, Cơm tấm |
| `melee_dmg`, `dmg_taken`, `regen_rate` | `PlayerCombat.strike_tier` damage, `PlayerCombat.receive_attack`, `CombatData.REGEN_RATE` | food buffs (12.1) |
| `sprint_time`, `stamina_regen` | the sprint stamina constants of `ThirdPersonController` (not in `MissionChase` or the night escape, which set their own) | Lớp học 3, food |
| `stealth_detect`, `stealth_radar` | the detection meter of the stealth missions (`MissionStakeout`, `MissionYardSneak`, `MissionBasementStealth`, `MissionTowerStealth`, `MissionBackroom`; `StoryMission.sees_player` is their shared helper) and their radar blips | Lớp học 5, Anh Duy 1 |
| `typing_short_dmg`, `typo_shield` | `TypingCore.damage`, the combo reset of `StoryHack` and `Stage6_CapstoneBoss` | Đồ án 1, Anh Duy 3 |
| `typing_time`, `hack_time` | the clocks of `MissionHack`, `MissionTowerTyping` | Đồ án 3, Anh Duy 3 |
| `focus_refill` | `BulletTime.REFILL` | Đồ án 5, Chích Dâu |
| `food_heal`, `buff_time`, `stall_price`, `garage_price` | `Buffs.eat`, `ShopUI.price` (12) | Căn tin 1, 3, Phúc 1, Chú Bảy 3 |
| `photo_steady` | the steady timer of `MissionStakeout` | Coi thi 1 |
| `service_time` | `CommunityService.TIME_S` | Coi thi 3 |
| `wanted_search`, `wanted_lose`, `wanted_radar`, `campus_star1_safe` | `WantedDirector.SEARCH_R`, `LOSE_S`, the radar blips, the one-star response on campus | Coi thi 5, Anh Duy 2, Chú Bảy 1 |
| `qte_window`, `choice_time` | `SwordQTE` windows, `StoryChoice.TIMEOUT` | Linh 2 |
| `class_free_miss`, `class_bonus_cv`, `class_retake` | `StageShell.free_misses()`, `Payouts.class_pay`, `StoryWeek` | Linh 1, Lớp học 1, Linh 3 |
| `revive_per_day` | `StoryMission.fail` (once per story day, never in a boss's last phase retry loop twice) | Phúc 3 |
| `collect_radar_m` | the radar blips of `Collectibles` and `MischiefBook` | Phúc 2 |
| `dog_follow`, `bike_summon` | `PrankWheel`, `FreeRoam` (hold [F]) | Chú Bảy 2, 3 |
| `bike_top_speed`, `nitro_time`, `drift_charge` | the free-roam bike only: `FreeRoam._build_bike` after `apply_speed_profile(PlayerBike.OWNER_PROFILE)`, `PlayerBike.NITRO_FULL_S`, `drift_charge_mult` | garage (12.2) |
| `nitro_charge` | `PlayerBike` drift and near-miss charge | Cà phê sữa đá |

Missions that swap in their own bike profile (`BikeChase`, `DriftDuel`) keep doing so, so bike upgrades never reach a
tuned mission. Every sim sets `Perks.enabled = false`.

### 7.5 Ending F, re-keyed and shown

- **Old rule:** ending A plus best rank S in stages 3, 6 and 7, read from `progress.cfg`, shown nowhere in the game.
- **New rule: "Học bổng".** Ending A's conditions, plus a week's GPA of 3.2 or more over the best four classes passed
  in this run's daytime slots (5.3). In practice: four classes, three of them at A or better. That leaves two of the six
  slots for friends, and it is decided inside the story, not in another menu.
- **Legacy.** A version 1 save migrated by 5.4 carries `flags["legacy_f_rule"]`: for that run either rule gives F, so
  nobody who earned the three S ranks loses the ending they were working toward.
- `StoryDirector.evaluate_ending(state)` reads `state["week"]` and `state["legacy_f"]`;
  `StoryDirector.f_rule_text()` (new) returns the line the UI shows, so the rule has one source.
- **Where the player sees it:**
  - the "Hôm nay" tab, every day: "GPA tuần: 3,0 (2 buổi) · Học bổng cần 3,2 trên 4 buổi tốt nhất";
  - the morning card from Day 2: "Buổi học: 2/4 · GPA 3,0";
  - Mr.T's text on `d1_free` (5.2) and a second one the first time the GPA passes 3.2: "Bảng điểm đẹp đó em. Giữ vậy
    tới phiên họp là thầy đề xuất học bổng.";
  - the end summary, on ending A: a block "HỌC BỔNG: còn thiếu 0,3 điểm GPA (3 buổi, cần 4)" (17.4);
  - the KẾT THÚC tab's hint for F: "Kết F: đi học đủ 4 buổi trong tuần, GPA từ 3,2".
- **Tuning.** Rank thresholds of every class level are set so the sloppy bot gets B on most runs and A on a clean run
  (section 8 gives starting numbers). The builder reports the bot's grade spread per class level; F must be reachable by
  the bot's clean profile on a first week and not by its sloppy profile.

### 7.6 Build notes

| | |
|---|---|
| Files | new `StoryClasses.gd`, `StoryWeek.gd`; `StoryDirector.gd` (`launch_class`, `on_class_result`, `evaluate_ending`, `f_rule_text`), `StageManager.gd` (`report_stage_result` forwards a class result; the stage hub list loses the five classes), `FreeRoam._build_hotspots` (classes replace five hotspots), `Perks.TABLE`, the read lines of 7.4 |
| Headless tests | `tests/test_classes.gd` (new): each class starts at the right level from its marker in the story and in KHÁM PHÁ; a pass raises the level, unlocks the reward and pays once; a fail leaves the slot; `tests/test_story_endings.gd` extended: GPA cases around 3.2, the legacy rule, C / E / B / D unchanged; `tests/test_perks.gd` (new): every key of 7.4 returns the neutral value with no source and the table value with one |
| Screenshots | the five class markers by day, an entry card, a class result on the shell card with its perk line |
| Risks | perks touching tuned numbers (cap rule of 2.2, sims with perks off as baseline and one pass with all on); the old stage hub and `tests/test_story_stages.gd` assume stages 3, 6, 7 |

## 8. The study stages, one by one

### 8.0 One shell for every stage: `StageShell` (new, `scripts/stage/StageShell.gd`; Wave 9 stream class)

Every stage calls the same small helper instead of its own modal:

- `StageShell.level() -> int` (1 to 5; 1 outside a class), `StageShell.easy() -> bool` (`Difficulty.easy`),
  `StageShell.free_misses() -> int` (`Perks.add("class_free_miss")`).
- `StageShell.finish(stage_id, {"score", "rank", "lines": [[label, value, next_rank_need]], "won"})`: reports through
  `StageManager.report_stage_result`, then shows the story's rank card (`StoryRankCard`, Wave 7 version: framed, holds
  for a key, positive headline) with one line per criterion and what the next rank needs. A class adds "Lên cấp 3",
  the reward line ("MỞ NĂNG LỰC: Phản đòn chuẩn") and the GPA line.
- `StageShell.impact(node, tier)`: the story's `Impact` recipe for the few hits a stage has (a Vovinam strike, a spill,
  a boss hit, a booking).
- Retry is instant from the card ([Enter] or [R]).
- The old per-stage paragraph modals and the Vice banner stacking in `StageManager._apply_result_card` are retired for
  stages that use the shell.

### 8.1 Màn 1: the ride from BE6 (polish; Wave 8 stream ride)

Stays the Day 0 opener and a replayable event at the BE6 plaza hotspot ("ĐUA TỚI TRƯỜNG · kỷ lục: Bạc").

| Change | Rule |
|---|---|
| Three legs with checkpoints | split the clock at two of the existing gates of `RoadEvents._build_checkpoints` (after the Rạch Hầm bridge; at the start of D2B). Running out of time restarts the current leg with that leg's budget, in under 2 s. The rank counts the retries (Wave 8 build: -200 points each); the restart puts the race clock back to the leg's start, so the failed try's seconds are not counted |
| Day 0 cannot hard-fail | in the story beat `d0_race`, a third time-out on the same leg lets the player through as rank C with Phúc's text "Trễ thì trễ, tới là được!" |
| The real bike | the stage uses `PlayerBike.OWNER_PROFILE` with nitro (`set_nitro_enabled(true)`) instead of `STAGE_PROFILE`. `RoadManager.STAGE_TIME` and the set-piece distances of `RoadSetPieces` (`bus_trigger_m`, `stall_gap`, `jam_gap`) are retuned for the higher speed. Start value: 300 s becomes 215 s (the old budget scaled by 22.5 / 33.3, plus 6 %), then tune |
| A 10 s warm-up | the first 120 m are untimed: one prompt at a time, each cleared by doing it: "[W] ga", "[Space] giữ để drift ở khúc cua", "lách sát xe để cộng giờ" at a parked bus and one slow oncoming bike |
| Near-miss clusters | two more oncoming clusters between 700 and 1 700 m and two after 3 500 m (`TrafficSpawner` cluster table), away from the set pieces, so a 6 s chain can be carried |
| Medals | Đồng / Bạc / Vàng = B / A / S. First Vàng: 300 CV and the jacket colour "Tay lái lụa" |

Tuning: `tests/test_stage1_race.gd -- --sloppy [--easy] --seed=N` over 8 seeds. Target: the sloppy bot restarts a leg
1 to 3 times on Thường and finishes; near 0 on Dễ. Risk: a faster bike raises streaming load on the 5.5 km corridor;
run `tests/test_bike_perf.gd`.

### 8.2 Màn 2: the parking duel is retired, the run stays (Wave 9 stream dojo)

- **Retired:** phase 1 of `Stage2_Parking.gd` (`_process_phase_1`, the rival, the bay check, the card swipe: lines
  657-835 at bc5c8d8, plus `_build_rival`, `_rival_plan_route`). The scene now opens straight into the run.
- **Kept, as the 40 s event "TRỄ HỌC!":** the three-lane auto-runner (`_start_phase_2_stairs_climb` and what follows),
  shortened from 38 s of flat obstacles to a designed 40 s:
  - 0-12 s: the existing obstacle rhythm, with a line of paper cups marking the safe lane (pickups worth +0.3 s each);
  - 12-22 s: the set piece: a crowd leaves a classroom and crosses all three lanes at the lobby checkpoint; a painted
    "NHẢY!" strip 0.8 s ahead; a long jump clears it;
  - 22-40 s: the stairs, faster, with one janitor's "SÀN ƯỚT" sign to slide under.
- **Where it plays:** before the first campus classroom class of a day (Lớp học, Coi thi), as the way up to the room.
  Reaching the door in time: "ĐÚNG GIỜ" (+20 CV and one free miss in the class). Late: "TRỄ 5 PHÚT" (the class starts
  with one life less). [Tab] skips it with no bonus and no penalty. In KHÁM PHÁ CAMPUS the old Màn 2 hotspot becomes
  "CHẠY LÊN LỚP · kỷ lục 31,4 giây".
- The vending machine keeps its place as a stall item source (it sells "Quái Thú", 12.1).

### 8.3 Màn 3: redone as "Lớp học", a WarioWare class (Wave 9 stream class)

One screen, one verb at a time, the 3D classroom as the stage. Sleepiness, hunger, the coffee score bonus and the typed
IT trivia are removed.

**A session:** a run of micro-requests, each a big verb banner with a four-beat count on the stage drum, 2.6 to 3.5 s.
Three lives, shown as the lecturer's patience ("KIÊN NHẪN CỦA CÔ: 3"). Every failure plays out in 3D: she walks one
desk closer, a classmate snickers, the camera pushes in (`CameraDirector.preview_cut`). At zero she is at the hero's
desk: fail. The last request is the boss: the roll-call code.

| Verb banner | Input | Detail |
|---|---|---|
| NHẬP MÃ! | type 4 characters | the code is on the projector in clear text |
| GẬT ĐẦU! | [Space] on the beat, 3 times | window 0.15 s |
| GIẤU ĐIỆN THOẠI! | [F] before she turns | her turn is telegraphed 0.6 s by her head |
| TRẢ LỜI! | [←] [↑] [→] picks 1 of 3 | campus-life jokes, never outside knowledge |
| ĂN LẸ! | hold [B] only while her back is turned | she turns twice in the window |
| TẮT CHUÔNG! | [X] within 1 s of the ring | a phone rings somewhere; sometimes it is not yours (a decoy: do nothing) |
| CHUYỀN MÃ! | type the 4 characters a friend mouths | shown as a speech bubble for 1.2 s, then hidden |
| CHÉP BÀI! | alternate [A] [D] 6 times | - |
| ĐỪNG ... ! (grey banner) | do nothing | from level 3: a grey banner means the opposite |
| Boss: ĐIỂM DANH! | type a 6-character code in 8 s | three characters on the projector, three in a friend's message with two decoys to ignore |

| Level | Requests | Time each | New rule |
|---|---|---|---|
| 1 | 10 | 3.5 s | four verbs: NHẬP MÃ, GẬT ĐẦU, GIẤU ĐIỆN THOẠI, TRẢ LỜI; boss code of 4 clear characters |
| 2 | 12 | 3.3 s | adds ĂN LẸ and TẮT CHUÔNG (with decoy rings); boss code of 6 |
| 3 | 12 | 3.0 s | adds CHUYỀN MÃ and the grey "ĐỪNG" banners |
| 4 | 14 | 2.8 s | two-verb combos ("GẬT ĐẦU rồi NHẬP MÃ"), adds CHÉP BÀI |
| 5 "Thi giữa kỳ" | 16 | 2.6 s | she walks the aisle: which requests are safe depends on where she looks; boss code with four decoys |

Rank: S no life lost; A one lost; B two lost; fail at zero. Dễ: 20 % more time per request and four lives.

Twelve "TRẢ LỜI!" questions to start the pool (the builder adds to 20 in the same voice; the right answer is first here
and shuffled in the game):

| Question | Answers |
|---|---|
| Cóc Vàng ở sân trường để làm gì? | xin vía qua môn / trang trí / nuôi cho vui |
| Deadline 23:59, nộp lúc nào là đẹp? | 23:58 / tuần sau / khi nào xong thì nộp |
| Gặp Mr.T ở hành lang thì? | chào thầy / giả vờ nghe điện thoại / chạy |
| Wifi trường rớt, lỗi tại ai? | tại số / tại bạn / tại con Lu |
| Điểm danh hộ bạn là? | sai / tình bạn đẹp / dịch vụ 500 đồng |
| Căn tin đông nhất lúc? | 11 giờ 30 / 3 giờ sáng / giờ thi |
| Đi xe trong sân trường thì? | xuống dắt bộ / rồ ga / bốc đầu |
| Bài tập nhóm 5 người, mấy người làm? | 1 / 5 / 6 |
| Quên thẻ sinh viên thì? | xin chú Bảy / trèo rào / về ngủ |
| Môn nào nợ nhiều nhất? | môn dậy sớm / Vovinam / môn ăn |
| "Học thật, đậu thật" là của ai? | của mình / của Lọ Academy / của Cóc Vàng |
| Gọi anh Duy lúc nào cũng nghe câu gì? | "Dịch:" / "Alo" / "Ai đó" |

Files: `scripts/Stage3_ClassroomFAP.gd` rewritten (the scene keeps the classroom, the lecturer, ten classmates),
`tests/test_stage3_classroom.gd` rewritten. Tuning: a sloppy bot for the stage (new mode in the test, reaction 0.35 s,
10 % wrong input): two lives lost on level 1 on Thường is the target mean.

### 8.4 Màn 4: redone as the dojo that teaches the real fighting system (Wave 9 stream dojo)

The scene stays (courtyard, master on the podium, eight peers, the banner, the per-beat drum, the slow-motion finisher
camera). The rhythm lane goes. The student fights with the real `PlayerCombat`.

- **Host.** `MeleeFight` in the stage scene (`fight.setup({"player": tpc, "force_unarmed": true, "max_attackers": 1,
  "auto_checkpoint": false})`). The lair scenes already host a `PlayerCombat` outside FreeRoam, and `MeleeFight` builds
  one when none is passed. The partner is a `MeleeEnemy` of archetype "clone" in padded blue, driven by
  `force_attack` / `force_block` from `Drill`.
- **`Drill`** (new, `scripts/stage/Drill.gd`): a list of calls. For each call the master shouts the move and shows it
  on the dummy for one bar (two beats of the drum), then the banner shows the input; the partner feeds the matching
  attack; the call is answered when the real combat signal arrives (`PlayerCombat.hit_landed`, `countered`,
  `finisher`, a dodge with i-frames, a throw). A missed call repeats once, then moves on as a miss. The same class
  runs the three story warm-ups (17.2).

| Level | Name | Calls (the master's shout and the input) | Pass |
|---|---|---|---|
| 1 | Đai vàng | "Đấm ba đòn!" (left mouse x3) x3; "Đá tạt!" (right mouse, against a guard) x3; "Hạ gục!" ([E] on the dazed partner) x2 | 6 of 8 |
| 2 | Đỡ rồi phản | the partner throws light attacks: "Đỡ rồi phản!" ([Q] on the gold cue) x6; then mixed with level 1 | 5 counters of 6, 8 of 10 calls |
| 3 | Đòn đỏ thì né | the partner glows red: "Lăn né!" ([Space]) x4, mixed with counters x4 and punches x2 | 7 of 10 |
| 4 | Quật và đồ nghề | "Quật!" ([E] on a staggered partner) x3; "Nhặt ghế!" ([E] on a plastic chair, then two hits) x2; "Né rồi quật!" x3 | 6 of 8 |
| 5 | Thi lên đai | three partners at once (`max_attackers` 2), then the #21 finisher as five tells of 0.9 s each: lean left [A], lean right [D], lifted leg [Space], a grab [Q], the opening [E]. One retry per tell, not back to step 1 | win the spar; 4 of 5 tells |

Rank from calls answered, time and hits taken: S 90 %, A 75 %, B 60 %, lower fails. Dễ: bars 30 % longer; the counter
window is already 0.4 s on Dễ. The level 5 finisher keeps the existing cinematic (`_finisher_success`).

Level 1 is also the game's combat tutorial: when `Progress.level("class.vovinam") >= 1`, the Day 1 warm-up of 17.2 is
skipped.

Files: `scripts/Stage4_Vovinam.gd` rewritten on `MeleeFight` and `Drill`; `tests/test_stage4_vovinam.gd` rewritten;
`tests/sim_dojo.gd` (new, sloppy bot per level). Risk: what `PlayerCombat.setup` needs from a stage scene beyond what a
lair gives it was not traced; the first task of the stream is a spike that hosts one partner in the stage scene.

### 8.5 Màn 5: "Ca phụ căn tin" (polish; interim levels in Wave 9, full pass in Wave 11 stream stages2)

| Change | Rule |
|---|---|
| A fair tray | tilt comes only from the player's own speed and from bumps; standing still always levels it. The random drift timer (`Stage5_Canteen.gd:781-789`) is removed |
| Readable walkers | a walker about to turn shows a 0.4 s head turn and a small floor arrow |
| An order board | three tickets at once, each with its own timer, and a tip that grows with deliveries chained without a spill |
| The shop is Cóc Mart 24h | the keyboard shop and its budget puzzle stay. What the player buys with the class's lunch budget is kept as real food items (12.1): a class pays in lunch |
| No emoji, parody names | section 18 |

| Level | New rule |
|---|---|
| 1 | three tickets, 60 s |
| 2 | four tickets; a soup bowl that tilts twice as fast with speed |
| 3 | tickets with a note ("bàn 3 không hành"): pick the right tray of three at the counter |
| 4 | rush hour: 50 % more walkers, two trays stacked |
| 5 | Mr.T's table: his ticket has 20 s; the shop puzzle has a 50k budget with two solutions |

Interim (Wave 9): levels 1 to 5 exist as numbers only (tickets 2 / 2 / 3 / 3 / 4 delivered one after another as today,
time 60 / 56 / 52 / 48 / 44 s) so the class system is whole; the table above replaces them in Wave 11.

### 8.6 Màn 6: "Đồ án Capstone" (keep, add choices; interim levels in Wave 9, full pass in Wave 11 stream stages2)

| Level | New rule |
|---|---|
| 1 | today's stage with `Difficulty.pick` on spawn gap and fall time (as `MissionHack.gd:139-140` does) |
| 2 | at 30 s and 60 s a 2 s pause with three cards, picked with [1] [2] [3]: "Code review: làn của bạn rơi chậm 20 %", "Pair programming: hai làn kề dùng chung từ", "Caffeine: từ 4 ký tự trở xuống tự nổ", "Deadline extension: +5 giây" |
| 3 | wave 3 word shapes: 30 % of the words are tokens with symbols (`null->ptr`, `i:=0`, `git rebase -i`) for double damage; only characters on the unshifted US row plus `-`, `:`, `=`, `>` |
| 4 | the Git phase has four conflicts and one decoy block; the sleeping teammate must be phoned twice |
| 5 "Bảo vệ đồ án" | boss HP 2 000; the board asks two memory questions (a word shown 2 s, then typed from memory); the final push is typed twice (`git push origin main`, `git tag v1.0`) |

The cards and the word shapes go into `TypingCore` so `StoryHack` can use them later. Interim (Wave 9): levels as
numbers (spawn gap x1.0 / 0.93 / 0.86 / 0.8 / 0.74). Thresholds stay 2 600 / 1 900 / 1 200 at level 1 and rise 8 % per
level; tune with a typing bot of 45 words a minute and 5 % typos.

### 8.7 Extra: "Trợ giảng coi thi" (polish now, five shifts later; Wave 11 stream stages3)

Wave 7 already moves the photo to [F] and the left mouse button and adds Dễ. On top:

- **The booking has a payoff:** a 0.6 s push-in on the student (`CameraDirector.preview_cut`), a short slow motion,
  the head dropping to the desk, a stamp sound, `StageShell.impact(node, "heavy")`. A wrong booking: the whole room
  turns to look.
- **A dossier:** the first catch of each tell kind shows a 1.5 s card "THỦ ĐOẠN: Alt+Tab" with one line, kept in a
  strip at the top.
- **CCTV** is limited to 20 s per shift.
- **Five shifts ("ca thi") as the levels**, one rule sheet the player opens with [Tab]:

| Shift | Rule added |
|---|---|
| 1 | Alt+Tab only; five cheats among twelve desks; tells 30 % longer |
| 2 | phones under the desk |
| 3 | earbuds and the watch "Táo Cắn Dở" |
| 4 | a seat swap: the name tag does not match the seat list (cross-check two details) |
| 5 | a decoy who acts guilty and is not; booking the decoy costs double |

Interim (Wave 9): levels as numbers (tell length x1.3 / 1.15 / 1.0 / 0.9 / 0.8, cheats needed 4 / 5 / 5 / 6 / 6). The
story beat `d0_exam` always plays shift 1 rules with the story's glint beat and replay untouched.

### 8.8 KHÁM PHÁ CAMPUS

Stays as the sandbox with no story: every class at any passed level, every event, every side activity, the phone with
tabs 5 to 8, [T] for the hour. Its purpose line on the menu becomes "KHÁM PHÁ CAMPUS  (chơi tự do · lớp học · việc phụ ·
nghịch)".

### 8.9 Build notes for section 8

| | |
|---|---|
| Headless tests | one rewritten or extended test per stage (`test_stage1_race`, `test_stage2_stairs`, `test_stage3_classroom`, `test_stage4_vovinam`, `test_stage5_canteen`, `test_stage6_capstone`, `test_stage_extra_eos`), each covering: every level starts, the new rule of that level is active, a pass and a fail report through `StageShell`, Dễ changes the listed numbers; `tests/smoke_all_stages.gd` still loads all scenes |
| Screenshots | each stage's signature moment at level 1 and level 5, and the shell card; the dojo from the game camera (the mat lettering was fixed in Wave 7) |
| Risks | the Day 0 story beats use Màn 1 and the Extra: their story hooks (`_setup_story`, the replay recorder, the glint beat) keep their timings; `tests/test_story_day0.gd` must pass unchanged |

## 9. The mischief notebook: "Sổ tay nghịch ngợm"

### 9.1 The player's view

Phone tab 6, three pages of eight lines: **Trang BE6**, **Trang đường phố**, **Trang campus**. A line is plain text
("Cho 8 người nhảy cùng lúc bằng loa kẹo kéo ở sân BE6"). The goal is obvious, the method is open, and the payoff is
what the people around do. When a line is done: a stamp sound, the card "ĐÃ NGHỊCH: Loa phường · +100 Cóc Vàng", and the
line shows "XONG" in the notebook. Two lines done within 60 s show "COMBO BỰA x2" and pay the later one 1.5 times (x3
pays 2 times; that is the cap).

The BE6 page is open from the start (Wave 8). The street page opens after three BE6 lines and the campus page after
six lines in total (both Wave 10); until then their tabs read "Làm 3 trò ở BE6 để mở".

Pranks work in every mode outside missions and cinematics. Nobody is hurt: people who fall get up, as today.

### 9.2 Rules and data

- `MischiefBook` (new, `scripts/mischief/MischiefBook.gd`, a RoamExtras node): `PRANKS: Array[Dictionary]`, each
  `{id, page, title, line, pay, detector}`. A detector is a small object with `arm(roam)` and either signal
  connections or a `tick()` called at 2 Hz. Done: `MischiefBook.tick_off(id)` = `Progress.mark("prank", id)`, the pay,
  the card, the reaction.
- Detectors use what already exists: `Pedestrian.take_hit` results ("dance", "knocked_out"), `Pedestrian.State`,
  `PedestrianSpawner.pedestrians()`, `PlayerBike.horn_cheers` and `near_miss(chain)`, `EmoteDirector.finished` and
  `reactions`, `WeaponDirector.mayhem(heat, at, cause)`, `WantedDirector.stars_changed` / `cleared` / `count_role`,
  `MapData.areas("vinhomes", "pool")` with `Geometry2D.is_point_in_polygon`, `MapBuilder.region_contains`.
- "At BE6" means within 150 m of `be6_center`. "In Vinhomes" means `MapBuilder.region_contains(md, "vinhomes", p)`.
- Reactions are scripted per prank from three building blocks: a line in a pooled speech bubble
  (`MischiefBook.say(pos_or_node, text, secs)`: three pooled `Label3D`, never more than two on screen), an existing
  pedestrian or officer reaction (`react_emote`, `flee_from`, `Officer.say`), and one spawned actor when the joke
  needs it (the resident, the aunty with the broom), built with `CharacterBuilder.build` and freed after 20 s.
- A prank that gives a star says so in its line, so the player chooses the trouble.

### 9.3 The 24 pranks

**Trang BE6 (Wave 8)**

| Id | Title | Line in the notebook | Trigger and detection | The reaction (the reward) | CV |
|---|---|---|---|---|---|
| `loa_phuong` | Loa phường | Cho 8 người nhảy cùng lúc bằng loa kẹo kéo ở sân BE6 | at BE6, 8 or more pedestrians in `State.DANCE` within 25 m of the player (2 Hz while the loa fires) | a man in a tank top leans in: "Khu phố văn hóa mà mở nhạc vậy đó hả?!"; the guard jogs over wagging a finger; two dancers refuse to stop | 100 |
| `coi_nua_dem` | Bấm còi nửa đêm | Bấm giai điệu còi lúc nửa đêm cho 6 người reo hò | at BE6, at night, `horn_cheers` rises by 6 inside one melody | "Ngủ đi cha nội!" from "tầng 12", and a dép falls from above and lands a metre from the bike | 80 |
| `siuuu_sanh` | Siuuu trước sảnh | Siuuu trước sảnh BE6 cho 6 người phản ứng | `EmoteDirector.finished("siuuu")` with 6 or more `reactions`, within 20 m of `BE6Site.door()` | three bystanders copy the jump one beat late; the guard does a facepalm | 60 |
| `con_loc_dep` | Cơn lốc dép | Hạ 10 người bằng dép tổ ong trong 60 giây | in Vinhomes, 10 "knocked_out" results from the dép inside a rolling 60 s | the crowd scatters shouting "Dép bay kìa!"; an aunty throws her own slipper back (a one-second comic stun, no damage) | 120 |
| `cat_duoi` | Cắt đuôi bảo vệ | Lên 2 sao trong Vinhomes rồi cắt đuôi (bị truy nã) | `stars_changed(2)` seen in Vinhomes, then `cleared` without a bust | a radio bubble over the last guard: "Mất dấu thằng áo cam rồi sếp ơi"; the card "CẮT ĐUÔI THÀNH CÔNG" | 150 |
| `tam_ho_boi` | Tắm hồ bơi chung cư | Nhảy xuống một hồ bơi của khu (được 1 sao) | on foot, inside any pool polygon of the Vinhomes region | splash rings at each step (`FxPool` "splash"), a whistle, "Hồ bơi đóng cửa rồi em ơi!", one star | 100 |
| `bam_het_tang` | Bấm hết các tầng | Bấm hết 30 tầng thang máy BE6 trong 6 giây | [E] at `BE6Site.lift()` opens a panel of 30 buttons (mouse, or [A] [D] to move and [Space] to press); all lit within 6 s | the lift dings 30 times; three neighbours queue behind: "Đứa nào bấm hết tầng vậy trời?!"; with a guard in sight, one star | 100 |
| `bam_chuong` | Bấm chuông rồi chạy | Bấm chuông 3 sảnh rồi chạy kịp | [E] on an intercom of `BE6Site.intercoms()`; 3 s later a resident comes out; it counts if the player is over 15 m away or out of sight; three different doors within 90 s | residents in pyjamas look both ways: "Ai đó?!"; the third comes out with a broom and chases for 8 s | 120 |

**Trang đường phố (Wave 10)**

| Id | Title | Line in the notebook | Trigger and detection | The reaction | CV |
|---|---|---|---|---|---|
| `vo_chuoi` | Trượt vỏ chuối | Cho 3 người trượt vỏ chuối, trong đó có một người đang đuổi bạn | three slips on the player's banana peels (9.4), at least one an `Officer` | a slide whistle; the victim sits up: "Ai ăn chuối vứt bậy vậy?!" | 100 |
| `ket_xe` | Kẹt xe là tại tao | Chặn đường cho 6 xe dồn lại bấm còi 10 giây | 6 or more `RoamTraffic` vehicles stopped behind the player within 40 m, held for 10 s | a chorus of horns, "Tránh ra coi!"; the last rider gets off to argue, then gets back on | 80 |
| `sau_rieng` | Sầu riêng giờ tan tầm | Một quả sầu riêng làm 5 xe dừng cùng lúc | one stink cloud holding 5 or more vehicles | riders pinch their noses together; a bus opens every door | 100 |
| `an_va` | Nằm ăn vạ | Nằm ăn vạ trước một xe chạy chậm cho 5 người quay clip | the emote "Nằm ăn vạ" within 6 m in front of a vehicle under 15 km/h; 5 or more bystanders filming | the driver: "Tui chưa đụng mà!"; a text later: "Clip ăn vạ được 5k tim" | 80 |
| `sat_nut_10` | Sát nút x10 | Chuỗi sát nút x10 ngoài phố | `near_miss(chain)` with chain 10 in free roam | the tenth rider shouts "Chạy kiểu gì vậy!"; the popup "TAY LÁI LỤA" | 120 |
| `domino` | Domino xe máy | Xô đổ cả hàng xe đỗ như domino (được 2 sao) | hit the end bike of a domino row at 30 km/h or more, or kick it; three rows exist: `BE6Site.bike_rows()`, the Chợ Gò Công stop, the FPTU main gate | eight bikes fall one by one, each clank a step higher; the owners run out: "Xe tao!!!"; two stars | 150 |
| `cuop_choi` | Cướp chổi | Giật chổi của cô lao công rồi chạy tới bờ kênh | [E] takes the broom from a sweeping aunty; she chases at 5.5 m/s; reach within 10 m of any canal before she catches you | she throws a slipper as you reach the water; the broom floats away: "Trả chổi cho tui!" | 120 |
| `dua_xe_buyt` | Đua với xe buýt | Tới trạm kế trước chiếc VèoBus | start within 12 m of a stop as a bus leaves it; reach the next stop on its road before the bus | passengers at the windows cheer; the driver honks twice | 100 |

**Trang campus (Wave 10)**

| Id | Title | Line in the notebook | Trigger and detection | The reaction | CV |
|---|---|---|---|---|---|
| `xin_via` | Xin vía Cóc Vàng | Cúi chào tượng Cóc Vàng | the emote "Cúi chào" within 4 m of the toad statue of the campus courtyard | a coin "ting" and a glint in the toad's eyes; the next class today has one free miss | 50 |
| `tam_ho_sen` | Tắm hồ sen | Lội xuống hồ sen (được 1 sao trong trường) | on foot within 7 m of the lotus pond's centre | Chú Bảy's whistle from the gate, Lu barks, the lotus leaves bob; one campus star | 80 |
| `ngu_gat` | Ngủ gật ở căn tin | Ngủ gật ở căn tin 20 giây mà cô Tư không thấy | the emote "Ngủ gật" on a canteen bench; the canteen lady turns every 5 to 7 s with a 0.6 s head tell; only seconds slept behind her back count; 20 s in total | caught: she bangs a ladle on a pot and the hero jumps; done: she lays a tray over him like a blanket | 100 |
| `thay_oi` | Thầy ơi em đây | Để Mr.T rượt rồi chạy thoát (bị truy nã 2 sao) | on campus, `count_role("mr_t") > 0`, then `cleared` | Mr.T, out of breath: "Em... đứng lại... thầy trừ điểm chuyên cần!" | 150 |
| `trong_truong` | Trống trường | Đánh trống trường giữa giờ học | [E] three times at the drum in the bronze-drum hall | twenty students pour out cheering "Ra chơi!"; a lecturer herds them back in | 100 |
| `photobomb` | Siuuu giữa lớp võ | Siuuu giữa đội hình lớp Vovinam | by day, Siuuu within 6 m of the pitch centre while the eight peers stand in formation | all eight copy it; the master stares, then does it too | 80 |
| `khong_dat_xe` | Không dắt xe | Phóng xe qua sân trường từ cổng này sang cổng kia mà không bị chặn (được 1 sao) | ride from within 15 m of one gate to within 15 m of the other, never under 40 km/h, without a bust | guards whistle "Xuống xe dắt bộ!" and give up, bent over | 120 |
| `ban_cua_lu` | Bạn của Lu | Cho Lu ăn cá viên rồi để Lu húc một người đang đuổi bạn | feed Lu a "cá viên chiên" (12.1) with [E], then be chased on campus: Lu head-butts the pursuer | the guard sits down: "Con Lu... sao mày..."; Lu wags | 100 |

Totals: 830 + 850 + 780 = 2 460 CV.

### 9.4 The prank wheel and its tools ("Đồ nghịch")

The eight weapons of the weapon wheel are not touched and nothing is locked. Prank tools get their own wheel: hold [G]
(a third `RadialWheel`, owned by `PrankWheel`, new, `scripts/mischief/PrankWheel.gd`). A tap of [G] uses the selected
tool. Tools are never usable in a mission.

| Tool (id) | How it is got | Effect | Heat | Cooldown |
|---|---|---|---|---|
| Vỏ chuối (`toy.banana`) | the first prank done | drops a peel at the feet (at most three, each lives 60 s). The first pedestrian, officer or scooter within 0.7 m slips: a pedestrian falls for 2 s, an officer is stunned 3 s, a scooter wobbles to a stop for 2 s. Checked at 10 Hz against near-tier bodies within 6 m only | 1 if seen | 2 s |
| Pháo giấy (`toy.confetti`) | four pranks done | a confetti burst (a new `FxPool` kind "confetti", 2 emitters x 40); people within 8 m clap | 0 | 6 s |
| Còi gọi Lu (`ally.bay_2`) | Chú Bảy rank 2 (6.2) | Lu follows for 90 s and head-butts the first pursuer | 0 | 300 s |
| Súng nước (`toy.water`) | 500 CV (12.5) | a 6 m stream; a soaked person shouts "Ướt hết rồi!" and moves 30 % slower for 5 s | 1 per 3 people | none |
| Chổi lông gà (`toy.duster`) | 600 CV | a tickle in melee range: the target laughs helplessly for 3 s, no knockout | 0.5 | 1 s |
| Bột ngứa (`toy.itch`) | 700 CV | a thrown pouch (8 m arc, 2.5 m radius): targets scratch for 5 s and drop the chase | 2 | 8 s |
| Máy thổi lá (`toy.blower`) | 900 CV | a 7 m cone that pushes people back, blows hats off and sends stools and paper flying | 1 per 3 s | none |

### 9.5 Emotes

The emote wheel ([B]) has one entry today. Six more, all from clips the animator already has, each with a world effect:

| Emote (id) | Clip | Effect in the world | How it is got |
|---|---|---|---|
| Cúi chào (`emote.cui_chao`) | bow | says sorry to a pursuer at "nhắc nhở" or one star (10.3) | from the start |
| Bó tay (`emote.bo_tay`) | facepalm | people nearby facepalm back | one prank done |
| Tấn Vovinam (`emote.tan`) | stance | street fighters within 10 m bow; the Vovinam peers answer the stance | three pranks done |
| Ngủ gật (`emote.ngu_gat`) | sleepy | needed by `ngu_gat`; pedestrians tiptoe past | 200 CV |
| Vẫy gọi (`emote.vay_goi`) | wave | up to six people walk over and stand round for 5 s | 200 CV |
| Nằm ăn vạ (`emote.an_va`) | lie | traffic already stops for the player; bystanders gather and film | 200 CV |

The three paid emotes are sold at the bottom of the "Sổ tay" page ("Mua · 200 Cóc Vàng"), which makes them the
wallet's first sink, already in Wave 8. The collision version of "ăn vạ" (throwing the body at traffic for points) is not built.

### 9.6 Build notes

| | |
|---|---|
| Files | new `scripts/mischief/MischiefBook.gd`, `PrankDetectors.gd`, `PrankWheel.gd`, `PrankTools.gd`, `NotebookPage.gd`; `scripts/emotes/EmoteDirector.gd`, `EmoteWheel.gd` (the six emotes); `scripts/fx/FxPool.gd` (kind "confetti") |
| Headless tests | `tests/test_mischief.gd` (new): each detector fires from the real signal on `mayhem_world` or `stub_roam` and not from a near miss of its rule (7 dancers, 5 cheers, a 61 s window); each prank pays once; the combo multiplier; nothing arms during a mission; no emoji in any line. `tests/test_prank_wheel.gd`: each tool's effect on a pedestrian and an officer. `tests/test_mayhem_perf.gd` with every detector armed |
| Screenshots | the notebook page; the stamp card; the lift panel; one frame of each BE6 reaction |
| Risks | scope: the cap is 24 and it is reached; a detector that polls: all are signal-driven or 2 Hz; reactions that need a spawned actor near a baked cinematic stage: keep-clear rule of 2.6 |

## 10. World reactions and the wanted ladder

### 10.1 Reactions (Wave 8 stream world): `Reactions` (new, `scripts/roam/Reactions.gd`, RoamExtras)

Today people speak only when hit. Five additions, all on the one shared bubble (`PedestrianSpawner.request_line`, the
4 s gap stays):

1. **Comment lines.** `Pedestrian.PED_LINES` gains pools chosen by what the player is doing within 8 m of a near-tier
   pedestrian (checked at 2 Hz, one pedestrian at a time):

| Context | Lines |
|---|---|
| riding on a footway or the paved apron | "Vỉa hè của người đi bộ mà!" · "Chạy xuống đường giùm cái!" · "Bộ đường hết chỗ hả?" · "Ê ê ê, chỗ này đi bộ!" · "Tui mách bảo vệ à nghen!" |
| holding the sầu riêng | "Trời ơi mùi gì vậy?" · "Sầu riêng hả? Cho xin miếng." · "Đừng có ném nha con!" · "Thơm... mà đứng xa xa giùm." · "Cấm mang sầu riêng vô thang máy đó!" |
| holding the loa kẹo kéo | "Đừng mở, tui xin!" · "Bolero đi con!" · "Hát bài gì buồn buồn đi." · "Karaoke giờ này hả trời." · "Mở nhỏ thôi nghe!" |
| sprinting on campus | "Trễ điểm danh hả?" · "Chạy đi em, 7 giờ 29 rồi!" · "Lại thêm đứa ngủ quên." · "Thầy T đang đứng ở cửa đó!" · "Chạy vậy chứ vô lớp cũng ngủ à." |
| at night in Vinhomes | "Khuya rồi còn lang thang." · "Giờ này chưa ngủ hả con?" · "Đi nhẹ thôi, người ta ngủ." · "Lại mấy đứa sinh viên." · "Coi chừng ma tầng 13 đó." |
| the bike passing within 6 m above 80 km/h | "Chạy từ từ thôi!" · "Bộ đi đầu thai hả?" · "Đường của ba mày hả?" · "Trời ơi hú hồn!" · "Thằng này chạy ẩu ghê!" |
| the player has stars (snitch lines) | "Bảo vệ ơi, nó kìa!" · "Thằng áo cam chạy hướng này nè!" · "Tui thấy nó rồi!" · "Nó núp ở đây nè chú ơi!" · "Bắt nó đi, nó ném dép tui!" |
| nothing special (one line per 40 s at most) | campus: "Deadline tối nay á?" · "Mày làm bài nhóm chưa?"; residential: "Nay trời nóng ghê." · "Phí quản lý lại tăng."; road: "Kẹt xe hoài." · "Ghé làm ly trà đá không?" |
| wearing a bought outfit (Wave 11) | two lines per outfit, for example the pyjamas: "Ủa ra đường mặc vậy luôn?" · "Bộ đồ ngủ đẹp đó." |

2. **Snitches.** While the player has a star and is unseen by officers, a near pedestrian with line of sight for 2 s
   may point and shout a snitch line (35 % chance, at most once per 10 s). It calls `WantedDirector.report_sighting(pos)`
   (new), which moves the search centre to that spot. Hiding in a crowd stops being safe.
3. **Phones out.** When someone is knocked out or launched within 12 m, each bystander within 12 m films with a 15 %
   chance (`react_emote("film")`) instead of fleeing. A minute later a text (story) or a toast (elsewhere) arrives from
   a pool of six by cause: "Clip bạn ném sầu riêng được 2,3k tim", "Clip dép bay của bạn lên xu hướng khu phố". The
   number is added to the stat `clip_likes` (4.1).
4. **Horns.** `RoamTraffic` emits `blocked(index, secs)` (new) when a vehicle has waited 1.5 s behind the player or the
   bike. `Reactions` shows "Tránh ra coi!" over it; stream sound plays the horn (15.4). One honk per 3 s in the scene.
5. **Escape reward.** `WantedDirector.cleared` after at least one star and no bust: the card "CẮT ĐUÔI THÀNH CÔNG ·
   +40 Cóc Vàng mỗi sao", at most once per 5 minutes, and the stat `escapes`.

### 10.2 Consequences on the bike (Wave 10 stream world2)

- A pedestrian knocked down by the bike at 30 km/h or more adds 1 heat. Three inside 10 s add 4 more (a star). The heat
  decays as it does today, so one accident on the commute costs nothing lasting.
- A wanted rider can be caught: a police bike that stays within 6 m for 3 s blows the whistle and pulls the rider over
  (the catch check of `WantedDirector` no longer returns just because the player node is hidden while riding).
- Never during a story mission, and never when the current story marker is inside the same 150 m (the commute to a
  mission is not taxed).

### 10.3 The wanted ladder (Wave 10 stream world2)

Three stars stay (`STAR_HEAT` 4 / 12 / 25, the three cells of `ViceStars`). What changes is that each level adds a
kind of pursuer, there is a harmless level before the first star, and there are seven ways out.

| Level | Heat | HUD line | Who comes | What they do |
|---|---|---|---|---|
| Nhắc nhở | 1.5 | the first cell blinks hollow, "BỊ NHẮC NHỞ" | nobody new: the nearest guard or adult bystander within 20 m | turns, wags a finger, one line ("Ê, cậu kia!"); no chase; the heat decays as today |
| 1 sao: Bảo vệ | 4 | "BẢO VỆ ĐANG TÌM" (exists) | campus and Vinhomes: 2 guards on foot (exists). Streets: one "dân phòng" with an armband on a slow scooter (40 km/h) in place of a police bike | jog and whistle. A catch is a fine: "Đóng phạt 50 Cóc Vàng tại chỗ", the stars clear. Under 50 CV: the bust as today |
| 2 sao: Cơ động | 12 | "CẢNH SÁT ĐANG TRUY"; on campus "MR.T ĐANG TÌM" | campus: 4 guards and Mr.T (exists). Streets: 2 police bikes (exists) that now box in: one ahead, one beside. Bystanders snitch (10.1) | a catch is a bust |
| 3 sao: Cả khu phố | 25 | "CẢ KHU PHỐ ĐANG TÌM" | the second wave (exists), plus "cô tổ trưởng" with a broom on foot (bursts of 7 m/s for 3 s, then winded for 4 s; her hit is a 1.5 s comic stun, not a catch) and "xe loa phường", a slow van that names the offence in the blip voice; while the van has line of sight the search circle follows the player | a catch is a bust |

`MAX_OFFICERS` 12 stays the cap; the aunty and the van count toward it. The van reuses the car body with a roof
loudspeaker; until Wave 11's vehicle slice it is the megaphone scooter of 15.7.

| Way out | Rule | Tip shown once ("Mẹo: ...") |
|---|---|---|
| Out of sight | as today (`LOSE_S` 12 / 20 / 30 s) | "khuất tầm nhìn một lúc là mất dấu" |
| Hide | `HideSpots` (new, `scripts/roam/HideSpots.gd`, RoamExtras): green wheelie bins, bushes, the far side of a parked-bike row, a seat at a trà đá table. [E] "Núp". Entering unseen (no pursuer with line of sight within 25 m) makes the lose timer run three times as fast. Entering while seen: found after 2 s ("Ra đi em"). The peek camera reuses `HidingSpot`. About 40 spots: 8 at BE6, 10 on campus, the rest at stalls and bus stops | "núp vào thùng rác xanh khi không ai thấy" |
| Change clothes | at the room's wardrobe (13.2) or a clothes-shop booth (12.4): clears up to two stars, once per 5 minutes, only when not seen going in | "về phòng thay đồ là hết bị nhận ra" |
| Say sorry | the emote "Cúi chào" within 5 m in front of a pursuer at "nhắc nhở" or one star: "Lần sau đừng vậy nữa nha", cleared; once per 3 minutes | "cúi chào xin lỗi khi mới 1 sao" |
| Pay | at one star a catch is a 50 CV fine | "1 sao bị bắt chỉ mất 50 Cóc Vàng" |
| Take the bus | boarding at a stop (12.3) while not seen clears one star | "lên VèoBus khi không ai thấy" |
| Lu | "Còi gọi Lu" stuns the first pursuer for 3 s | - |

**Zone rule "Dắt xe"**: riding above 15 km/h within 25 m of `BE6Site.door()` or in the campus courtyard brings a guard's
"Xuống xe dắt bộ!" and 1.5 heat every 3 s until the player slows or leaves. Off during missions, when a story marker
is in the zone, and for the outfit "Đồ shipper".

**Punishments.** The chore happens at the nearest verge to the bust (a free spot found with `FreeRoam.find_free_spot`),
not always on Nguyễn Xiển. It alternates with "Bản kiểm điểm": type three lines of an apology on `TypingCore` in 45 s
("em xin hua khong nem dep vao nguoi di duong nua").

### 10.4 Build notes

| | |
|---|---|
| Files | W8: new `Reactions.gd`; `Pedestrian.gd` (`PED_LINES`), `PedestrianSpawner.gd` (`request_line` kinds), `RoamTraffic.gd` (signal `blocked`), `WantedDirector.gd` (`report_sighting`). W10: `WantedDirector.gd`, `Officer.gd` (roles "dan_phong", "to_truong", the fine), `CommunityService.gd`, new `HideSpots.gd`, `ZoneRules.gd` |
| Headless tests | `tests/test_reactions.gd` (new): each context picks from its pool; the 4 s gap holds; a snitch moves the search centre; the film chance with a seeded generator; `blocked` fires after 1.5 s and not before. `tests/test_wanted.gd` extended: the telling-off level, the fine with and without 50 CV, each way out, the catch on the bike, the zone rule off near a story marker. `tests/test_mayhem_perf.gd` at three stars with the new kinds |
| Screenshots | a snitch pointing; phones out after a knockout; each ladder level's HUD line; a hide spot from inside |
| Risks | the bubble gets too busy: one shared bubble and the gap stay, and ambient lines yield to any other line; a telling-off level that nags: it never chases and never repeats within 20 s; three audio players at most are added (stream sound) |

## 11. Side activities, the map, collectibles, substories, gags, photo spots

### 11.1 Side activities in every mode, on the map and in the phone (Wave 8 stream world)

Today the nine activities exist only under `StoryRoam`, from Day 1, within 300 m on the radar, and nowhere else.

- **Host.** `SideHost` (new, `scripts/roam/SideHost.gd`, RoamExtras) creates the `StorySideActivities` node in every
  mode; `StoryRoam` stops creating it (`StoryRoam.gd:140-142`) and reads it from the host. Without a story the node's
  uses of `story.busy`, `story.toast`, `story._music`, `story.active_marker` and `story.mission_node` fall back to
  `roam.flash_hint`, `GameFX.music_play` and "never busy". `can_start` keeps "Day 1 or later" only when a story is
  active. Night-only activities follow the hour: the story's in story mode, [T] in KHÁM PHÁ CAMPUS.
- **Map.** Every start is a pin on the [M] map (`RoamMap.set_hotspots`) with a one-word label by kind ("Đua", "Giao",
  "Võ", "Dẹp") and the best rank letter; one legend row "Việc phụ". Night-only pins are dimmed by day.
- **Phone, tab 5 "Việc phụ".** One row per activity: "Đua · Nước rút Nguyễn Xiển · Hạng A · 1,9 km · chỉ ban đêm" and a
  button "Chỉ đường" that draws the GPS line to it (the Wave 7 route through `RoadNav`; `SideHost` owns a `RouteGuide`
  in KHÁM PHÁ CAMPUS where `StoryTravel` does not exist).
- **Announcement.** On Day 1 night the bed beat gains one text from Phúc: "Ê, đêm nay ở Nguyễn Xiển có đua đó. Mở điện
  thoại coi mục Việc phụ đi."
- **Pay.** 3.2. The result toast adds the money and "kỷ lục mới" as today.
- **Five more starts at the two ends of the map (Wave 10 stream world2)**, on the four existing engines:

| Id | Kind | Title | Start | Notes |
|---|---|---|---|---|
| `giao_tra_sua` | delivery | Trà sữa cho cả tầng | the VinMall plaza (3568, -231) | three drops: BE6, BE2, BE7 |
| `vo_be6` | vovinam | Sới võ sân bóng mini | the mini pitch south of BE6 (3836, -665) | `SideVovinam` rules |
| `giao_campus` | delivery, on foot | Chạy tài liệu cho thầy | the canteen | drops: room 311, the Lab door, the main gate; sprint management is the game |
| `dua_beverly` | race, night | Vòng đua Beverly | Đường N2 beside BE6 | a measured `DriftCourse` round the BE towers; checked with `tests/sim_side_race.gd` |
| `td_cong_truong` | takedown | Dẹp loạn cổng trường | the D1 roundabout (81.5, 214.9) | `SideTakedown` rules |

### 11.2 The map (pins in Wave 8; zoom and waypoint in Wave 11 stream move)

Wheel zooms in three steps, drag pans, the map opens centred on the player, a right click sets a waypoint that draws
the `RoadNav` route, shop and POI names show from the second zoom step, and the developer legend (OSM versus Microsoft
footprints) moves to the credits. The static layer is one mesh, so zoom is a transform, not a rebuild.

### 11.3 Collectibles: 30 "Thẻ sinh viên thất lạc" (Wave 8 stream world)

- **In the world:** a spinning card with a gold rim and a soft hum within 20 m. Walking or riding through it picks it
  up: the card flips to the camera for 2 s with its joke, "+25 Cóc Vàng", "Thẻ 7/30".
- **Returning them:** every five cards, Chú Bảy's guard booth at the main gate shows "[E] Trả thẻ cho chú Bảy": one
  line from him ("CAM ON CHAU. DE CHU DAN LEN BANG.") and 100 CV. All thirty returned: the room trophy "Thẻ sinh viên
  vàng".
- **Finding them:** Phúc rank 2 puts them on the radar within 80 m. The phone list groups them by area with counts
  ("BE6 và Vinhomes 4/10") so the player knows where to look.
- `Collectibles` (new, `scripts/roam/Collectibles.gd`, RoamExtras): one node per card within 150 m of the player
  (built and freed at 1 Hz), one shared mesh and material, the text drawn by code. Each position goes through
  `FreeRoam.find_free_spot` and `tests/test_collectibles.gd` (new) asserts all 30 stand on dry reachable floor, outside
  every keep-clear circle, at least 40 m apart.

| # | Name on the card | Line | Place (x, z) |
|---|---|---|---|
| 1 | Lò Văn Tèo · K17 | nợ môn 9 lần, chưa bỏ cuộc | the BE6 lobby door (`BE6Site.door()`) |
| 2 | Trần Thị Ngủ Nướng · K18 | điểm danh hộ: 500 đồng một lần | the BE6 playground (`BE6Site.playground()`) |
| 3 | Nguyễn Văn Cày · K17 | rank Thách Đấu, GPA 1,2 | the BE6 bike rows |
| 4 | Lê Thị Deadline · K18 | nộp bài lúc 23:59:59 | the bus stop opposite BS11 (3824.6, -595.5) |
| 5 | Phạm Hết Tiền · K19 | số dư: 2.000 đồng | a pool edge north of BE2 (4046.7, -141.3) |
| 6 | Đỗ Văn Trượt · K16 | trượt Vovinam vì trượt chân | the park east of BE6 (4079, -431) |
| 7 | Hồ Thị Sống Ảo · K19 | 9.999 tấm selfie, 0 tấm thẻ | the VinMall plaza (3568, -231) |
| 8 | Vũ Văn Lag · K18 | wifi chung cư: 1 vạch | the foot of BE2 (3963.8, -351.7) |
| 9 | Bùi Thị Trà Sữa · K19 | máu: 70 % trân châu | Phố Thương Mại (3022.9, -391.6) |
| 10 | Đinh Văn Ship · K17 | giao hàng nhanh hơn nộp bài | the Hoa Giấy canal bank (3856, -662) |
| 11 | Mai Văn Kẹt · K18 | kẹt xe từ kỳ 1 tới giờ | the Chợ Gò Công stop (1962.7, -83.0) |
| 12 | Cao Thị Bolero · K16 | hát karaoke xuyên trưa | under the Rạch Hầm bridge (2145, 150) |
| 13 | Lý Văn Pô · K17 | pô xe to hơn điểm số | the Rạch Hầm GP grid (2123.5, 153.5) |
| 14 | Tô Thị Cơm Tấm · K18 | sườn bì chả, không hành | the cơm tấm stall (2133.0, 231.3) |
| 15 | Dương Văn Ngáo · K19 | đi lạc trong chính lớp mình | the canal picnic bank (2809.2, 159.7) |
| 16 | Hà Thị Chốt Đơn · K17 | bán hàng online trong giờ học | by the "Bách Hoá XANH LÈ" (1942.6, -64.0) |
| 17 | Quách Văn Gió · K18 | áo mưa bay mất, người còn đây | on the Rạch Hầm bridge deck (2133, 184) |
| 18 | Lâm Thị Hủ Tiếu · K16 | ăn sáng lúc 3 giờ chiều | the hủ tiếu shop (2354.8, 327.4) |
| 19 | Kiều Văn Sửa · K17 | sửa xe giỏi hơn sửa bug | Tiệm Sửa Xe Tư Lốp (2153.8, 369.9) |
| 20 | Ông Thị Bà · K18 | họ Ông tên Bà, thầy cô khó gọi | the bus stop S5.01 (2580.2, 216.2) |
| 21 | Phan Văn Cóc · K17 | xin vía Cóc Vàng mỗi sáng | the Cóc Vàng statue |
| 22 | Trương Thị Sen · K18 | rớt thẻ lúc ngắm hồ | the lotus pond rim |
| 23 | Ngô Văn Trễ · K19 | tới lớp đúng lúc tan học | the main gate (16.1, 99.5) |
| 24 | Châu Thị Phao · K16 | đã bỏ phao, giờ học thật | the door of room 311 (courtyard face) |
| 25 | Tạ Văn Tạ · K17 | tập gym thay vì tập code | the Vovinam pitch (68.9, 4.5) |
| 26 | La Thị Hét · K18 | cổ vũ to nhất khán đài | the D1 roundabout (81.5, 214.9) |
| 27 | Huỳnh Văn Mì · K19 | ăn mì trộn 21 ngày liên tiếp | the canteen (-40.3, 6.1) |
| 28 | Thái Văn Bug · K17 | máy em chạy được mà thầy | the Lab door (-36.4, -47.7) |
| 29 | Giang Văn Quên · K16 | bãi xe: quên chỗ đỗ từ thứ Hai | the D1 parking (5.3, -54.8) |
| 30 | Mạc Thị Kệ · K16 | mặc kệ đời, vẫn qua môn | the FPT bus stop by the west gate (-131.9, -29.4) |

All names are invented puns. The builder must not replace any with a real person's name.

### 11.4 Substories: 8 "Chuyện bên đường" (Wave 10 stream world2)

No quest board. A person with a small "..." bubble stands at a fixed spot; walking within 12 m starts a two-line typed
exchange (`StoryRadio.type_text`), then [E] accepts. Each is two to four minutes, one gag, one existing engine, once.
The phone lists a substory after it has been heard of ("Chuyện bên đường 3/8"). Tone slots are reserved in advance:
five absurd, two warm, one spooky.

| # | Tone | Title | Where | Hook (two lines) | Play (engine) | Punchline and pay |
|---|---|---|---|---|---|---|
| 1 | absurd | Shipper rớt hàng | the Chợ Gò Công stop | "Trời ơi rớt đơn rồi!" / "Ê, anh shipper! Hàng nè!" | chase him 300 m on the bike and pull alongside (the delivery follow engine of `SideDelivery`) | the parcel is a brick: "Khách đặt gạch thật mà em." 150 CV |
| 2 | absurd | Tí Nẹt Pô | the junction north of the Rạch Hầm bridge | "Xe anh chạy nổi không đó?" / "Thử là biết." | a 250 m drag race to the next junction (`SideRaceRivals`) | he loses and hands over his "pô độ" sticker (a room item). 150 CV |
| 3 | warm | Trễ chuyến xe | the bus stop S5.01 | "Xe buýt đi mất rồi, em trễ thi mất..." / "Lên xe, anh chở." | carry her to the FPTU gate in 150 s on the pillion seat (the seat of the pillion scare) | at the gate: "Ba em là thầy T." A text from Mr.T. 200 CV |
| 4 | absurd | Tờ rơi Lọ Academy | the VinMall plaza | "Học thật, đậu thật! Bao đậu!" / "Lại là tụi này." | hit the fleeing flyer man with the dép three times in 40 s as he weaves through the crowd | his flyers burst like confetti; one reads "Giảm 50 % cho người bị đình chỉ". 150 CV |
| 5 | warm | Lu đi lạc | Chú Bảy's booth at the main gate | "LU DAU ROI CHAU OI" / "Để con tìm." | follow the barks (3D sound) to Lu near HUTECH, feed him a cá viên, walk him back | Lu was at a wedding party eating. 200 CV, and Lu can be petted from then on |
| 6 | absurd | Đẩy xe bánh mì | the foot of the Rạch Hầm bridge | "Đẩy giùm cô lên dốc với con!" / "Dạ, để con." | push the cart 80 m up the ramp with the tray-balance bar of Màn 5 (`_process_walk`) | the cart sells "bánh mì không": bread with nothing. 150 CV and a free bánh mì |
| 7 | spooky (night) | Người đợi xe buýt | a stop that is on no list, Công viên Ánh Sáng (3859, 195) | "Cho tôi đi nhờ về tầng 13 được không?" / "...BE6 làm gì có tầng 13." | carry her to BE6 on the pillion; she is gone on arrival | a bus ticket dated next year on the seat. With "Giảm hù dọa" on she simply waves and walks in. 200 CV and the ticket (a room item) |
| 8 | absurd | Ghế đá có chủ | the BE6 playground | "Ghế này chú giữ từ năm 2019 rồi nha." / "Chú thách gì con cũng chơi." | a keep-up game of đá cầu: 20 kicks, [E] as the shuttlecock reaches the foot (the timing window shrinks from 0.35 s to 0.2 s) | the bench is yours: a sit spot with a view. 150 CV; đá cầu stays as a toy |

`RoamEvents` (new, `scripts/roam/RoamEvents.gd`, RoamExtras) owns the eight spots and shares its gap logic with
`RandomScares`: a substory never starts within 60 s of a scare, and with "Giảm hù dọa" on the big random scares yield
to it entirely. Pay total: 1 350 CV.

### 11.5 Gag props: 12 "Trò vặt" (Wave 10 stream mischief2)

One [E], one joke: a line, a sound, a small animation. Counted on the completion page. Each gets the gold rim of 2.5.

| # | Prop | Where | The joke |
|---|---|---|---|
| 1 | Máy gắp thú | VinMall plaza | "Gần được rồi... rớt." Always drops |
| 2 | Cây ATM | Phố Thương Mại | prints a slip: "Số dư: đủ mua một ly trà đá" |
| 3 | Bảng tin sảnh | BE6 lobby | "Nhắc đóng phí quản lý lần thứ 14" |
| 4 | Thẻ wifi dán tường | Trà Đá Cô Sáu Hóng | "Mật khẩu: hoimaichuahet" |
| 5 | Cân sức khỏe | the park east of BE6 | "Quý khách nặng... xin lỗi, máy hỏng." |
| 6 | Thùng rác chim cánh cụt | BE6 playground | says "Cảm ơn" and burps |
| 7 | Loa phường trên cột | by the guard booth | a feedback squeal, then "A lô, một hai ba bốn" in the blip voice |
| 8 | Xe đẩy siêu thị | Cóc Mart 24h | ride it 5 m and fall off |
| 9 | Cột "KHOAN CẮT BÊ TÔNG" | Chợ Gò Công | call the number: "Thuê bao quý khách vừa gọi hiện đang khoan." |
| 10 | Ghế mát-xa | VinMall plaza | the hero shakes for 3 s |
| 11 | Chuông gió tiệm tóc | the corridor shophouses | every chime on the street rings, a dog barks |
| 12 | Tượng Cóc Vàng | campus | pat its head: "ting", "+1 may mắn" (it does nothing, and says so) |

The dogs are toys of the same slice: five code-built dogs (`StoryShiba` with a tint) at the BE6 lobby, the park, the
guard booth, the canteen and Rạch Hầm. [E] pets; a cá viên makes one follow for 60 s.

### 11.6 Photo spots: 10 "Điểm sống ảo" (Wave 11 stream move)

The phone camera of the Day 1 stake-out (`MissionStakeout`: raise, hold steady, shoot) at ten landmarks: the BE6 plaza,
the VinMall front, the Hoa Giấy canal, the Công viên Ánh Sáng roundabout, the Rạch Hầm bridge, the D1 roundabout, the
FPTU gate, the lotus pond, the Cóc Vàng statue, the HUTECH front. A framed shot saves a small in-game capture to
`user://album/` with a caption and pays 50 CV.

### 11.7 Build notes

| | |
|---|---|
| Files | W8: new `SideHost.gd`, `Collectibles.gd`, `SidePage.gd`; `StorySideActivities.gd` (no-story fallbacks), `StoryRoam.gd` (reads the host), `FreeRoam.gd` (`RoamMap` pins and legend, the phone outside the story), `StoryMissions.gd` (one text). W10: new `RoamEvents.gd`, `GagProps.gd`; `SideRace.gd`, `SideDelivery.gd`, `SideVovinam.gd`, `SideTakedown.gd` (the five starts) |
| Headless tests | `tests/test_side_activities.gd` extended: all nine start and finish in KHÁM PHÁ CAMPUS with no director; pins and phone rows match `spots()`; `tests/test_collectibles.gd`; `tests/test_roam_events.gd` (new): each substory starts, finishes, pays once, and never within 60 s of a scare; the sims `sim_side_race`, `sim_side_vovinam`, `sim_side_takedown` for the new starts |
| Screenshots | the [M] map with pins; the "Việc phụ" tab; a card in the world and its pickup; each substory's hook |
| Risks | `StorySideActivities` talks to the story in eight places: each needs its fallback tested; card and substory spots near baked stages: keep-clear rule |

## 12. Shops

### 12.0 The frame (Wave 9 stream shops)

- `ShopData.gd` (new, `scripts/shops/ShopData.gd`): every item as data: `{id, name, price, kind, effect}`.
- `ShopUI.gd` (new): one panel in the style of the Màn 5 keyboard shop: the list on the left, the description and price
  on the right, "[Enter] Mua   [Esc] Thôi", arrows or mouse. It blocks the player's controls, does not pause the world,
  and will not open while the player is wanted ("Đang bị truy nã, chủ quán đóng cửa rồi!").
  `ShopUI.price(item)` applies `Perks.mul("stall_price")` or `"garage_price"`.
- `ShopHost.gd` (new, RoamExtras): places every shop as an `Interact` entry with a small code-built front (a cart, a
  counter, a sign), a radar blip and a map pin with its name.
- A purchase is `Progress.spend`, then `Progress.unlock` or `Buffs.eat`. Refused purchases shake the panel and say
  "Không đủ Cóc Vàng".

### 12.1 Street food (Wave 9 stream shops)

Ten places. Names are invented and sayable (18.3). Coordinates are the anchor; `find_free_spot` places the cart.

| # | Place | Where | Sells |
|---|---|---|---|
| 1 | Bánh Mì Ổ Bự | `BE6Site.stall_banh_mi()` | bánh mì, cá viên chiên |
| 2 | Trà Đá Cô Sáu Hóng | `BE6Site.stall_tra_da()` | trà đá, chè |
| 3 | Trà Sữa Đường Đời | the VinMall plaza (3568, -231) | trà sữa |
| 4 | Cà Phê Thức Tới Sáng | the VèoBus depot (3614, -483) | cà phê sữa đá |
| 5 | Nước Mía Chắc Sạch | the canal picnic bank (2809.2, 159.7) | nước mía |
| 6 | Bún Bò Bà Tám Lắm Lời | the corridor (2090.5, 72.0) | bún bò |
| 7 | Cơm Tấm Sườn Khổng Lồ | the corridor (2133.0, 231.3) | cơm tấm |
| 8 | Chè Bà Ba Mươi | the Chợ Gò Công stop (1962.7, -83.0) | chè, trà đá |
| 9 | Cá Viên Chiên Cổng Trường | the FPTU main gate (16.1, 99.5), 12 m outside | cá viên chiên, nước mía |
| 10 | Cóc Mart 24h | the campus shop (the old 7-Eleven sign) and the Màn 2 vending machine | Quái Thú, Chích Dâu, mì trộn, bánh bao |

| Dish | Price | Heals | Buff | Lasts |
|---|---|---|---|---|
| Trà đá | 5 | 15 | "Hóng chuyện": the nearest prank or card not yet done is pinned on the map once | - |
| Cá viên chiên | 15 | 25 | also dog food (11.5, `ban_cua_lu`) | - |
| Bánh bao | 15 | 30 | can be carried (see below) | - |
| Chè | 20 | 40 | - | - |
| Nước mía | 20 | 20 | "Mát người": stamina returns 50 % faster (`stamina_regen` x1.5) | 3 min |
| Cà phê sữa đá | 25 | 10 | "Tỉnh táo": nitro charges 30 % faster (`nitro_charge` x1.3) | 4 min |
| Mì trộn | 25 | 50 | - | - |
| Bánh mì | 30 | 60 | "No bụng": health returns 50 % faster out of a fight (`regen_rate` x1.5) | 4 min |
| Chích Dâu | 30 | 0 | "Chích điện": the focus bar fills 20 % faster (`focus_refill` x1.2) | 3 min |
| Quái Thú | 35 | 0 | "Hăng máu": melee damage +10 % (`melee_dmg` x1.1) | 3 min |
| Trà sữa | 40 | 30 | "Tăng động": sprint lasts 30 % longer (`sprint_time` x1.3) | 3 min |
| Cơm tấm | 45 | full | "Sườn bì chả": max health +10 (`max_hp` +10) | 4 min |
| Bún bò | 50 | full | "Chắc bụng": damage taken -10 % (`dmg_taken` x0.9) | 4 min |

Rules:
- `Buffs` (new, `scripts/shops/Buffs.gd`): static state plus one timer node created lazily under `/root` (it must
  survive the change into a lair scene, so it is not a RoamExtras node). At most three buffs at once; a fourth replaces
  the oldest; the same buff refreshes its timer. Timers pause in cinematics and menus. Buffs carry into missions: they
  are capped at 10 % on tuned numbers, and that is the reason to stop at a stall before a fight. The foot chase of
  Day 1 and the night escape set their own stamina and ignore `sprint_time`.
- Eating plays the "eat" clip for 1.5 s at the stall (a stool if there is one) and counts the dish in "Thực đơn".
- Carry: bánh bao, bánh mì and Quái Thú can be bought "mang đi" (three bag slots, `[equip] bag_1..3`) and eaten later
  from the phone's "Hồ sơ" tab. Bag items cannot be used inside a mission.
- HUD: in free roam a row of up to three small text chips ("Hăng máu 2:41") claimed at TOP_LEFT order 3, built by
  `ShopHost`. A mission or a lair scene shows one line at its start instead: "Đang có: Hăng máu, Chắc bụng".

### 12.2 The bike garage: "Tiệm Sửa Xe Tư Lốp" (Wave 9 stream shops)

Two branches: the corridor's car-repair POI (2153.8, 369.9) and beside the VèoBus depot near home (3614, -483). Slogan
on the sign: "vá lốp lấy liền, độ pô lấy tiếng".

| Line | Tier 1 (250) | Tier 2 (600) | Tier 3 (1 200) | Key |
|---|---|---|---|---|
| Pô độ | top speed +2.5 % | +5 % | +7.5 % (33.3 to 35.8 m/s, about 129 km/h) | `bike_top_speed` x1.025 / 1.05 / 1.075 on `max_speed_ms` and `slipstream_max_ms` |
| Bình nitro | burn +15 % | +30 % | +45 % (3.0 to 4.35 s) | `nitro_time` on `NITRO_FULL_S` |
| Lốp bám | drift charges nitro +15 % faster | +30 % | +45 % | `drift_charge` on `drift_charge_mult` |

Looks: đèn gầm in four colours (200 each; the rivals' underglow recipe of `SideRaceRivals`), three horns with no tune
(250 each: "Còi hơi xe tải", "Còi vịt cao su", "Còi tàu hỏa"), five paints (300 each; `OwnerBikeBuilder` gets one
colour parameter in place of its `SILVER` constant).

Rules: upgrades apply to the free-roam bike only (`FreeRoam._build_bike`). `BikeChase` and `DriftDuel` swap in their own
profile, so no mission changes. Side races and deliveries do feel the upgrades; their ranks are against a fixed par, and
the builder re-runs `tests/sim_side_race.gd` with tier 3 to confirm S is easier and Dễ is not trivial (if the bot wins
by more than 15 % of par, lower the top-speed step to 2 %).

### 12.3 Bus fares: "VèoBus" (Wave 9 stream shops)

- The 33 `bus_stop` POIs (plus the two bus-stop landmarks) are stops. A stop is found by passing within 25 m (a soft
  "ting" and "Đã biết trạm: Chợ Gò Công"); found stops are in `[done] stop`.
- [E] at a found stop: a list of the other found stops, nearest first, "Vé 10 Cóc Vàng". A 2.5 s card ("VèoBus: BE6
  đi Trạm FPT · chậm mà chắc") with one line from a pool of driver announcements, then arrival through
  `FreeRoam.travel_to` (Wave 7) with the bike parked beside the stop and the clock moved on by the trip.
- Works in every mode. Refused in a mission and at two stars or more; at one star, boarding unseen clears the star.
- The bus is the paid, anywhere cousin of Wave 7's free xe ôm (which only goes to the story marker).

### 12.4 The clothes shop: "Shop Đồ Si Tuyển" (Wave 11 stream shops2)

At Phố Thương Mại (3022.9, -391.6) with a fitting booth at the VinMall plaza. Slogan: "hàng thùng chọn lọc". Outfits
dress the on-foot hero and the rider (through `SideRewards.apply_rider` / `apply_live`). The S-rank helmet and jacket
colours stay as they are and combine with an outfit.

| Outfit (id) | Price | Look (built from `CharacterBuilder` options and code-built props) | Small ability |
|---|---|---|---|
| Bộ pijama và dép tổ ong (`outfit.pijama`) | 500 | a pastel two-piece, slippers | - |
| Áo mưa cánh dơi (`outfit.ao_mua`) | 500 | a see-through blue poncho that flaps on the bike | - |
| Ninja chống nắng (`outfit.ninja`) | 600 | hooded sun jacket, mask, skirt wrap | pedestrians do not snitch (10.1) |
| Áo ba lỗ quần đùi hoa (`outfit.ba_lo`) | 400 | tank top, floral shorts | - |
| Đồ shipper (`outfit.shipper`) | 600 | a green jacket and a delivery box | the "dắt xe" rule ignores you; deliveries pay 10 % more |
| Đồ bảo vệ (`outfit.bao_ve`) | 800 | a guard's shirt and cap | one star fades 20 % sooner |
| Võ phục Vovinam (`outfit.vo_phuc`) | 700, needs Vovinam level 1 | the blue uniform | - |
| Vest Lọ Academy (`outfit.lo_academy`) | 900, needs ending A or F | the white suit and pink shirt | gang stragglers in free roam run away |

Accessories (the hat slot): nón lá 150, mũ tai bèo 150, kính đen 150, tóc giả xoăn 150, khẩu trang hoạt hình 100, mũ
bảo hiểm "quả trứng" 100. Totals: outfits 5 000, accessories 800.

### 12.5 Prank tools: "Sạp Đồ Chơi Ba Trợn" (Wave 11 stream shops2)

At the Chợ Gò Công stop (1962.7, -83.0). Sells the four bought tools of 9.4 (500, 600, 700, 900).

### 12.6 Build notes

| | |
|---|---|
| Files | new `scripts/shops/ShopData.gd`, `ShopUI.gd`, `ShopHost.gd`, `Buffs.gd`, `BusStops.gd`, `Garage.gd`; `FreeRoam._build_bike` (three reads), `PlayerBike.gd` (nitro time and charge reads), `OwnerBikeBuilder.gd` (paint parameter, underglow) |
| Headless tests | `tests/test_shops.gd` (new): every item buys once at its price, with and without the discounts; a refused purchase leaves the wallet; `tests/test_buffs.gd`: three slots, refresh, pause, expiry, the bag rules; `tests/test_bus_stops.gd`: discovery, the fare, the refusals, the star rule; `tests/test_owner_bike.gd` extended: paint and upgrades; `tests/test_wallet.gd` unchanged |
| Screenshots | each stall front by day and at night; the shop panel; the garage with a painted, underglow bike; the bus card |
| Risks | buffs inside tuned missions (capped at 10 %, sims run with `Perks.enabled = false`); a stall placed on a baked cinematic stage (keep-clear); the three shop names on signs must come from 18.3 and nowhere else |

## 13. BE6 is home (Wave 10 stream home; the catalogue in Wave 11 stream shops2)

### 13.1 The tower outside: `BE6Builder` (new, `scripts/home/BE6Builder.gd`)

Today BE6 is the map footprint extruded with the tower tile: no door, no ground floor. In the campus builder's style,
on the `be6_outer` footprint and the site plan of 2.6:

- a two-storey podium skin with shopfront bays and a paved forecourt;
- a lobby entrance with a canopy, a lit glass front (emissive at night, group `vice_neon`), a "BE6" plaque and a notice
  board;
- the guard booth with a barrier arm, planters, benches;
- the playground: two swings, a slide, a seesaw, a bench (the swings and the seesaw move when the hero sits: [E]);
- two rows of parked bikes (the domino rows are separate nodes on top);
- a lit crown and a red warning light on the roof;
- the same entrance kit at lower detail (canopy, door, plaque) on BE1 to BE7.

The tower shell from `MapBuilder.build_building` stays (it is what the room looks through); the podium is added in front
of it. Named regulars with one catchphrase each stand at their posts by day: the guard "chú Tám" ("Xe dắt bộ nha con"),
the bánh mì lady "cô Ổ Bự" ("Ổ bự không con?"), "cô Sáu Hóng" at the trà đá ("Nghe gì chưa?"), the lift repairman
("Mai có thang."), a jogger ("Vòng thứ 40 rồi."). They are the stall owners and the faces of the BE6 pranks.

**Cinematics.** `cine_d0_wake`, `cine_day_start`, `cine_d7_intro` and the night secrets are staged at BE6 on baked
spots. New geometry there means: keep every `BE6Site.keep_clear()` circle empty, re-bake the stages
(`scripts/cine/CineStageBake.gd`), and rerun the stage and framing tests (`tests/test_story_framing.gd`,
`tests/test_story_cines.gd`). This is the stream's first task after a spike, not its last.

### 13.2 The room: "Phòng 0611"

- **Where.** Inside the tower shell at `BE6Site.room_origin()` (sixth floor, 19.2 m up). Not a separate scene: a fade
  and `player.teleport`, so there is no load. [E] at the lift: "Lên phòng 0611"; [E] at the room door: "Xuống sảnh".
- **Size.** 6 x 4.5 m, 2.8 m high, about 200 small meshes. One wall is a window onto the real map: the tower's walls
  are one-sided, so from inside the city shows through. The builder checks this with a screenshot first; if the facade
  blocks the view, the fallback is a window quad that shows a camera-facing sky gradient.
- **Fixtures.**

| Fixture | [E] |
|---|---|
| Bed | "Ngủ": completes a bed beat; in a free beat "Ngủ tới tối". The pink bed marker outside keeps working, so nobody has to come up |
| Wardrobe | "Tủ đồ": outfits, helmet and jacket colours; "Thay đồ cắt đuôi" (10.3) |
| Desk and laptop | "Làm đồ án" (the class, 7.1), "Chợ mạng" (the decoration shop, 13.3), "Hồ sơ" (4) |
| Shelf | trophies, placed automatically: the lost-card board with 30 slots; one trophy per boss beaten (Sói Xám's helmet, Alexander's sunglasses, Dolly's mask, Za Mẫn's katana, Thị Lọ's wig, Văn Lọ's vase); a poster per ending reached |
| Mini fridge (class reward) | holds the three bag items |
| Slots for decoration | 4 on the walls, 4 on the floor, 2 on the desk, 1 bedspread |

- **Rules.** No weapons and no pranks inside (`mayhem_blocked`). A wanted player cannot come up while a pursuer has
  line of sight; inside, heat decays five times as fast. The crowd and traffic keep running below (the spawners follow
  the player's x and z); the stream measures the physics frame from inside the room.

### 13.3 Decoration (the catalogue and the earned items)

Bought at the laptop ("Chợ mạng Chốt Đơn", the item appears at once with a "ting"):

| Item | Price | Slot |
|---|---|---|
| Poster Cóc Vàng | 100 | wall |
| Poster "Học thật, đậu thật" bị gạch chéo | 150 | wall |
| Lịch treo tường còn nguyên tháng Giêng | 150 | wall |
| Đồng hồ treo tường chạy sai giờ | 150 | wall |
| Quạt máy | 150 | floor |
| Thảm xốp ghép | 150 | floor |
| Cây kim tiền | 200 | floor |
| Bàn xếp ăn mì | 200 | floor |
| Dây đèn nháy | 200 | wall |
| Bộ chăn hoa mẫu đơn | 250 | bedspread |
| Đèn ngủ neon hồng | 300 | desk |
| Ghế lười | 300 | floor |
| Tủ mì gói | 300 | floor |
| Bể cá vàng | 500 | desk |
| Dàn loa (plays the bike radio's stations, 15.6; silent without the owner's tracks) | 600 | floor |
| Ghế gaming | 700 | floor |

Total 4 400. Earned, 14: the ten class rewards of 7.2, the gold toad of the 100 % milestone, the "pô độ" sticker and
the bus ticket of the substories, and the "Thẻ sinh viên vàng" of the thirty cards.

### 13.4 Build notes

| | |
|---|---|
| Files | new `scripts/home/BE6Home.gd` (RoamExtras: builds the outside and the room, owns the fades), `BE6Builder.gd`, `RoomBuilder.gd`, `RoomDecor.gd`; `StoryRoam.gd` (the bed fixture completes a bed beat) |
| Headless tests | `tests/test_be6_home.gd` (new): every fixture is reachable; the room's bed completes a bed beat and a free beat; entry is refused while seen and wanted; decoration items appear in their slots after `Progress.unlock`; the baked cinematic stages at BE6 still pass their bake test; `tests/test_mayhem_perf.gd` standing in the room |
| Screenshots | the lobby by day and at night, the playground, the view from the room's window by day and at night, the room empty and full, and before and after pairs of the BE6 cinematics |
| Risks | the cinematic bakes (the stream's first task); the see-through window (fallback given); a player who jumps out of the room: the room is closed geometry and the door is the only exit |

## 14. The look package

### 14.1 Ground rules

- Sunset is the reference (`world_05` of the 2026-11-17 shots). When a colour or brightness choice for day or night is
  in doubt, move it toward what sunset already does.
- Keep what the reviewers marked as good: the `ViceStyle.LOOKS` tables, the restrained post-processing (no grain, no
  permanent vignette), `LookPresets` layering, `NightRoads` (hundreds of lamps as MultiMeshes, four real lights), the
  merged footprint chunks of `MapBuilder`, the PS2 heads, the `Readability` rim. No SDFGI, SSAO, normal maps, toon
  outlines, real reflections, moving sun, unique building models or smoother characters.
- Everything is drawn by code (Pillow generators at the repo root, or GDScript). No AI images, no photo textures.
- Wave 7 lifts the night to a readable floor and fixes the plain visual bugs. This package starts from there.
- Nobody on the team can tune by eye except the owner, and the owner has little time. So every slice ships two or three
  candidate value sets behind the look switch (14.5), and proves itself with before and after screenshots of the same
  views (2.7).

### 14.2 The night emissive pass (Wave 8 stream city)

50 of the story's 84 beats are at night. Today no sign glows, every window of a tower is lit the same at energy 0.12,
and the teal "BÁNH MÌ" band is lit as if it were a window.

1. **Sign emission from a map, not a pixel test.** `generate_city_textures.py` writes an emission map beside every
   facade (`city_<style>_facade_e.png`): sign bands in their own colour at full value, windows at 30 to 45 %.
   `ViceStyle._window_light` and `window_emission_texture` use that map instead of the test `b > r + 25 and b > 76`.
   Shophouse and mall emission energy 1.6, above the night glow threshold 1.4 of `night_city`, so signs bloom and
   windows do not.
2. **Scattered windows without a shader.** `MapBuilder._emit_walls` also writes `uv2 = (uv + per-building offset) / 8`.
   The tower and beverly emission texture becomes an 8 x 8 grid of the window tile in which about 35 % of the cells are
   lit, in three colours (warm 60 %, cool white 25 %, television blue 15 %), a few brighter. The material sets
   `emission_on_uv2`. A tower then shows a pattern that repeats every 8 storeys and shifts per building.
3. **Rooftop warning lights.** One MultiMesh of small red emissive boxes on the plant room of every building of 10
   storeys or more (53 in the map data). One draw call.
4. **Shutters at night.** The shophouse material keeps one alternate albedo with the shutters down;
   `ViceStyle._night_layers` swaps it in at night (the shops are open by day, 14.3).

| Look-switch set | Window energy | Sign energy |
|---|---|---|
| đêm A (soft) | 0.5 | 1.2 |
| đêm B (default) | 0.8 | 1.6 |
| đêm C (loud) | 1.1 | 2.0 |

Tests: `tests/test_city_textures.py` (the emission maps exist, sign bands are brighter than windows, the lit share is
30 to 40 %); `tests/test_mapbuilder.gd` (UV2 present, mesh counts unchanged); `tests/test_vice_style.gd` (night swaps
the albedo and restores it). Shots: Nguyễn Xiển at night, the BE towers from the plaza, the VinMall, the corridor
shophouses, each in the three sets, with mean brightness. Risk: bloom blow-out (three sets, the middle is the default).

### 14.3 Shophouse fronts (Wave 8 stream city)

2 578 of the 2 691 buildings share three fronts, show shopfronts on all four sides, and are shuttered at noon.

1. **A larger atlas**, 2048 x 1024 (`assets/textures/city_shophouse_facade.png` regenerated): a top row of eight
   different fronts at about 64 px per metre, drawn open for business (a dark interior, shelves, plastic tables, a bike
   drawn flat), and a bottom row of side and back walls (plain plaster, stains, small windows, air-conditioner boxes,
   and the stencilled "KHOAN CẮT BÊ TÔNG" adverts with an obviously made-up number, "0123 456 789").
2. **Front or side.** For each wall edge, test whether a carriageway lies within 14 m along its outward normal
   (`MapBuilder._near_carriageway`). Fronts get a shopfront bay; other edges get the side-wall row.
3. **Whole bays.** On a front edge use `n = max(1, round(length / 4 m))` bays and stretch `u` to fit, so no sign is cut
   at a corner (`_emit_facade`, `_msft_bay`, `TILE_W`, `SHOPHOUSE_BAY_M`; update the UV contract in the file header).
4. **Tint per building.** Wall plaster is drawn near-white and multiplied by a pastel vertex colour picked from the
   building id (six tints; `vertex_color_use_as_albedo`). Eight fronts times six tints is 48 looks from one material
   and the same draw calls.

The eight fronts (sign words from 18.3, never a real brand): TRÀ SỮA, TẠP HÓA CÔ BA, BÁNH MÌ, SỬA XE, CẮT TÓC NAM NỮ,
PHOTOCOPY, NET CỎ 5K, CƠM TẤM.

Tests: `tests/test_city_textures.py` and `tests/test_mapbuilder.gd` change with the UV contract (whole bays on fronts,
side row on other edges). Shots: the same three streets as `world_12`, `world_35`, `people_11`, by day and at night.

### 14.4 The ground (Wave 8 stream city)

The striped lawn is half of most daytime frames and runs from the kerb to the shutters.

- **A paved apron**: a 3 m ribbon in the `sidewalk` material outside every kerbed carriageway, emitted the way kerbs
  are (`MapBuilder._emit_kerbs`), flat at y = 0.005 so no collider changes. Lawn stays in parks and open land.
- **A calmer ground**: a code-drawn two-tone ground for the vice style (two flat tones and a few drawn tufts, an 8 m
  tile with no visible grid), in `MapBuilder._build_ground` and the 12 km plane of `FreeRoam._build_ground`. The tone
  moves from saturated green toward the dusty olive of the sunset look. Two sets behind the look switch.
- **Parks**: tree clumps in the park areas (the existing tree MultiMeshes), so the big lawns have shape.

Shots: `world_01`, `world_08`, `world_10`, `world_35` again. Test: the apron mesh exists for kerbed roads only and adds
no collider.

### 14.5 The look switch (Wave 8 stream city): `LookSwitch` (new, `scripts/look/LookSwitch.gd`, RoamExtras)

[F10] in KHÁM PHÁ CAMPUS cycles the candidate sets of whatever the current time of day offers (the night sets of 14.2,
the ground sets of 14.4; later the sky, rain and street sets) and shows the set's name for 2 s at TOP_CENTER
("LOOK · đêm B · cửa sổ 0,8 · biển 1,6"). The pick is saved in `user://look.cfg` (through `SaveFile`, with the usual
headless guard) and applies everywhere, story included. The owner rides one street, presses the key a few times and
keeps what looks best: a five-minute choice instead of a tuning problem nobody can see.

### 14.6 The street layer (Wave 10 stream street): `StreetLayer` (new, `scripts/roam/StreetLayer.gd`, RoamExtras)

Between the kerb and the walls there is nothing that says Thủ Đức. Players of "Quán Phở Anh Hai" praised exactly the
ordinary things: the green plastic stools, the red sign with yellow letters, the drilling adverts. Three sub-layers,
each one standing alone.

**Overhead (everything above 2.6 m, so nothing blocks the player or a camera):**
- vertical sign boxes sticking out from shopfronts (the lightbox every Vietnamese street has), text from the 88 map
  POIs' fictional display names first, then from the list of 18.3; the sign material emits at night with the sign
  energy of 14.2;
- awnings over front bays (the unused `awning_blue.png`, `awning_red.png`);
- concrete power poles with a drooping, tangled wire bundle strung pole to pole (the unused `wire_pole.png`);
- air-conditioner boxes; red banners with yellow letters across side streets ("KHU PHỐ VĂN HÓA", "CHÀO MỪNG TÂN SINH
  VIÊN", "CẤM ĐỔ RÁC").
- Built like the footprint chunks: merged into one mesh per 128 m cell with UVs baked into a code-drawn sign atlas
  (`generate_street_textures.py`, new), visibility range 300 m.
- The floating `Label3D` place names over poles go: a POI's name is now on its sign.

**Ground props (only where at least 2.5 m is free between kerb and wall, tested with the road index of `MapBuilder`):**
- rows of parked motorbikes nose-in (reuse `FPTUCampusBuilder.build_motorbike_multimesh`);
- red and blue plastic stools and low tables (`PropBuilder.build_stool`, `build_table`), a trà đá glass rack;
- carts with an umbrella (`build_umbrella`): bánh mì, nước mía, cá viên;
- green wheelie bins, potted plants, a lottery-ticket stand, a shipper asleep on his bike;
- one MultiMesh per prop kind per 160 m cell (the `NightRoads` pattern);
- seated people: at about a quarter of the stool sets, a baked, posed person (`CrowdImpostors.bake_variant` with the
  "sit", "eat" and "phone" clips).

**Vietnamese details (small textures and props, all drawable in code):** the stencilled "KHOAN CẮT BÊ TÔNG" on walls
and poles; "CẤM ĐỔ RÁC" boards; a wifi-password card taped to a stall; a lobby notice board with a fee reminder; the
lift's "Sức chứa 10 người" sticker; a faded "Lọ Academy: Học thật, đậu thật" billboard every 600 m or so on the
corridor (the story's own brand, so the world advertises its villain).

Rules and numbers:
- Density: on a primary or tertiary road one ground set per 25 m of eligible frontage, on a residential road one per
  60 m; one tall landmark prop (a banner, a billboard, a cart with an umbrella) at least every 600 m of the BE6 to FPTU
  route, which is one thing to notice every 40 s at riding speed.
- Colliders: none on small props; carts and bike rows stand on the wall side of the strip and get one box each.
- Keep-clear: the cinematic rule of 2.7, and nothing within 8 m of a story anchor, a side-activity start, a shop or a
  bus stop.
- Two density sets behind the look switch ("phố thưa", "phố đông").

Tests: `tests/test_street_layer.gd` (new): no prop inside a carriageway, a building, water or a keep-clear circle;
counts inside the density band; the cell meshes carry a visibility range; `tests/test_mayhem_perf.gd` and
`tests/test_bike_perf.gd` with the layer on. Shots: the three reference streets by day and at night, and the F3
overlay's draw-call figure before and after (the builder reports it). Risks: draw calls (ranges bound them); narrow
streets with about 1 m of room (the 2.5 m test); walking through props (wall side, a few boxes).

### 14.7 The crowd (Wave 10 stream street)

24 clean people repeat about 26 times each; up close the cloth reads as stains and the pose as a mannequin.

- **Street archetypes**, 16 looks per zone instead of 8 (`CrowdImpostors.VARIANTS_PER_ZONE`, `ZONE_PRESETS`; new presets
  in `CharacterBuilder._outfit_for`). Silhouette first: hat, mask, belly, bag.

| Preset | Look | Zones |
|---|---|---|
| `ninja_lead` | hooded sun jacket, mask, skirt wrap, half helmet in hand | road, residential |
| `co_do_bo` | an aunty in a floral two-piece and a nón lá | residential, road |
| `shipper` | the courier look of `StoryCast` with a box | all |
| `ve_so` | a lottery seller with a board of tickets | road |
| `cong_nhan` | a worker's vest (the Worker body) | road |
| `hoc_sinh` | a pupil: scale 0.8, white shirt, red scarf | residential |
| `chu_bung_bia` | an uncle in a tank top with a belly (Anh Duy's body width) | residential, road |
| `chay_bo` | a jogger with a towel | residential |
| `xe_om` | a faded jacket, the helmet still on | road |
| `ganh_hang` | a vendor with two baskets on a shoulder pole | road, residential |
| `van_phong` | shirt, lanyard, iced coffee in a bag | campus, road |
| `ong_cu` | an old man, hands behind his back, slow stroll | residential |
| `bao_ve` | a guard's shirt and cap | campus, residential |
| the existing `student`, `casual`, `lecturer` | as today | campus mostly |

- **Head gear**: a nón lá (a cone), a bucket hat, a face mask (one quad), a half helmet; the hat fit node of `PS2Head`.
- **Grubbier, funnier faces**: an overlay pass in `generate_character_textures.py`, picked by seed: eye bags, a
  sunburnt nose, a mole, sweat drops, a gold or a missing tooth in the "happy" cell, uneven brows, stubble, a plaster
  on the cheek, thick glasses. No likeness of any real person.
- **Cloth and pose**: replace the blotchy "folds" texture with a flat two-tone shade and drawn seams (collar, placket,
  pocket); relax the idle pose (arms closer to the body); close the neck gap on the women's bodies.
- **Blob shadows**: a dark radial quad under every person and vehicle (the lamp-pool recipe turned dark); one MultiMesh
  for the far tier.

Tests: `tests/test_crowd_impostors.gd` extended (48 variants, each zone's mix, bakes cached, load time inside the
budget the test already has); a face-atlas check that all eight cells exist for every overlay. Shots: `people_01`,
`people_05`, `people_06`, `people_15` again plus a crowd at each zone. Risk: load time (bakes are cached); the
perf gates are crowd gates, so this stream is xhigh.

### 14.8 Vehicles (Wave 11 stream look3)

- Loads and passengers on about a third of the scooters, baked as extra meshes: a shipper box, a tower of crates,
  water jugs, a potted tree, a pane of glass, a pillion passenger, a family of three with a dog. Visual only; the
  collision boxes per kind stay.
- A second scooter outline (an underbone "xe số").
- Code-built cars with one loud feature each: a taxi with a roof lamp, a 16-seat van, a three-wheeled "ba gác".

### 14.9 The sky (Wave 11 stream look3): `SkyDome` (new, RoamExtras) and a sky shader

A `shader_type sky` that keeps each look's top and horizon colours and adds a third band at the horizon, a large sun
disc with a halo at dawn and sunset, a moon disc and hash-based stars at night. It does not use `TIME` and skips detail
in the radiance pass, so the sky is not re-rendered every frame. Clouds are a mesh: one unshaded, fog-free dome that
follows the camera with a code-drawn streak texture scrolling slowly, tinted per look (pink underside at sunset, dark
violet at night). Checked against every look and the indoor look. Two sets behind the look switch (few clouds, many).

### 14.10 One rainy night (Wave 11 stream look3): `RainNight` (new, RoamExtras) and the look `rain_night`

"Đêm mưa" is one extra free-roam state, added to the [T] cycle in KHÁM PHÁ CAMPUS after night, and used by the story
for the free-roam nights of Day 2 and Day 6 (a field `"weather": "rain"` on those beats).

1. Wet asphalt: the shared asphalt material at roughness 0.35 with specular on, saved and restored the way
   `NightRoads._shared_materials` does for lane paint; lamp lights' specular from 0.3 to 1.0.
2. Reflection streaks: under each lamp head and each lit sign, one additive quad stretched along the road (a MultiMesh
   like the lamp pools).
3. Puddles: a few glossy dark discs per cell near the kerbs (the `SwordDuel` puddle recipe).
4. Rain: the `RoadEvents` emitter attached to the camera, with short, thin, low-alpha streaks. Never thick white.
5. The look: fog pulled in to about 300 m, saturation up slightly. Screen-space reflections only at quality CAO.

Looks only: grip does not change. The dry round trip is tested. The rain bed sound is in 15.5.

### 14.11 Towers, horizon and small fixes (Wave 11 stream look3)

- Tower and mall facades: a coarser tile with floor bands, a ground-floor base and a crown, so the "graph paper" and
  its moiré go; the mall gets its own tile.
- A skyline ring: one cylinder of radius 2 500 m that follows the camera, unshaded, with a code-drawn alpha silhouette
  tinted to the look's fog colour and a sparse row of emissive dots at night.
- The open-world canteen hall gets a tiled floor and furniture (the Day 4 brawl happens on a lawn today).
- Palm trunks thinner and ringed; a slow UV scroll on canal water; a 1.5 s cross-fade when the time of day changes;
  SMAA tried at TRUNG BÌNH and CAO; the sidewalk tile raised to 4 m.

## 15. The audio package

### 15.1 Cue variation (Wave 8 stream sound): `SfxVary` (new, `scripts/audio/SfxVary.gd`)

Every punch and gunshot is one sample at one pitch. One helper, called by the five pool play functions
(`Impact.sound`, the cue pool of `PlayerCombat`, `GunFight.play_cue`, `WeaponDirector.play_cue`, the cue function of
`BikeChase`): `SfxVary.apply(player, cue)` sets a random pitch and volume by cue class, never repeats the previous
pitch, and uses a seeded generator so tests stay deterministic.

| Cue class | Pitch | Volume |
|---|---|---|
| body impacts and whooshes | plus or minus 1.5 semitones | plus or minus 1.5 dB |
| gunshots | plus or minus 0.7 semitones | plus or minus 1 dB |
| ringing cues (`keng`, `parry_ring`, `sword_clang`) | plus or minus 0.3 semitones | none |
| hit markers, UI, cinematic cues | none | none |

- Three variants for the six most repeated cues (`punch`, `thud`, `body`, `whoosh_hit`, `shot_pistol`, `staff_hit`):
  the same recipe with a different noise seed and 8 % different decay and start frequency, picked round-robin.
- A combo ladder: hit n of a combo plays its `thud` layer one semitone above hit n-1 (four steps at most); the
  finisher drops an octave.
- Cinematics are untouched: their cues are timed and reviewed.

### 15.2 Music levelling by a gain file (Wave 8 stream sound)

The owner's tracks spread over 22 LU (measured: `.claude/reviews/2026-11-17/audio_loudness.tsv` in the main checkout).

- `assets/data/music_gains.json` (new, slot name to dB; it holds no audio): the gain that brings each slot to
  -14 LUFS, capped so the true peak stays under -1 dBTP. The first version is computed from the reviewer's TSV, so no
  tool has to touch the owner's music.
- `tools/music/gains.py` (new, beside `beatfit.py`, same ffmpeg call): re-measures a folder read-only and prints the
  table; with `--write-user` (run by the owner, or with the owner's word) it writes `user://music_gains.cfg`, which
  overrides the shipped table when the owner swaps a track.
- One reader, `CineAudio.slot_gain_db(slot)` (new), applied wherever a music player sets its level: `MusicDirector._slot_db`,
  the music player of `CinePlayer`, `CineReplay`, `NightMusic`, `StoryVideo`.
- Loudness that is meant as a joke goes into `MusicDirector.SLOT_DB` on purpose: `meme_coffin_dance` +3 dB,
  `night_escape` +3 dB. The three very quiet tracks with a wide range (`stage3_classroom`, `mission_corridor`,
  `stage5_canteen`) are accepted at about -18 LUFS.
- `tools/check_owner_media.gd` warns when a present file has no gain entry.
- A levelled soundtrack sits lower than today's loudest tracks: the default Music level rises from 0.8 to 0.9 if the
  builder's check of five back-to-back sequences (free roam, the Night Building, the Day 3 yard, Day 5, the cinematics)
  shows the median dropped.

### 15.3 Footsteps and landings (Wave 8 stream sound): `Footsteps` (new, `scripts/audio/Footsteps.gd`, RoamExtras)

- A stride accumulator in `ThirdPersonController` emits `stepped(speed_class)`: distance on the floor divided by a
  stride (walk 0.7 m, jog 1.1 m, sprint 1.6 m). Driven by distance, never by a timer. The existing `landed(kind, drop)`
  signal gets its first listener.
- Surface from position, not physics materials: road and building polygons of `MapData` in the open world; a lair or a
  stage scene passes one fixed surface (`Footsteps.attach_to(player, "tile")`).
- Four surfaces, four variants each, plus or minus 1 semitone, never the same variant twice. Synthesized, since no pack
  is granted:

| Surface | Recipe |
|---|---|
| asphalt, concrete | a 12 ms noise burst band-passed 1.2 to 3 kHz over a 60 Hz thump at -12 dB |
| tile (campus, mall, indoors) | a sharper 8 ms click at 2.5 to 5 kHz |
| grass | 40 ms of soft noise at 400 to 1 500 Hz with a slow attack |
| metal (the yard, the tower gantries) | 180 Hz and 720 Hz ringing for 60 ms plus a click |

- Levels: walk -18 dB, jog -12 dB, sprint -8 dB; +4 dB in stealth and horror scenes so the noise model that enemies
  already use is audible to the player. Off while mounted, in cover and in cinematics.
- Landings: soft is a double step; a roll is a cloth rustle and a thump; a splat is `body_fall` (exists in `CineAudio`).

### 15.4 Stingers for the mute systems (Wave 8 stream sound)

`RoamStingers` (new, `scripts/audio/RoamStingers.gd`, RoamExtras) listens to signals that already exist, so it edits
almost nothing; where no signal exists the owner of the file adds one emit line.

| Moment | Sound (all synthesized) | Hook |
|---|---|---|
| a star gained | a rising two-note blip, one step higher per star | `WantedDirector.stars_changed` |
| the search ends, the level clears | a falling blip; the existing `success` | `stars_changed`, `cleared` |
| an officer first sees the player | a pea whistle "tuýt tuýt" in 3D from the officer: a 2.9 kHz sine with a 35 Hz wobble, 8 % breath noise, two 0.18 s blasts; one per officer per sighting, 6 s apart | a new signal `Officer.spotted` |
| police bikes | one looping 3D siren per active police bike, two at most (the `alarm_siren` recipe pitched up) | `RoamTraffic.police_arrived` |
| "BỊ TÓM!" | a stamp slam (`toang_sting`) and the music cut dead with `record_scratch` | `WantedDirector.busted` |
| mission failed | `sad_trombone`, music ducked | a new signal on `StoryFail.show_fail` |
| a big choice is open | a low heartbeat bed; a heavy confirm on the pick | `StoryChoice.chosen` and one emit on open |
| the weapon, emote and prank wheels | a tick per segment (pitch by segment), a soft open and close | `RadialWheel.opened`, `closed`, `cycled`, `selected` |
| the phone | open, close, tab change, message in | `StoryPhone.opened_changed`, `text_received` |
| a vehicle blocked behind the player | the horn wav at a random pitch, 3D, one per 3 s in the scene | `RoamTraffic.blocked` (10.1) |
| a prank, a card, a class level, money | a rubber stamp; a card flip; a school-drum hit; the existing `cash` | `Progress.bus()` signals |

### 15.5 Ambience by district and time, and traffic sound (Wave 10 stream sound2): `RoamAmbience` (new, RoamExtras)

- **Beds** (2D loops, cross-faded by zone and time of day, updated at 4 Hz). Zones from `MapData`: BE6 residential, the
  road corridor, the mall, the campus, the canal. Only the layers that synthesis does well are built:

| Bed | Content and recipe |
|---|---|
| night, everywhere | crickets (a 4.5 kHz sine in three-pulse chirps at 20 Hz with random gaps), a gecko now and then (a two-syllable croak repeated five to seven times, slowing), a far dog |
| campus by day | cicadas (noise band-passed at 4 to 6 kHz, amplitude-modulated at 120 to 180 Hz, swelling over 6 to 10 s, two detuned voices) |
| residential by day | birds (short sweeps between 2 and 5 kHz in random groups) over quiet air |
| canal | lapping water, frogs in call and answer (300 to 600 Hz pulses with a formant) |
| rain (14.10) | the sprinkler loop recipe, wider and softer |

  A synthesized city wash or crowd murmur sounds like static, so those two layers are optional owner files
  (`user://sfx/amb_city_day`, `user://sfx/amb_walla`) and silent without them. Appendix A names sources.
- **Traffic.** Four 3D emitters that re-attach every 0.25 s to the four nearest active vehicles
  (`RoamTraffic.vehicles_near`). Each plays the engine loop at a pitch from the vehicle's speed, at -10 dB, 45 m range;
  a bus an octave down. Set the position before `play()`; no Doppler (recycled vehicles teleport).
- **Crowd.** No voices (the no-real-voice rule). The optional walla bed scales with the nearby pedestrian count.
- The whole ambience ducks 10 dB in cinematics and in missions with their own track.
- Each layer has a level in one table and can be set to zero: a poor synthetic bed is worse than silence.

### 15.6 The bike radio (Wave 10 stream sound2): `BikeRadio` (new, RoamExtras)

Only the owner's own tracks, only what is already on disk. Nothing is synthesized and nothing is downloaded.

- **Stations** are lists of existing music slots grouped by mood, written in `RadioData.gd` from
  `docs/NHAC_CAN_TAI.md` and `docs/dev/MUSIC_CUTS.md` (read them, do not edit them): "Sóng Xưa FM" (the oldies),
  "Tốc Độ FM" (the eurobeat and chase tracks), "Đêm Tím FM" (the synth and night tracks). An optional folder
  `user://music/radio/<station>/` lets the owner add songs. A station with no playable file does not appear.
- **Unlock.** A mission's song joins the radio when that mission has been finished once, so the radio never spoils a
  mission's first hearing.
- **Keys.** [N] on the bike: off (today's roam track), then each station in turn. Between stations a 0.3 s burst of the
  existing `static_burst` and a typed one-line "DJ" joke in the blip voice ("Bạn đang nghe Sóng Xưa FM: nhạc cũ hơn
  cả đề thi năm ngoái"). The next song is warmed through `MusicDirector.warm` before the current one ends.
- **Getting off the bike:** the song drops to a 900 Hz low-pass and -12 dB for 2 s, as if heard from the parked bike,
  then fades, and the ambience takes over. Getting back on resumes it (`RESUME_SLOTS` already does this).
- **Music that follows mischief:** the roam slots and the radio join `TENSION_SLOTS`, driven by the wanted heat: calm
  is a little dull and 4.5 dB down, mayhem is bright and full. Filter and level only; never the notes.
- **An optional owner slot `roam_wanted`:** at two stars or more the radio cross-fades to it and back when the search
  ends. Without the file, the tension rise alone.
- On foot the roam track stays as today. (Whether on-foot roam should keep a song once the ambience exists is the one
  audio question left for the owner; nothing is built on either answer.)

### 15.7 Audio jokes in the world (Wave 10 stream sound2)

Each is a 3D emitter with one mischief interaction.

| Joke | What plays | Interaction |
|---|---|---|
| Karaoke at the trà đá table (BE6, night) | the loa kẹo kéo's existing bolero stream through an echo (0.18 s, feedback 0.5), a blip-voice "singer" sliding off pitch, a feedback squeal now and then | kick the speaker: `record_scratch`, the crowd "ồ", `sad_trombone`; the neighbours chase (one star) |
| The vendor's megaphone | a scooter doing the rounds with a recorded cry as gibberish in the right tones: `DialogueVoice` turns "Bánh mì Sài Gòn đặc biệt thơm bơ" into its tone contour; band-passed 500 to 3 000 Hz with drive; a 2 s gap | honk at it and it answers with a longer cry |
| The school drum | three beats and a roll at class change (the existing `drum` cue) | the prank `trong_truong` |
| Gecko, rooster, dogs | a gecko at night, a four-note rooster at the dawn preset, the existing `bark` answering the bike horn | - |
| Guards' ringtones | in stealth missions a guard's phone rings every 40 to 60 s (`ringtone_synth` exists), giving his position away | a stealth tell |
| The neighbour's radio | an optional owner file `user://sfx/neighbor_radio` through a small-radio band-pass from a BE6 window; silent without the file | - |

Not built: an ice-cream cart with a synthesized jingle (it would be code-made music). The cart rings a bicycle bell.
The loa kẹo kéo's synthesized bolero stays as the approved exception of the rules file.

### 15.8 The mix (core in Wave 8 stream sound; the rest in Wave 11 stream sound3)

Wave 8:
- Every music player routes to `MusicBed` (which sends to `Music`): cinematic music, replays, the owner's videos and
  the four night tracks sit on `Music` directly today. The user's slider then belongs to the user alone.
- One ducking path on `MusicDirector`: `duck_request(owner, db, fade)` and `duck_release(owner)`; the deepest request
  wins. It wraps Wave 7's `GameFX.set_music_duck`. The horn, the scares, replays and the fight-end duck use it. The old
  method names stay as thin wrappers (tests assert them).
- A `Voice` bus under SFX for the blip voices, and a compressor on `MusicBed` side-chained to `Voice`: music dips 4 to
  6 dB under dialogue and radio lines by itself.
- A `World` bus under SFX for gameplay sounds with a limiter of its own, so stacked hits no longer pump the music.

Wave 11:
- A low-pass on `World` that the slow-motion owners drive (bullet time, the last-enemy orbit, the weapon wheel):
  1.2 kHz while time is slowed, and `pitch_scale` 0.8 on cues started during slow motion.
- A reverb send that interior scenes switch on at load (Night Building, basement, tower, canteen): a small room,
  15 % wet. Per scene, not `Area3D` zones.
- `focus_muffle(true)` while the pause menu is open.

### 15.9 Synthesis quality (Wave 11 stream sound3)

Soft clip instead of a clamp in `_to_wav` (`x / (1 + |x|)` scaled to the peak, the `_drive` helper); an optional
44.1 kHz rate per cue (shots, glass, whistle, cicadas); whooshes as noise through a sweeping band-pass with a
sine-shaped swell; gunshots in three layers (a 3 ms crack, a 180 to 60 Hz body, a band-passed tail with two early
echoes outdoors); a second harmonic and a 2 ms click on `tick` and `pop`; envelopes on bare beeps; a 2 s engine loop
with harmonics a laptop speaker can play. Cue lengths and loop points do not change (the tests check them).

### 15.10 Build notes for audio

| | |
|---|---|
| Headless tests | `tests/test_sfx_vary.gd` (new): ranges per class, no repeat, determinism; `tests/test_music_gains.gd` (new): every slot of `MusicDirector.all_slots()` resolves a gain, the cap holds, a user file overrides; `tests/test_footsteps.gd` (new): steps per distance at each speed, the surface table, silence while mounted; `tests/test_stingers.gd` (new): each signal of 15.4 plays its cue once (through the cue log); `tests/test_music.gd` and the horror tests still pass with the duck wrappers; later `tests/test_roam_ambience.gd`, `tests/test_bike_radio.gd` (a station with no file is absent, unlock by mission, resume) |
| Listening | agents cannot hear. Each audio task ends with a short list for the owner: where to stand and what to listen for |
| Risks | too wide a pitch range sounds comic on gunshots (keep the table); footsteps at the wrong rate are worse than none (distance-driven); a whistle that nags (one per sighting); bus renames break tests (wrappers) |

## 16. The feel package

### 16.1 The free-roam bike's steering (Wave 8 stream ride)

Today the turn rate is `steer_speed (2.2) x clamp(speed / max_speed_ms, 0.25, 1)`, so the free-roam bike turns on a
15 m circle at city speed and at 126 degrees a second at 120 km/h: the reverse of what a rider expects.

- An optional profile key `steer_curve`: turn rate by absolute speed, linearly interpolated.
  For `PlayerBike.OWNER_PROFILE`: 0 m/s 1.1, 6 m/s 1.5, 14 m/s 1.5, 22 m/s 1.35, 33 m/s 1.1 rad/s. That is a 4 to 9 m
  circle in town and 30 m at top speed, which still changes lane in under half a second.
- Profiles without the key (the stage profile, the chase, the duels) keep today's formula, so no tuned mission changes.
- A drift that slides: while drifting with the lane clamp off, the travel direction lags the nose by up to 15 degrees
  (blended at about 4 per second).
- Tuning: `tests/test_bike_feel.gd` gains the circle radii at 20, 40, 80 and 120 km/h; `tests/sim_side_race.gd` and the
  delivery pars are re-run on the owner profile and their par times corrected if the bot's times move by more than 3 %.

### 16.2 Speed and near misses outside Màn 1 (Wave 8 stream ride): `RideFeel` (new, `scripts/roam/RideFeel.gd`, RoamExtras)

- Speed lines: the unused `FxPool` kind "speed_lines" in front of the camera above 75 % of top speed and during nitro
  (two emitters at most, the pool's budget).
- Road shake from 0.008 m to 0.02 m above 90 km/h (`CameraRules`). The speed FOV is already strong: no change.
- Near misses in free roam and in the chases: `PlayerBike.near_miss(chain)` shows "SÁT NÚT x3" as a centre popup, a
  chain counter with its 6 s window, a pulse on the nitro gauge; at chain 5 a one-second boost (the slipstream boost
  path). Free roam pays Cóc Vàng at x5 and x10 (3.2). `BikeChase` and `DriftDuel` get the popup only.
- The stat `best_chain` and the kilometre counter live here.

### 16.3 Looking around on the bike (Wave 8 stream ride)

The mouse adds a look offset to `BikeCamRig`: yaw up to 150 degrees each way, pitch from -10 to +25 degrees, the
sensitivity of `UserPrefs`. It recentres after 1.5 s without mouse motion on a spring of about 4 rad/s, and at once
when the nitro fires. Hold [C] to look behind. While the offset is large the camera looks at the bike, not at the point
ahead. The framing tests of the bike camera keep the locked yaw: the offset exists only after the mouse has moved.

### 16.4 Gun handling (Wave 8 stream fight)

Wave 7 scales the aim sensitivity by the zoom and slides into cover. On top:

- **Headshots.** A hit above 1.45 m on the target's capsule (minus its crouch drop) does 2.4 times the damage: one
  pistol bullet (25) knocks out a 60 HP gunman. A higher tick, the popup "TRÚNG ĐẦU", and a line on the rank card.
  Shield guards keep their pallet rule.
- **Bloom.** +0.4 degrees per pistol shot, decaying at 3 degrees a second, drawn by the crosshair gap
  (`WeaponHUD.Crosshair`, `spread_px`).
- **Cover shuffle.** [A] and [D] move to the next slot on the same cover face (slots are 1.1 m apart).
- Tuning: `tests/sim_gunfight.gd` and the Day 3, 5, 7 sims on both difficulties. If Thường drops under 1 fail mean,
  raise `GunData.DIFF_SHOOTERS` from 4 to 5 on Thường before touching anything else.

### 16.5 Gameplay animation from the 89 CC0 clips (bake and two batches in Wave 8 stream fight; blades in Wave 10)

Gameplay bodies animate from nine clips while cinematics use a retargeter and the Quaternius Universal Animation
Library (`assets/models/quaternius/anim_library/`, 46 + 43 clips, loaded by `scripts/cine/CineRetarget.gd`).

- **Bake, do not sample live.** `AnimLibrary` (new, `scripts/anim/AnimLibrary.gd`): once per body skeleton, retarget a
  chosen list of library clips with `CineRetarget` and add them to the body's `AnimationPlayer` as ordinary clips.
  Gameplay then plays them through `CharacterBuilder.PACK_CLIP` and `CombatData.play_clip` with no per-frame retarget
  cost. The baked library is cached at `user://cache/anim_lib_v1.res` (headless runs use a temp path). Budget: under
  1.5 s at the first boot, under 0.1 s from the cache. If a clip is missing or the bake fails, the body keeps today's
  clip: never a crash, never a T-pose.
- **Batch 1, guns:** an aim stance blended by pitch on the upper body (`Pistol_Aim_Up`, `Pistol_Aim_Neutral`,
  `Pistol_Aim_Down`), `Pistol_Shoot` per shot, `Pistol_Reload` fitted to the 1.6 s and 2.4 s reload times,
  `Pistol_Idle_Loop`. The overlay order stays: `CombatPose` and `GunPose` run after the `RigAnimator`.
- **Batch 2, melee:** `Punch_Jab`, `Punch_Cross`, `Melee_Hook` for the three lights (today: left punch, right punch and
  a sword slash standing in for an elbow); `Hit_Head` and `Hit_Chest` for light reactions, `Hit_Knockback` for heavy;
  `LayToIdle` for getting up (today: the death clip played backwards). Enemies get the same reactions.
- **Batch 3, blades (Wave 10 stream fight2):** `Sword_Regular_A`, `_B`, `_C`, `Sword_Regular_Combo`, `Sword_Block` for
  the staff and the katana.
- **Batch 4, movement (Wave 11 stream move):** `ClimbUp_1m_RM`, `Slide_Start`, `Slide_Loop`, `Slide_Exit`.
- The hit times stay in `CombatData`; each clip's impact frame is fitted to them (as `play_clip` already does), so no
  balance number moves. Check the clip names with `CineRetarget.clips("ual")` before use, and check the women's bodies
  (they stretch every clip).
- Tests: `tests/test_anim_library.gd` (new): the bake produces every listed clip on a man's and a woman's body, the
  cache round trip, the fallback when one clip name is wrong, the time budget; `tests/test_melee_feel.gd`,
  `tests/test_gun_feel.gd` and `tests/test_locomotion_anim.gd` still pass. Shots: the three-hit combo, a headshot, a
  reload, an enemy's light and heavy reaction, on a man and on a woman.

### 16.6 Reach, getting up, a second block key (Wave 8 stream fight)

- **Dash-in.** The first hit on a locked target that is out of reach (a gap over 0.9 m) slides toward it at 12 m/s for
  up to 0.2 s and delays the hit frame by the dash time; 4 m in total at most; never at an enemy whose red flash is on.
- **Tech roll.** [Space] after 0.5 s on the floor stands the hero up with a roll, instead of the fixed 2.4 s. A fall
  from height keeps the full time.
- **A block key off the movement hand:** the fourth mouse button, and [F] while a fight runs ([F] is refused in fights
  anyway).
- Tuning: `tests/sim_story_brawls.gd` and `tests/sim_side_vovinam.gd`, both difficulties, against the Wave 7 baseline
  table. Thường stays inside 1 to 3; if it drops, raise enemy pressure (attack rate, attackers at once), never undo the
  input help.

### 16.7 Melee variety with marked environmental finishers (Wave 10 stream fight2)

The fifth fight asks for the same three clicks as the first.

- **Flow counter.** Unbroken hits across targets show as "x12" (reset on taking a hit or after 2.5 s idle). At x8 the
  next [E] is an instant takedown on any enemy that is not a boss. The best flow is an optional line on the rank card.
- **Ground finisher.** [E] within 2.2 m of a knocked-down enemy: a 0.8 s elbow drop; a knockout under 40 % health,
  otherwise 30 damage. The last enemy no longer makes the player wait.
- **Environmental finishers.** When an enemy is dazed or grabbed within 1.5 m of a marked object, [E] plays a
  one-second canned finisher for that object. One colour marks them, the same in every scene: the gold `Readability`
  pickup rim, lit only while an enemy is dazed. Comic outcomes, no gore.

| Object | Finisher | Where it stands |
|---|---|---|
| green wheelie bin | dunked in, the lid closes, the legs kick | streets, BE6, the Day 1 arena, side fights |
| bánh mì cart | face into the flour bin; he comes up white | street fights |
| stack of plastic stools | sat down hard; the stack collapses | canteen, streets |
| parked motorbike | head on the horn; it blares for 2 s | the west gate, the bridge bank, streets |
| drinks fridge | slammed into the door; cans roll out | campus, Cóc Mart 24h |
| canteen tray rack | the trays come down on him | the Day 4 canteen |
| a wall within 1.5 m | a wall slam (the slam groups of `Impact` exist) | anywhere |
| from behind | a sleeper hold | anywhere |

  `scripts/story/missions/ArenaDressing.gd` places the objects in the story arenas; `StreetLayer` props carry the
  group in free roam.
- **Three archetypes**, as data in `CombatData.ARCHETYPES` plus small branches in `MeleeEnemy`:
  - *armed* (holds a chair or a helmet): 1.9 m reach, every swing is red (unblockable), he drops the prop when dazed or
    thrown and the player can take it;
  - *brute*: light hits do not stagger him; the kick or a throw into something does; his grab holds the player (mash
    the left button) while the others punch;
  - *thrower*: keeps 6 m away and lobs slippers on a 0.6 s arc; block, roll, or kick one back.
  Where: the side fights first; in the story only the Day 4 brawl gains one thrower and one armed with a tray (a food
  fight suits both). The Day 1 brawl stays the teaching fight.
- Tuning: each archetype gets a sim pass on both difficulties before it enters a story fight.

### 16.8 On foot and on the bike, later slices (Wave 11 stream move)

- **Mantle:** jump pressed while moving into an obstacle whose top is 0.5 to 2.0 m above the feet with 0.6 m of free
  floor: a 0.45 s climb onto it. Free roam only at first, so no stealth yard is broken.
- **Slide:** [Ctrl] while sprinting: 0.7 s, speed held, passes under 1.1 m, knocks pedestrians over.
- **Sprint:** 6 s becomes 10 s and the restart threshold 25 % becomes 15 % in free roam; missions that want the
  pressure set their own.
- **Bail:** in free roam only, above 70 km/h, on a head-on hit: the rider flies in an arc with a flip and lands in the
  harmless splat, the bike slides on its side; [F] or 2 s puts the rider back. Never in timed missions, never damage.
- **Wheelie:** [Space] with no steering above 5 m/s: the front wheel up, steering at 40 %, +10 nitro charge a second;
  a crash during it is always a bail.

### 16.9 Build notes for feel

| | |
|---|---|
| Sims | every change here is re-run on the sloppy bot on Thường and Dễ and reported against the Wave 7 baseline table (`docs/superpowers/plans/2026-11-17-w7-input.md`) |
| Screenshots | speed lines at top speed, the near-miss popup, the look-behind view, the crosshair bloom, each environmental finisher |
| Risks | animation swaps that shift a hit frame (hit times stay in `CombatData`); a bike that feels different in side races (pars re-checked); headshots that shorten gunfights (the shooter count is the first lever) |

## 17. Story pacing

### 17.1 Checkpoints at the four costly restarts (Wave 8: streams fight and ride)

| Restart today | Checkpoint | Files |
|---|---|---|
| `d5_hack`: any fail restarts the typing with a full timer and no breach done (up to 200 s a try) | a checkpoint each time a breach is cleared: the timer, the fire stage and the typing progress are kept. A retry returns to "[E] quay lại máy" with at least 30 s on the clock | `scripts/story/missions/MissionHack.gd` |
| `d1_chase`: losing Mũ Đỏ anywhere restarts the whole 55 to 110 s run | one checkpoint where the route leaves the courtyard; obstacles before it stay toppled; the leash is reset | `MissionChase.gd` |
| Bosses restart from full health: both forklifts, the two katana duels, the rooftop duel, the blackout | a retry starts the boss at the last phase mark he reached, 66 % or 33 % of his health (the blackout: after the first breaker). The fail still counts for the rank | `MissionForklift.gd`, `MissionTowerForklift.gd`, `scripts/combat/guns/ForkliftBoss.gd`, `MissionDuel.gd`, `MissionTowerKatana.gd`, `MissionBossSaber.gd`, `scripts/combat/swords/SwordDuel.gd`, `KatanaBoss.gd`, `MissionBossDark.gd` |
| `d0_race`: the first thing the player ever plays is one 300 s clock with a full restart | three legs with a restart per leg, and the story version cannot hard-fail (8.1) | `RoadEvents.gd`, `RoadManager.gd`, `HUDManager.gd` |

- Radio lines on a retry: only lines that carry an instruction replay. Rows of `StoryRadio.SCRIPTS` gain an optional
  fifth field `true` for "keep on retry"; `StoryMission.retry` skips the others.
- Tuning: checkpoints make Thường easier. Re-run `tests/sim_day5.gd`, `tests/sim_day7.gd`, `tests/sim_day3.gd` and
  `tests/test_sloppy_early.gd`. If a mission drops under 1 fail mean, raise pressure in this order: the hack's gas 10 %
  faster; the chase's leash from 25 m to 22 m; a boss's last third +10 % attack rate.

### 17.2 Safe tutorials for new mechanics (Wave 9 stream dojo, on `Drill` of 8.4)

Three warm-ups of 30 to 45 s. One prompt at a time; the next appears when the move lands. Each plays once per save
(flags `tut_melee`, `tut_gun`, `tut_forklift`), is skipped with a held [Tab], and is skipped by itself when the skill
was already learned (Vovinam level 1 for the first).

| Warm-up | When | Prompts |
|---|---|---|
| Vovinam with Chú Bảy | at the main gate, after the Day 1 intro cinematic and before the stake-out starts. Chú Bảy: "Ra đòn thử chú coi." A guard trainee is the padded partner | "Đấm ba đòn: chuột trái x3", "Đá tạt phá thủ: chuột phải", "Đỡ rồi phản: [Q] khi viền vàng sáng", "Đòn đỏ không đỡ được: [Space] lăn né", "Hạ gục: [E]" |
| "Bắn thử ba cái kính" | Day 3, after the mannequin scuffle and before the first guard walks in (`MissionYardGunfight`) | "Ngắm: giữ chuột phải", "Bắn: chuột trái" at three glass crates, "Nạp đạn: [R]", "Núp: [Ctrl]", "Lăn né khi cầm súng: [Space]" |
| The forklift | Day 3, before Alexander charges (`MissionForklift`) | "Nâng thùng", "Ném vào chồng thùng" once. The same two lines return as a 2 s control card on the Day 7 warehouse floor |

Also in this slice:
- Anh Duy's radio: when a "Dịch:" line carries a key, the Dịch line shows at once, highlighted, while the jargon
  types (`StoryRadio.type_text`). Today an instruction such as "Giữ [X] đứng im" appears about 3 s late.
- Day 7: a 2 s control card at the start of each floor whose control scheme differs from the last, in the style of
  the villain card overlay (`StoryVillainCard`).

### 17.3 A cold open (Wave 9 stream hearing)

Today the story's subject arrives around minute 13. New first beat `d0_cold` (kind `cine`, slot `cold_open`), played
right after the character creator:

- 18 to 22 s on the rooftop in the rain, cut from the staging of `seg_d7_finisher`: the hero (the creator's
  protagonist) and a man in a white suit seen from behind, sabers crossing, the wind-up of "Đòn chân số 21", a
  freeze-frame; then the card "7 NGÀY TRƯỚC" for 2.5 s; then the alarm clock of `cine_d0_wake`.
- No face of the boss, no name: it promises the ending without spending it.
- Skippable like every cinematic. With "Giảm hù dọa" on, the lightning flashes are off.
- Music: slot `cold_open`, falling back to the finisher segment's slot through `MusicDirector.SLOT_FALLBACK`; silent
  when neither exists.
- `StoryMissions.FIRST` becomes `"d0_cold"`; `StoryChapters.INSERTED` and `GALLERY` gain the entry (5.5).
- The main-menu tagline, which tells the twist in one long sentence, shortens to "Cốt truyện TOOL ĐEN: 7 ngày minh oan."

### 17.4 "Why this ending", and locked endings that say what they need (Wave 9 stream hearing)

`StoryEndings.why(x, state) -> String` (new), one line on the end summary under the ending's title:

| Ending | The line |
|---|---|
| A | "Vì bạn có đủ 7 bằng chứng, bao che cho Phúc, từ chối Za Mẫn và từ chối vali." Then the block "HỌC BỔNG: còn thiếu 0,3 điểm GPA (3 buổi, cần 4)" from `StoryDirector.f_rule_text()` |
| B | "Vì bạn đã báo Phúc cho Mr.T ở Ngày 1." |
| C | "Vì bạn nhận lời Za Mẫn ở Ngày 5." |
| D, bribe taken | "Vì đã nhận vali của Thị Lọ, sổ cái bị loại khỏi hồ sơ." |
| D, evidence short | "Vì chỉ có N/7 bằng chứng. Còn thiếu: <tên từng món>." |
| E | "Vì chỉ có N/7 bằng chứng, chưa đủ 4 món để phản bác." |
| F | "Vì minh oan trọn vẹn và GPA tuần đạt 3,2: học bổng." |

After the first finished story, each locked ending in the KẾT THÚC tab (`ChapterSelect._show_endings`) shows a hint
instead of "???" and a button "TUA TỚI ĐÓ" that rewinds to the deciding beat (the existing rewind with its backup):

| Ending | Hint | Rewinds to |
|---|---|---|
| A | Kết A: đủ 7 bằng chứng, bao che cho Phúc, từ chối cả hai lời mời | `d1_choice` |
| B | Kết B: thử lựa chọn khác ở Ngày 1 | `d1_choice` |
| C | Kết C: thử nhận lời ở Ngày 5 | `d5_choice` |
| D | Kết D: thiếu vài bằng chứng, hoặc nhận vali ở Ngày 6 | `d6_choice` |
| E | Kết E: tới Ngày 7 với dưới 4 bằng chứng | - |
| F | Kết F: như Kết A, và đi học đủ 4 buổi trong tuần với GPA từ 3,2 | `d1_free` |

The evaluation order does not change (report Phúc gives B before the bribe is looked at). The line makes it explicit.

### 17.5 The hearing is played: "Phiên kỷ luật" (Wave 9 stream hearing)

Evidence is collected for seven days and then shown by a cinematic. New: a short interactive scene in front of the
ending cinematics, which stay untouched.

- `StoryHearing` (new, `scripts/story/StoryHearing.gd`), an overlay built like `StoryChoice`.
  `StoryEndingRunner.start()` runs it before the first slot when the ending beat is `"auto"` (not for ending C, which
  ends on Day 5).
- The other side's lawyer, a new minor character in a grey suit, "Luật sư Lươn Văn Lẹo", makes seven claims, one at a
  time. The player presents the piece that breaks each one: [1] to [7] or a click on the evidence card.

| # | The claim | Broken by |
|---|---|---|
| 1 | "Chính sinh viên này mang kính gian lận vào phòng thi." | E1: the photo of the glowing earbud ("Chính em ấy báo vụ tai nghe sáng hôm đó.") |
| 2 | "Trong trường không hề có ai giao tool." | E2: the courier list |
| 3 | "Bầy Sói chỉ là hội chạy xe đêm." | E3: the ledger page from under the bridge |
| 4 | "Hàng ở bến chỉ là kính cận." | E4: the manifest ("Nơi nhận là... phòng thi.") |
| 5 | "Không có đường dây thi hộ nào cả." | E5: Dolly's roster |
| 6 | "Lọ Thần 9.0 là phần mềm ôn thi hợp pháp." | E6: the transaction log |
| 7 | "Tiền của Trà Sữa Lọ sạch một trăm phần trăm." | E7: the ledger |

- Right piece: a "TOANG!" stamp on the claim and "BÁC BỎ!". Wrong piece: Mr.T, "Cái đó... không liên quan em ơi.",
  and one more try. A piece the player never found: "Không có gì để phản bác", the claim stands ("LẬP LUẬN ĐỨNG VỮNG"),
  which is exactly why the result is D or E.
- The bribe: if the suitcase was taken, claim 7 opens with Thị Lọ's photo of the wet suitcase and E7 is struck out on
  screen: "Bằng chứng số 7 bị loại: người nộp đã nhận tiền của bị đơn."
- A 10 s timeout per claim: Anh Duy presents for the player ("Để anh. (Dịch: Anh đưa giùm.)") if the piece exists. So
  `StoryDirector.evaluate_ending` is not changed by this scene: the hearing shows the result, it does not decide it.
- It ends on "ĐÃ BÁC BỎ 5/7", then the ending's cinematics play as today. Held [Esc] skips to that line.
- Headers: "PHIÊN KỶ LUẬT · LẬP LUẬN 3/7"; the prompt "Chọn bằng chứng để phản bác".

### 17.6 Choices the world remembers (Wave 9 stream hearing): `StoryVariants` (new, `scripts/story/StoryVariants.gd`)

Text first: variant lines live in texts, radio and toasts, never inside a fixed-length cinematic.
`StoryVariants.text(beat_id, sender, text, choices) -> String` is called from `StoryDirector.add_text` (one line).

| Choice | What changes |
|---|---|
| Reported Phúc (Day 1) | Mr.T hands over E2 at once ("Phúc khai tên cả đám shipper rồi."). Phúc's later texts turn curt ("Ừ.", "Biết rồi."). Linh takes his Day 6 phone lines (`StoryRadio` speaker swap). The tea shop's "Như cũ!" customer comes without his hint (`MissionShop`). Phúc cannot be texted (6.1). Easier evidence, a lonelier and slightly harder week: ending B, felt in play |
| Took the bribe (Day 6) | the suitcase carries a tracker: the Day 7 parking deck starts alerted with one extra rider (`MissionTowerParking`); the hearing strikes out E7 on screen |
| A second playthrough | the 3 a.m. caller opens with "Lại là mày à?" when `story_unlocks.cfg` already holds an ending (`StoryCall`) |

### 17.7 Lift rides on Day 7 (Wave 11 stream story2)

Between the floors of the tower, a 10 to 15 s playable lift ride: the hero can move, emote and regain health while Anh
Duy and Lọ bicker over the intercom and the floor number ticks up. The 08:00 clock does not tick in the lift. An
optional owner music slot `d7_lift` (silence and a "ding" without the file). The Day 7 control card of 17.2 shows here.
Skippable with a key.

### 17.8 The phone comes alive, and the writing punch-ups (Wave 11 stream story2)

- Ride-time calls: after 8 s of riding toward the marker, a short typed call through the toast typer: Phúc gossiping,
  Mẹ asking "ăn cơm chưa con", a shipper with the wrong number. Never over a mission HUD.
- A fifth thread, "Nhóm lớp (99+)": three to five lines a day that react to the story and to the choices (rumours about
  "đứa bị đình chỉ", someone selling a "tool" that is a calculator).
- Punch-ups from `missions.md` section 4: the morning line wears down over the week ("Hôm nay chắc yên bình..." to a
  sigh on Day 6 to nothing on Day 7); the 3 a.m. call escalates (a butt-dial, a wrong number asking for trà sữa, the
  hero answering first: "Còn 2 ngày, biết rồi, ngủ đi"); "Còn cái nịt" keeps its Day 6 punchline and ending E's last
  line only; one joke per bedtime text; choice prompts shortened to the dilemma; two or three rotating lines per fail
  kind; the Day 7 typing taunt becomes a recording ("Đây là tin nhắn thu sẵn. Nếu em nghe được thì thầy đang nằm
  sàn."); action radio lines capped at 60 characters.

### 17.9 Mission feats and a replay that needs no rewind (Wave 11 stream story2)

Three named feats per ranked mission, from flags the missions already report (`seen`, `shortcut`, `spotted`, `all`,
`wrong`, `domino`, `crane`, `qte_clean`, `staggers`, `breach_clean`): for example "Paparazzi: 3 ảnh rõ, không ảnh mờ"
(stake-out), "Domino: xô đổ cả dãy tủ rack" (Day 5 gunfight), "Sạch bong: không trúng đòn nào" (any boss). "2/3" shows
on the CHỌN CẢNH row; each feat pays 30 CV once. After a mission played from a rewind the card offers "CHƠI LẠI" and
"QUAY VỀ TIẾN ĐỘ". The stream writes the 93 feats as a table in its plan, each with its flag and a test.

### 17.10 Build notes for story pacing

| | |
|---|---|
| Headless tests | `tests/test_checkpoints.gd` (new): each of the four restarts resumes from its checkpoint with the stated state; the radio keep rule; `tests/test_tutorials.gd` (new): each warm-up is step-gated, skippable, once per save, and skipped after Vovinam level 1; `tests/test_story_hearing.gd` (new): every evidence set from 0 to 7 with and without the bribe gives the matching count and never changes `evaluate_ending`; the timeout; `tests/test_story_endings.gd`: every `why` line, every hint; `tests/test_story_cines.gd`: the cold open passes the framing check and is skippable |
| Screenshots | the checkpoint retry card of the hack; one prompt of each warm-up; the cold open's last frame and the card; the hearing mid-way; the end summary with its "Vì sao" line; the KẾT THÚC tab with hints |
| Risks | checkpoints lower difficulty (pressure levers given); the hearing sits in front of twice-reviewed cinematics and must not alter them; variant lines must not overlap the objective toast |

## 18. Parody brand names (Wave 8, step 0, agent brands)

### 18.1 The rule

Real brands in text, in drawn signs, in texture file names and in tests become funny fictional names. Real place names
stay: FPT, FPTU, HUTECH, Vinhomes, The Beverly, Masteri, the street names, the bus stops named after towers and parks.
Internal ids that the player never sees (for example the inventory key `"monster"`) may stay to keep the diff small.

### 18.2 What changes

| Real | Becomes | Where (bc5c8d8) |
|---|---|---|
| 7-Eleven | **Cóc Mart 24h** | `Stage5_Canteen.gd` (text, and the stage title in `StageManager.stage_info`), `Stage2_Parking.gd:598,1187`, `Stage3_ClassroomFAP.gd:301,373,712`, the campus sign at `FPTUCampusBuilder.gd:1320-1330`, the texture `seven_eleven_sign.png` (redrawn as `coc_mart_sign.png` in pink and teal with a toad face; no green, orange and red stripes), `generate_textures.py:216-231`, the pipeline's "7-Elevenn" |
| VinBus | **VèoBus** ("chậm mà chắc") | the texture `prop_bus_side_vinbus.png` (redrawn as `prop_bus_side_veobus.png`), `PropBuilder.gd:10,405`, `PlayerBike.gd:98,1238`, `RoadManager.gd:1034,1088`, `TrafficSpawner.gd`, the text in `scenes/HUD.tscn:137`, the map area "Trạm xe bus điện VinBus" (display "Trạm VèoBus") |
| Monster Energy | **Quái Thú** | `Stage2_Parking.gd` (the item and the machine), `Stage5_Canteen.gd`, `tests/test_stage5_canteen.gd` |
| Sting dâu | **Chích Dâu** | `Stage5_Canteen.gd:55,62`, the test |
| Indomie | **Mì trộn Inđômì** | `Stage5_Canteen.gd:58`, the text in `scenes/Stage5_Canteen.tscn:194`, the test |
| Viettel | **Việt Tèo** | `Stage3_ClassroomFAP.gd:295,482`, the text in `scenes/Stage3_ClassroomFAP.tscn:206` |
| Apple Watch | **đồng hồ Táo Cắn Dở** | `StageExtra_EOSExam.gd:5,44` |
| Passio | **Phê Xỉu Coffee** | `FPTUCampusBuilder.gd:1332,1339,1442`, `StageManager.gd:626` |
| WinMart+, GS25 | **ThuaMart+**, **GS52** | map POI 48's display, `generate_textures.py:309` |
| Bách Hóa Xanh | **Bách Hoá XANH LÈ** (the display exists) | the texture `shop_bachhoaxanh.png` and `generate_textures.py:148-161` |
| Vincom | **VinMall** (the HUD already says so) | the displays of the mall building and of POIs 66 and 75 ("TTTM VinMall"), `RoadManager.gd:1088` |
| Highlands, Gong Cha, Long Châu, Pharmacity, Decathlon, Napoli, Viettel Post | Lowlands Coffee, Gong Trà, Long Chầu, Pharmacitea, Decathlón, Napoly, Việt Tèo Post | already in `tools/osm_to_mapdata.py` `DISPLAY_NAME`: keep, and fix `tests/test_vice_hud.gd:19` if it names the real one |
| Co.op Food, BreadTalk, King Food Mart, Mixui, Thegioinem.com, Hicar, Jabil | Cô Óp Food, BreadTám, Vua Food Mart, Mì Xui, Thế Giới Nằm, Tiệm Sửa Xe Tư Lốp, "Khu công nghệ cao (cổng B)" | map POI displays |
| every other shop name taken from OpenStreetMap (about 30 small real businesses: restaurants, hairdressers, a pharmacy, a bookshop, a bank and so on) | an invented name from 18.3 by kind | map POI displays |
| Honda | check `PlayerBike.gd:281`: remove if it is a visible string | - |

How to change the map: add the names to `DISPLAY_NAME` in `tools/osm_to_mapdata.py`; if the OpenStreetMap extract is
not at hand to regenerate, patch the `display` fields of `assets/data/mapdata.json` with a one-off script and keep the
two in sync. `.tscn` edits are text values only (never a uid, an id or the format line). The unused textures
`vinhomes_facade.png` and `shop_bachhoaxanh.png` are regenerated with parody names rather than deleted.

### 18.3 The invented names (one source: `scripts/roam/StreetNames.gd`, new)

Every sign, shop and stall in sections 12, 13 and 14 takes its name from this list and from nowhere else.

| Kind | Names |
|---|---|
| Food | Phở Tái Lăn Tăn · Bún Bò Bà Tám Lắm Lời · Cơm Tấm Sườn Khổng Lồ · Hủ Tiếu Gõ Không Gõ · Lẩu Dê Ông Nội · Bánh Mì Ổ Bự · Cá Viên Chiên Cổng Trường · Ốc Đêm Không Ngủ · Chè Bà Ba Mươi · Bánh Tráng Trộn Cô Hai Lúa |
| Drinks | Trà Đá Cô Sáu Hóng · Trà Sữa Đường Đời · Cà Phê Thức Tới Sáng · Nước Mía Chắc Sạch · Sinh Tố Bơ Phờ · Cà Phê Võng Ngủ Quên · Phê Xỉu Coffee |
| Services | Tiệm Sửa Xe Tư Lốp · Cắt Tóc Chú Ba Kéo · Photocopy Kịp Deadline · Net Cỏ 5K · Giặt Ủi Thơm Ba Ngày · Rửa Xe Bọt Tuyết Mùa Hè · Nhà Thuốc Uống Là Khỏi · Sửa Khóa Ông Sáu Lấy Liền · Ngân Hàng Cóc Vàng |
| Shops | Tạp Hóa Cô Ba (không bán chịu) · Shop Đồ Si Tuyển · Sạp Đồ Chơi Ba Trợn · Nội Thất Ế Ẩm · Nhà Sách Còn Nguyên Seal · Điện Nước Rò Rỉ · Gạo Ngon Hết Sẩy · Cóc Mart 24h · ThuaMart+ · Thế Giới Nằm |
| Transport | VèoBus |
| The story's own (unchanged) | Trà Sữa Lọ · Lọ Academy |

### 18.4 The guard

`tests/test_no_real_brands.gd` (new): a forbidden list (the left column of 18.2 plus the usual chains) checked against
every string literal in `scripts/`, the text values of `scenes/*.tscn`, the `display` fields of the map data and the
file names under `assets/textures/`. `tests/test_owner_bike.gd:22` already keeps such a list for bike makers; reuse its
shape. The existing emoji check of the story cards is extended to the stage scenes in the same pass.

## 19. Schedule: what ships in which wave

Order: Wave 8 step 0, then Wave 8, then Wave 9, then Wave 10, then Wave 11. Within a wave the streams are parallel and
own disjoint files. Effort is xhigh only for combat systems, crowds, traffic and the hardest structural work.

| Wave | Stream | Effort | Sections |
|---|---|---|---|
| 8, step 0 | base | high | 2 (Progress, Perks, PhonePages, RoamExtras, Interact, BE6Site) |
| 8, step 0 | brands | high | 18 |
| 8 | city | high | 14.2 to 14.5 |
| 8 | sound | high | 15.1 to 15.4, 15.8 (core) |
| 8 | ride | high | 16.1 to 16.3, 8.1, the race row of 17.1 |
| 8 | fight | xhigh | 16.4 to 16.6, 17.1 |
| 8 | mischief | high | 9.1 to 9.5 (the frame, the BE6 page, the prank wheel with two tools, six emotes) |
| 8 | world | high | 2.3 (phone everywhere), 3 (payouts), 4, 10.1, 11.1, 11.3 |
| 9 | week | xhigh | 5, 7.1, 7.5 |
| 9 | allies | high | 6, 7.2 to 7.4 |
| 9 | shops | high | 12.0 to 12.3 |
| 9 | dojo | xhigh | 8.4, 8.2, 17.2 |
| 9 | class | high | 8.0, 8.3, the interim levels of 8.5 to 8.7 |
| 9 | hearing | high | 17.3 to 17.6 |
| 10 | street | xhigh | 14.6, 14.7 |
| 10 | home | high | 13.1, 13.2 |
| 10 | sound2 | high | 15.5 to 15.7 |
| 10 | fight2 | xhigh | 16.7, batch 3 of 16.5 |
| 10 | mischief2 | high | the street and campus pages of 9.3, 11.5 |
| 10 | world2 | xhigh | 10.2, 10.3, the five starts of 11.1, 11.4 |
| 11 | look3 | high | 14.8 to 14.11 |
| 11 | shops2 | high | 12.4, 12.5, 13.3 |
| 11 | stages2 | high | the full passes of 8.5 and 8.6 |
| 11 | stages3 | high | the full pass of 8.7 |
| 11 | move | high | 16.8, batch 4 of 16.5, 11.2, 11.6 |
| 11 | story2 | high | 17.7 to 17.9 |
| 11 | sound3 | high | the rest of 15.8, 15.9 |

Why this split differs from "all the look, audio and feel in Wave 8, all the structure in Wave 9":

1. **A step 0 in front of Wave 8.** Six parallel streams all need to record a tick, pay Cóc Vàng, add a phone page,
   hang a node on free roam and register an [E] prompt. Without one small shared layer each would invent its own and
   edit `FreeRoam.gd` and `StoryPhone.gd` at the same time. The brand renames touch about twenty files by a few lines
   each, which is exactly the kind of change that should land before the fork. Two agents, disjoint files.
2. **The ledger and the payouts are in Wave 8, the sinks in Wave 9.** Pranks, cards and side activities are open-world
   work with no story dependency, but they must pay and be counted from the day they exist. The spending side depends
   on shops, perks and the week, so it stays structural.
3. **The street layer and the crowd wait for Wave 10.** They are the largest look items and are crowd work (xhigh).
   Wave 8 takes the look items that come first in any case: the facades and the apron make the room the street layer
   then fills, and the sign-emission rule is what its sign boxes use.
4. **BE6's tower is built with its room in Wave 10**, not as a look item in Wave 8: it must re-bake the BE6 cinematic
   stages, and the room, the lift entry and the lobby are one piece of geometry. `BE6Site` (step 0) fixes the site plan
   first, so the Wave 8 pranks and the Wave 9 stalls stand where the tower build expects them.
5. **The warm-up tutorials move to Wave 9** because they are three more uses of the dojo's `Drill`; the cold open and
   the "why this ending" line move to Wave 9 because they share files with the hearing.
6. **Waves 10 and 11 are the later slices.** Each package ships something complete in Wave 8 or 9; nothing in the
   later slices blocks an earlier one. Their briefs are cut from this table and the sections it points to when Wave 9
   lands; no new design is needed.

## 20. Risks

| Risk | Where | Guard |
|---|---|---|
| Old saves break | 5.4, 5.5 | version 1 saves are extended, never remapped; `migrate_dict` chain; tests migrate a save at every kind of step; the rewind backup of Wave 7 |
| Perks and buffs make Thường easy | 2.2, 6, 7, 12 | the 15 % cap; sims run with `Perks.enabled = false` as the baseline and once with everything on (at least 0.7 fails mean) |
| Checkpoints and input help make Thường easy | 16, 17.1 | the sloppy bot after every change; pressure levers named per mission; never undo the help |
| The 3 ms physics gate | every RoamExtras node | 4 Hz or signals, no per-frame lookups; the perf gates with extras on, alone, on AC power |
| Cinematic stage bakes | 13, 14.6, 9, 11 | the keep-clear rule; the home stream re-bakes first |
| Two streams edit one file | every wave | the ownership tables of the briefs; step 0's registries; named lines for the few shared edits |
| Scope creep in content | 9, 11 | fixed counts: 24 pranks, 30 cards, 8 substories, 12 gags, 10 photo spots |
| Looks nobody can judge | 14 | the look switch, three sets, screenshots with mean brightness; the owner picks |
| Sounds nobody can hear | 15 | conservative ranges; each layer has a level in one table; a listening list for the owner after each task |
| The slot dulls the story's urgency | 5.7 | the day chip, Mr.T's framing, night on demand, no slot on Day 7 |
| A real name slips in | 18 | `tests/test_no_real_brands.gd`; one source for invented names |

## Appendix A. CC0 packs that would do better (ask the owner later; no task depends on them)

Names and contents are from the reviewers' memory; check the file list and the licence text on the pack's page at
download.

| Pack | Source | Licence | Would replace |
|---|---|---|---|
| Quaternius "Ultimate Modular Men" and "Ultimate Modular Women" | quaternius.com | CC0 1.0 | more body shapes for the crowd (14.7): the repo holds seven bodies of these packs |
| Kenney "Car Kit" | kenney.nl/assets/car-kit | CC0 1.0 | the code-built taxi, van and three-wheeler (14.8) |
| Kenney "Impact Sounds" | kenney.nl/assets/impact-sounds | CC0 1.0 | synthesized footsteps (15.3), punch and metal layers (15.1) |
| Kenney "Interface Sounds", "UI Audio" | kenney.nl/assets | CC0 1.0 | the sine-tone UI cues (15.9) |
| Street ambience and crowd walla recordings | freesound.org with the "Creative Commons 0" filter | CC0 per file | the two ambience layers left silent (15.5): `user://sfx/amb_city_day`, `user://sfx/amb_walla` |
| Sonniss "GDC Game Audio Bundle" | sonniss.com/gameaudiogdc | royalty-free, not CC0 | the same two layers, if the owner prefers |
| A title font: "Pacifico", "Lobster", "Bungee" or "Anton" | fonts.google.com | SIL Open Font License 1.1, not CC0 | the menu title only |

Owner-supplied optional files that the game already knows how to use (silent or skipped without them):
`user://music/roam_wanted`, `user://music/cold_open`, `user://music/d7_lift`, `user://music/radio/<station>/`,
`user://sfx/neighbor_radio`, `user://sfx/amb_city_day`, `user://sfx/amb_walla`.

A default music set for a shared build (audio finding 10) is not in these waves: it needs downloads and the owner's
choice to share the game.

## Appendix B. Decisions made where the reviewers disagreed, and what still needs the owner

**Decided here**

| # | Disagreement | Decision and reason |
|---|---|---|
| 1 | The economy: the open-world review ranks it first, the missions review calls shops too large for a two-hour story | The owner chose the full economy. The story stays free of money: nothing needed to finish costs Cóc Vàng, missions swap in their own bike, perks are capped at 15 % |
| 2 | The daytime slot: a morning with three markers (missions), a noon slot with one class a day (open world), five-level classes with two at home (stages), evening slots (references) | One slot a day on Days 1 to 6, three ways to spend it, five classes of five levels, one desk class at home, night on demand. One slot keeps the week short; night on demand keeps the urgency |
| 3 | Ending F: best rank S in three old stages (today), or level 3 in every class (stages) | The week's GPA of 3.2 over the best four classes of the run. Level 3 in five classes needs fifteen sessions and the week has six slots. The old rule still counts for migrated saves |
| 4 | "Uy tín": a real number on the day card (missions), drop the word (interface), a reputation level (references) | It becomes the title of the completion page. One more currency was not worth it |
| 5 | Ally ranks per run or global | Global, like every unlock, so nothing is lost; who can be texted follows the story (introduction day, choice 1) |
| 6 | Prank items in the weapon wheel (open world) | A separate prank wheel on [G]. The eight weapons and their code stay untouched, and nothing the owner enjoys is locked |
| 7 | The wanted ladder: five or six tiers (references), three stars in code | Three stars stay; a harmless "nhắc nhở" level is added below, and each star adds a kind of pursuer and has its ways out |
| 8 | Ambience: a living street (open world), synthesized beds sound like static (audio) | Build only what synthesis does well (insects, animals, water, traffic, horns); the city wash and the crowd are optional owner files |
| 9 | Stunt jumps (references) against a bike snapped to the floor (open world, feel) | Not built. The wheelie, the bail and the near-miss chain are the bike's toys |
| 10 | Outfits as abilities (references) or as looks (open world) | Looks, with three small abilities so the wardrobe is not a second skill tree |
| 11 | "Ăn vạ" as a ragdoll activity (references, "if the owner likes the joke") | Only the harmless emote and one prank line |
| 12 | Ending B and the bribe; who "Số lạ" is | Left as they are; the "Vì sao" line now says why B was reached |
| 13 | The fog retune | Withdrawn by the visual addendum; not planned. The skyline ring stays as a late item |
| 14 | The wave split | Section 19: a step 0, payouts before sinks, BE6's tower with its room, tutorials with the dojo |

**Still for the owner (none of these blocks a build)**

1. Press [F10] in KHÁM PHÁ CAMPUS after Wave 8 and keep the night-glow and ground sets that look best (later: street
   density, sky). The middle set is the default until then.
2. After Wave 10: should free roam on foot keep its song now that there is ambience and a bike radio? The default
   keeps it.
3. The packs of Appendix A, whenever convenient.
4. A glance at the invented names of 18.3, in case one matches a real shop the owner knows.
