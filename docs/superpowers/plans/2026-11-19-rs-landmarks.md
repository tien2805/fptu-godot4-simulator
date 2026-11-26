# Wave "phố thật", stream landmarks: the places a resident points at

Brief: `docs/superpowers/plans/2026-11-19-real-streets-brief.md`, "Stream landmarks" (items 1 to 8), plus ownership,
Views, Perf limits, Defaults and Process. Step 0: `docs/superpowers/plans/2026-11-19-rs-data.md` (the landmark keys
read through `MapData.landmark()`, `CityProps`, the "Route needs" list for landmarks). Research (main checkout,
git-ignored): `.claude/research/street-view-notes-2026-11-19.md` (SV3-SV5, SV7.3, SV13) and
`real-streets-2026-11-19.md` (R5.4, R5.9, R5.13-R5.15).

Worktree `.claude/worktrees/rs-landmarks`, branch `rs-landmarks`, from 2a069af (Wave 8 integration + rs-data).

## Files this stream owns

New `scripts/city/Landmarks.gd` (attached through `RoamExtras`; step 0 added its path), new
`generate_landmark_textures.py` (repo root, the project convention) and its `assets/textures/landmark_*` (with `.png.import` stubs `importer="keep"`), new
`tests/test_landmarks.gd`. Nothing else is edited (no `FreeRoam.gd`, no `RoadManager.gd`, no shot rows: the step 0 rows
are reused; local close-up rows used only for looking are not committed).

## How to resume

- `git log --oneline 2a069af..rs-landmarks` lists the tasks done (task id in the subject).
- `python generate_landmark_textures.py` rewrites the atlas and its emission map (deterministic).
- Godot: `bash tools/gdtest.sh --import <log>` once (new class_name); then `--check`, `tests/smoke_all_stages.gd`,
  `tests/test_landmarks.gd` and the named tests, logs in `.claude/logs/rs-landmarks/` (main checkout). One Godot at a time.
- Shots: `SHOTS_OUT=<main>/docs/shots/rs-landmarks bash tools/shots/run.sh rs`. The bike rows of `rs` only work for the
  first bike row of a Godot run (a later row teleports the player but the mounted bike stays where it was), so the
  route rows are taken one per run with `SHOTS=<id>`.

## Design (one builder, nothing ticks)

`Landmarks.attach(roam)` builds every landmark once from the map keys and returns one `Node3D` "Landmarks" (meta
`build_ms`, `colliders`, `texts`). Each landmark is a child `Node3D` in a local frame (origin on the ground, -Z along
the key's yaw) holding at most:
- `Body`: one merged vertex-colour mesh (flat normals; one shared material), shadows on;
- `Atlas`: textured quads on `landmark_atlas.png` (posters, the pharmacy box, the pink sign tower, the rock sign, the
  gantry board, the depot sign), one shared material;
- `Glow` / `GlowAtlas`: night overlays in group `vice_neon` (hidden until ViceStyle shows them at night), additive
  unshaded shaders at `ViceStyle.sign_energy` (vertex colour, or `landmark_atlas_e.png`);
- `Water`: shader-only animation on `TIME` (fountain jets, the waterfall sheets, the seven-colour strips);
- a `TextMesh` (fallback font, 0.15 m deep) for the five big names, with its night copy in the glow group;
- `Col`: one `StaticBody3D` with box or cylinder shapes.
Every mesh has a visibility range. Placement rules shared by all: no collider inside a carriageway plus its apron, a
footway ribbon, 45 m of a baked cinematic stage (`NightRoads.cine_clear_points()`) or 8 m of a story anchor or bus stop;
the test checks every shape.

## Tasks

- [x] **L0. Plan.** This file.
- [x] **L1. Kit, textures, the diamond gate.** `Landmarks.gd` (kit, materials, map queries, attach), the atlas generator,
  the gate at `vgp_gate` (SV7.3, brief item 1): two pylons 24 m apart, three golden legs each, the gem caps, the beam with
  14 rhombi and "VINHOMES GRAND PARK" on both faces, a teal rhombus (not the real logo), the beds; night facets. The north
  pylon of the key's spot stands in a Microsoft footprint, so the gate slides along Cầu Vồng 5 into VGP until both pylons
  are clear (reported). `test_landmarks.gd` skeleton.
- [x] **L2. VinMall front, D2A arch and hoarding, Glory Heights sign** (brief item 2, SV4, SV13.2): the faceted canopy
  24 x 8 m at 6 m on four columns, "VinMall Grand Park" 2.4 m, the two-tone plaza (clamped to the road's apron), four
  poster banners; the pinwheel arch at `d2a_arch`, the fake-ivy hoarding on the D2A west side; the rock-wall sign at
  `glory_sign` with gold letters (atlas) in a pink-flower bed. Done: the plaza is clamped per 1 m column (6 m under
  the canopy, the road runs diagonally past the front), so the canopy is 5 m deep; the hoarding is 40 m in 4 runs
  behind the west footway; the map queries now use a 32 m grid (build 84 ms warm for L1 + L2, index 37 ms of it).
- [x] **L3. Golden Eagle, The Oasis, the VèoBus depot** (items 3 to 5): the column, the eagle, 8 jets, "GOLDEN EAGLE",
  100 date palms with night uplights; the pool deck, fountain tower, two thatched kiosks, 12 palms, the stone sign "The
  Oasis"; eight static VèoBus buses (the traffic model, one MultiMesh) in 60-degree bays, the shelter, the office, hedge
  and fence on the depot area with the gate at the bus stop. Done: the column stands on the mapped plinth 1503809270
  (7 of 8 jets in the lake), 100 palms, 2 kiosks, 12 Oasis palms, 8 buses, 203 m of hedge; the index now covers only
  260 m round the landmark sites (warm build about 95 ms with six other Godot runs on the machine).
- [x] **L4. Lumière entrance and the Rainbow Park waterfalls** (items 6 and 7). Done: the entrance stands on the drive
  off D1 between Tower A and Tower E (monolith, guardhouse, barrier, hedge island with two palms); two waterfall walls
  face each other across the pond with rainbow strips (shader TIME); the gym plaza is 16 m (the park strip beside the
  pond is too narrow for 20 m) on the green north of the pond.
- [x] **L5. Route pieces of SV13**: the Beverly drop-off island at the route start, the Nguyễn Văn Tăng junction corner
  (the blue pharmacy box on the turn corner, the pink sign tower), the lattice telecom mast, the D1 overhead gantry.
  Done: island 16 m from the route start (no collider), pharmacy fascia and awning on the road face of 9000000606, the
  pink tower and board on the wall of 9000001810 (no ground room off the apron), the mast 14 m off its key (the key is
  against walls), the gantry posts outside D1's apron with 5 m under the board. Kit appends are now push_back.
- [x] **L6. Shots, numbers, regression**: before/after shots, draw calls and build time against the limits; the named
  tests.

## Results

- Build (Landmarks.build, headless, the shipped map): about 82 ms cold and 58 ms warm with five other Godot runs on the
  machine (index 12, mall 22 cold with the atlas load, gate 11, depot 11); up to 200 to 390 ms when ten or more Godot
  runs share the machine. Limit +150 ms.
- Colliders 30 of 40; TextMesh texts 5 of 5 (VINHOMES GRAND PARK, VinMall Grand Park, GOLDEN EAGLE, The Oasis,
  LUMIÈRE BOULEVARD); Glory Heights and every shop sign are atlas quads. 46 day mesh instances on the whole map; only
  the big structures cast shadows, groves and small pieces do not; water, jets and rainbow strips move on shader TIME.
- Draw calls (shot_ops PERF_BARE, the same views with Landmarks off via a local switch vs on): gate +5 / night +7,
  mall +21 / night +25, eagle +23 / night +25, oasis +10, depot +18, Lumière +17, D2A route +16, N2 route +7,
  NVT junction +9, D1 +5, Beverly +3, Rainbow ride +3, forecourt 0. Limit +40.
- Shots: docs/shots/rs-landmarks in the main checkout (17 rs rows; before: docs/shots/rs-before).
- Green: --check, smoke_all_stages, test_landmarks, test_mapbuilder, test_roam_extras, test_free_roam, test_world_free,
  test_story_travel, test_no_real_brands, test_cine_transition.
- Changes against the plan: the gate slid 22 m along Cầu Vồng 5 (its key put the north pylon in footprint 9000002303);
  the mall pieces follow the new D2A-side mall_entrance / mall_plaza (40 x 15 m, canopy 8 m); the Rainbow gym plaza is
  16 m (20 m does not fit); the eight buses are kit boxes in the depot mesh, not the traffic model (the traffic model
  cost 8 to 10 surfaces per view and 30 ms cold); the pink tower is wall-mounted (no ground off the apron).

## Fix round (review `.claude/reviews/rs/landmarks.md`, 2026-11-26)

- [x] **B1. The Nguyễn Văn Tăng corner is the street stream's.** Removed `_build_nvt`, `_bld_by_id`, `_road_faces`,
  `_wall_quad`, `NVT_PHARMACY` / `NVT_PINK` / `PINK`, the `nvt_junction` site point, the `pharmacy`, `pink_tower` and
  `pink_board` cells and their generator functions (the atlas is regenerated; those rects stay grey), the NVT test lines
  and `"NVTCorner"` in `EXPECTED`.
- [x] **B2.1. The gate's spot is in the data.** `tools/osm_to_mapdata.py` (granted, one named line): `_along(cv5, 47.0)`
  instead of 25.0, so `vgp_gate` is [2198.48, 246.96, -69.9]; `assets/data/mapdata.json` regenerated, and that key is the
  only byte that changed (the unchanged generator reproduced the shipped file exactly first). `_build_gate` stands at the
  key; the slide loop stays only as a guard that warns. The test now asks for no slide.
- [x] **B2.2. `static func keepout(md: MapData) -> Array`**: 13 discs `[Vector2 centre, float r]` on the shipped map, the
  same shape as MapBuilder's `palm_keepout` / RoadDress's `keep` / StreetLayer's `extra_keep`:
  - the gate key, r 18 (12 m half span + the 4 m caps, plus 2);
  - the mall canopy (4.8 m out from `mall_entrance`), r 14;
  - the D2A arch, r 7; the Glory Heights and Oasis signs, r 6;
  - the eagle column r 8, its name r 6, and r 10 where the line column -> name meets the road (the verge palm that hid
    the column in rs_eagle);
  - the Lumière monolith's road side (local (-6, 0, 3)), r 8;
  - the telecom mast r 6, each D1 gantry post r 3, the Beverly island r 10.

  It builds nothing: it indexes the map once per MapData (about 18-24 ms, cached) and runs the same spot searches the
  builders now share (`_arch_spot`, `_eagle_spot`, `_eagle_bank`, `_lumiere_spot`, `_mast_spot`, `_gantry_spot`,
  `_island_spot`), so the discs sit where build() puts the pieces. test_landmarks checks every built piece lies in a disc.
- [x] **B2.3. Integrator lines** (not in this branch: roads' and street's files). Each does nothing when Landmarks.gd is
  absent. The call goes through `Script.call` so no file names the `Landmarks` class (checked headless with a probe
  script: 13 discs; the absent path adds nothing).
  1. `scripts/MapBuilder.gd`, `_palm_context`, right after the `for k: Variant in o["palm_keepout"]:` loop (before
     `var no_go: Array = []`):
     ```gdscript
     	if ResourceLoader.exists("res://scripts/city/Landmarks.gd"):   # phố thật landmarks: no palm on the gate, the monolith, the eagle view
     		keep.append_array((load("res://scripts/city/Landmarks.gd") as Script).call("keepout", md))
     ```
  2. `scripts/city/RoadDress.gd`, `_context`, right after `var keep: Array = (pc["keep"] as Array).duplicate()`:
     ```gdscript
     	if ResourceLoader.exists("res://scripts/city/Landmarks.gd"):   # phố thật landmarks: no street tree through the gate
     		keep.append_array((load("res://scripts/city/Landmarks.gd") as Script).call("keepout", md))
     ```
     Note: `_context` builds `keep` from `MapBuilder._palm_context`, so with line 1 in, the discs arrive twice. That is
     harmless (13 more distance checks per tree), but line 2 can be dropped when line 1 goes in.
  3. `scripts/roam/StreetLayer.gd`, `attach`, right after the story-anchor loop (before `LookSwitch.ensure_loaded()`):
     ```gdscript
     	if ResourceLoader.exists("res://scripts/city/Landmarks.gd"):   # phố thật landmarks: infill lots and props stay off them
     		extra.append_array((load("res://scripts/city/Landmarks.gd") as Script).call("keepout", m))
     ```
  The cache is a static var, filled on the first call. All three callers run on the main thread at build time.
- [x] **S1. The map index.**
  - Buildings are indexed by their bounding box, in every site cell the box touches, not by their first vertex.
  - `site_points()` comes from the builders' own constants: `LUMIERE_KEY`, `ROUTE_START`, and the box centres of
    `DEPOT_AREA`, `RAINBOW_POND` and `EAGLE_WATER` read from MapData, plus `SITE_KEYS`. The duplicated `SITE_POINTS`
    table is gone.
  - `building_gap`, `road_gap` and `nearest_road` count every query that reaches past the indexed cells and
    `push_warning` once (`unindexed_queries`).
  - test_landmarks has an independent checker: plain distances over every `md.roads()` and `md.buildings()`, with no
    grid and no site filter. It checks every collider sample (off roads, footways and footprints), the gate pylons, the
    mast and the gantry posts, and that the index gives the same gap as the checker at every collider sample.
    `unindexed_queries` must stay 0.
- [x] **S5. The eagle's height.** `EAGLE_COLUMN_H` 13 -> 3 m, so the eagle tops out at 15.2 m (SV5.3: 12-15 m; it was
  about 25 m). The data is unchanged. The 7.6 m stone drum stays, because it must hide the mapped 7.2 m "shophouse"
  1503809270 in the lake. So the look is a tall drum, a short fluted column and the eagle, and not the brief's
  3 m plinth with a 13 m column. test_landmarks checks a top of 13-16 m.
- [x] **S6. rs_mall_night.** The mall's night overlays (the lit facets, the name's glow copy, the poster emission) now
  run at `MALL_GLOW` 0.7 of the sign energy, and every fifth facet is lit instead of every third. The measurements
  (contact.py, the same view on this branch, five other Godot runs active) show the excess is not ours:

  | rs_mall_night | mean |
  |---|---|
  | Landmarks switched off (a local switch, not committed) | 85.7 |
  | Landmarks on, before this fix | 85.4 |
  | Landmarks on, after this fix | 85.1 |

  The landmark makes the view darker: the canopy hides part of the bright façade. The +4.3 over rs-before's 80.7 comes
  from the base mall façade (its lit floor bands) after the rs-base merge, not from Landmarks. Getting to 80 or below
  needs the mall skin (towers stream, or MapBuilder's facade night energy). Shots: `docs/shots/rs-landmarks-fix` (and
  `off/`) in the main checkout.
- [x] **S4. The mall name.** No change here. The canopy letters stay, and towers is asked to skip its floating label
  for the mall. The sale poster now says "KHUYẾN MÃI 50%", so it no longer repeats the towers band's "GIẢM GIÁ".
- [x] **S2 (perf gates).** Skipped as asked: the coordinator runs `test_mayhem_perf` and `test_bike_perf` at integration.
- [x] **Nits.**
  - Done:
    - The palm groves free CityProps' shadow-only "Shadow" child, so they really cast no shadows. This lowers draw calls
      a little; the plan's earlier numbers included that child.
    - The Rainbow strips are night-only (`vice_neon`, hidden at build) and run at the sign energy.
    - The stale comment in `_offset_ring` is gone.
    - Brief colours: eagle gold #D4A537, Oasis deck #F2EFE6, Oasis stone #D8C9B0, depot green #4E9A3A (roof and
      buses), waterfall stone #8C8478. The eagle's wing span is 5 m (was about 7.2 m).
    - Story anchors: `attach()` adds the live `story_roam.anchors`. `story_anchor_points` adds
      `StorySideActivities.spots()`. The copied StoryRoam anchors stay only as the headless fallback.
    - Tests: the "nothing ticks" check now greps the script for `_process` / `_physics_process` / `set_process(true`.
      The cinematic-clearance check also covers MultiMeshInstance3D (the groves).
    - The generator stops with an error when Arial Bold or Segoe UI Bold is missing. It no longer falls back to
      Pillow's default font, which has no Vietnamese letters.
  - Recorded, not changed:
    - **Lumière monolith.** It is 3.2 x 4.5 x 0.9 m #2B2B2E; the brief has 1.2 x 3 x 0.6 #4A4A4A. The wider face
      carries the two-line name at 0.34 m, which is small. A 1.2 m face cannot carry the name.
    - **"GOLDEN EAGLE" letters.** 1.0 m, brief 1.2. At 1.2 m the name is wider than its 8.4 m stone base.
    - **Eagle palms.** On a 14-45 m disc round the column, with the view lane to the name kept open. The brief has a
      ring 8-40 m from the water edge.
    - **The Oasis sign.**
      - The letters are bronze #6B4A1E, not gold, for contrast on the light stone.
      - The wall is 7 x 1.5 x 0.8 m, brief 6 x 1 x 1. The 0.75 m name needs the height.
    - **Depot roof.** About 37 x 9.8 m over the eight 60-degree bays, brief 30 x 8.
    - **Fonts.** The TextMeshes use the project's fallback font. That is the same face the HUD uses, because the
      project ships no HUD font file.
    - **The D2A arch** spans no path: its posts stand along D2A's footway at the key's yaw. A side road through it is
      a data question for rs-data.
    - **The gate's cap overhang.** The pylon clearance (2.6 m) is smaller than the cap radius (4.0 m). Today the caps
      clear the 7.2 m roof by 3.6 m, and the key is now fixed in the data.
    - **Glow energy is read once at build.** ViceStyle.set_night_energies (LookSwitch) updates only MapBuilder's facade
      materials. A look-set change leaves the landmark glow at the energy it was built with. Fixing this needs a
      registration hook in ViceStyle, which is not this stream's file.
    - **The depot buses** are kit boxes, not the traffic model: draw calls and 30 ms cold. The owner will see two bus
      looks.
- [x] **Fix round green**, run one at a time with other Godot runs on the laptop:
  - passed: --check, smoke_all_stages, test_landmarks, test_mapdata, test_mapdata_real, test_mapbuilder,
    test_cine_transition, test_no_real_brands, test_story_travel, test_free_roam (exit 139 after SUCCESS);
  - logs: `.claude/logs/rs-landmarks-fix/`;
  - Landmarks.build is 120-130 ms with five other Godot runs active; keepout() is 18-24 ms the first time.
  - Re-shoot after the merge: rs_lumiere, rs_eagle (day and night), rs_gate, rs_gate_ride and rs_mall.
