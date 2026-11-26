# Wave "phố thật" brief: real streets, real towers, real places

The owner lives in Vinhomes Grand Park (VGP). Today the map has the right roads and footprints, but every tower wears one
of two tiles, 17 real towers are missing, every VGP road is 6 m wide, and the places a resident knows (the diamond gate,
the Light Park trees, Golden Eagle, the VinMall glass, the Ginza block) are not there. This wave makes the streets, the
houses along them and the inside of VGP look like the real place, from two research passes:

- `.claude/research/real-streets-2026-11-19.md` ("research" below; "R5.7" is its section 5, item 7), text sources and
  the project's own OSM extract;
- `.claude/research/street-view-notes-2026-11-19.md` ("SV" below; "SV7.3" is its section 7.3), Street View and
  satellite, June to September 2026. Where the two disagree, SV wins (it is what the place looks like today).

Both are in the MAIN checkout and git-ignored: read them by absolute path
`C:/Users/nguye/.gemini/antigravity-ide/scratch/fptu-godot4-simulator/.claude/research/`.

- Repo: `C:/Users/nguye/.gemini/antigravity-ide/scratch/fptu-godot4-simulator`. Start from main after every Wave 8
  branch is merged (city in particular: its UV contract, shophouse atlas, aprons, emission maps and `LookSwitch` are the
  base of this wave; plan `docs/superpowers/plans/2026-11-17-w8-city.md`). This wave shares no file with the Wave 9
  streams (checked against the ownership table of `2026-11-17-wave9-brief.md`), so it may run before or beside Wave 9.
- Binding rules: `docs/dev/AGENT_RULES.md`. Read it first. Then the master spec
  `docs/superpowers/specs/2026-11-17-waves-8-9-master-design.md` ("the spec") sections 0, 1, 2.4, 2.7, 14.1 to 14.6,
  14.11 and 18.
- Hard limits (spec 1.2 and the owner): real place names stay (Vinhomes Grand Park, The Beverly, Masteri, Lumière
  Boulevard, Golden Eagle, the street names, the tower codes); every shop, stall and sign word is a parody or a plain
  generic word from `scripts/roam/StreetNames.gd` (spec 18), never a chain and never a copy of a real logo; everything is
  built by code (no photo textures, no downloads, no AI images); under 3 ms per physics frame.
- Colour and shape numbers below are marked (SV) when Street View settled them, (R) when only text sources give them, and
  (S) when they are a suggestion nobody has seen. SV hexes are daylight estimates, plus or minus 10 %.

### What this wave replaces, pulls forward and drops (the spec is not edited; this table is the record)

| Spec section | What happens |
|---|---|
| 14.11, first bullet (tower and mall facades: floor bands, base, crown; the mall's own tile) | **Replaced and pulled forward** from Wave 11 look3 by stream towers (per-subdivision skins). The rest of 14.11 (skyline ring, canteen hall, palm trunks, canal scroll, cross-fade, SMAA, sidewalk tile) stays in Wave 11. |
| 14.6 (the street layer, `StreetLayer`) | **Pulled forward** from Wave 10 stream street for the VGP streets and Nguyễn Xiển only, same file, same names, same rules. Wave 10 street widens its scope to the rest of the map and adds the seated people; it extends this file, it does not rewrite it. 14.7 (the crowd) stays in Wave 10. |
| 13.1, last bullet (the entrance kit at lower detail on BE1 to BE7) | **Pulled forward** as part of the podium kit of stream towers, for BE1, BE2, BE3, BE5, BE7. BE6's podium, lobby and site stay in Wave 10 stream home. |
| 14.3 (shophouse fronts) and 14.4 (the apron) | **Extended**, not changed: the atlas and its UV contract stay; the Nguyễn Xiển "home and car" mix arrives as street-layer signs; the apron gets a per-road width and kind. |
| 12.3 (VèoBus) | The depot is dressed (static buses). Fares, routes and the GRP1 loop are unchanged. |
| R5.24 (FPTU campus planters) | **Dropped**: already built (`FPTUCampusBuilder`, the terracotta balcony and `planter` boxes on every floor; SV8 confirms the real look matches). |
| R5.17 (the gate, "unconfirmed") | **Settled** by SV7.3: the gate exists at the route's own turn-in. Built by stream landmarks. |
| R5.21 (Ginza "Japanese touches") | **Corrected** by SV2.3: the block is European neoclassical. No noren, no lanterns. |
| R5.1 ("21 towers") | **Corrected**: the project's OSM extract holds 17 dropped apartment towers (counted 2026-11-19, listed in step 0). |

## Order

1. **Step 0, one agent: `data`.** The map data, the data contract every stream reads (new fields, new landmarks), the
   three shared helpers, all shot rows of this wave and the "before" shots. Merge into main (`git merge --no-ff`,
   re-import, check, smoke, its tests) before step 2.
2. **Five streams in parallel**, each in `.claude/worktrees/rs-<stream>` on branch `rs-<stream>`, forked from main after
   step 0: `towers`, `roads`, `street`, `landmarks`, `parks`.
3. **Integration:** merge one stream at a time in the order towers, roads, street, landmarks, parks; after each,
   re-import, `--check-only`, the smoke test and the touched tests; after the last, the full regression
   (`bash tools/regress.sh`), the cinematic tests, the Màn 1 race sim and the perf gates alone on AC power, then the
   whole shot group `rs` once more.

Why a step 0: four of the five streams need the same new data (skins, road profiles, landmark points) and the same shot
rows. One small data pass first means nobody edits `tools/osm_to_mapdata.py`, `mapdata.json`,
`tools/shots/shot_table.gd` or `RoamExtras.PATHS` in parallel.

## Streams and file ownership

Stay inside your own files. The few edits a stream needs in another stream's file are under "Named lines".

| Stream | Owns (edit freely) | Effort |
|---|---|---|
| **data** (step 0) | `tools/osm_to_mapdata.py`, `assets/data/mapdata.json`, `tests/test_mapdata.gd`, new `tests/test_mapdata_real.gd`; new `scripts/city/PodiumPlan.gd`, `scripts/city/CityProps.gd`; during step 0 only: the `rs-*` rows at the end of `tools/shots/shot_table.gd` and three lines in `scripts/roam/RoamExtras.gd` `PATHS` | high |
| **towers** | new `scripts/city/TowerKit.gd`, `scripts/city/TowerSkins.gd`, `generate_city_textures.py`, `assets/textures/city_*` (new `city_skin_*`), `scripts/ViceStyle.gd`, `scripts/LookPresets.gd`, `scripts/look/LookSwitch.gd`, `tests/test_city_textures.py`, `tests/test_city_textures.gd`, new `tests/test_tower_kit.gd` | high |
| **roads** | `scripts/MapBuilder.gd`, `scripts/roam/NightRoads.gd`, new `scripts/city/RoadDress.gd`, new `generate_road_textures.py` and its `assets/textures/road_*`, `tests/test_mapbuilder.gd`, `tests/test_night_roads.gd`, `tests/test_palms.gd`, new `tests/test_road_dress.gd` | high |
| **street** | new `scripts/roam/StreetLayer.gd`, new `generate_street_textures.py` and its `assets/textures/street_*`, new `tests/test_street_layer.gd` | high |
| **landmarks** | new `scripts/city/Landmarks.gd`, new `generate_landmark_textures.py` and its `assets/textures/landmark_*`, new `tests/test_landmarks.gd` | high |
| **parks** | new `scripts/city/ParkLife.gd`, new `generate_park_textures.py` and its `assets/textures/park_*`, new `tests/test_park_life.gd` | high |

### Named lines (the only edits allowed in a file another stream owns)

| Who | Where | What |
|---|---|---|
| towers | `MapBuilder.build_building` (roads) | the delegate at the top, three lines: `if TowerKit.handles(b, o): return TowerKit.build(parent, b, o)` |
| towers | `MapBuilder._build_msft_chunk` (roads) | nothing: Microsoft footprints are never skinned |
| street | `MapBuilder._build_pois` (roads) | one skip: a POI for which `StreetLayer.owns_poi(p)` is true gets no floating `Label3D` (its name is on its sign, spec 14.6) |
| street, parks | `LookSwitch` set table (towers) | one row each: "phố thưa / phố đông" (street), "cây đèn A / B / C" (parks) |
| roads | `scripts/roam/RoamTraffic.gd` (nobody's) | only if traffic spawns on the Ring Road 3 deck: one exclusion for bridge ways of class motorway |

No edit is needed for these, by design: `StreetLayer`, `RoadDress`, `Landmarks` and `ParkLife` attach through
`RoamExtras` (step 0 adds their paths; a missing script is skipped, so each stream works alone); the tower kit reads
`skin` from the data; every stream reads landmark points through `MapData.landmark()`; podium kinds come from
`PodiumPlan`, so the tower signs and the street-layer café sets agree without calling each other. `FreeRoam.gd` (Wave 9
week) and `RoadManager.gd` are not touched: Màn 1 gets the new tower skins automatically through `MapBuilder`, nothing
else.

## Step 0, agent data: the map, the contract, the views (R4, R5.1, R5.8, R5.20, SV10, SV11)

1. **Restore the 17 towers.** In `tools/osm_to_mapdata.py` keep every `building=apartments` whose centroid lies inside
   the VGP landuse way (`VINHOMES_LANDUSE_WAY`), whatever its distance to BE6 or the route; region `"vinhomes"`, new
   field `"skyline": true`. They are (centre x, z): S1.01 (2227, 486), S1.07 (2325, 441), S2.01 (2383, 402), S2.05
   (2469, 388), S3.03 (2709, 285), S3.05 (2647, 325), S7.02 (2908, -241), S7.03 (2957, -337), S8.01 (2839, -264), S8.02
   (2835, -344), S8.03 (2884, -398), S9.01 (2918, -459), S9.02 (2921, -554), S9.03 (2965, -651), Lumière Tower C (3236,
   254), D (3178, 317), E (3173, 205). They stand 209 to 431 m from the route and fill the right side of Cầu Vồng 5.
   They are full buildings with their trimesh collider; labels off (`skyline`). Region rule and counts in the file
   header.
2. **Levels** (heights stay `levels x 3.2 m`): OSM tags win where present (S1.01 25, S3.03 25, S3.05 35, S8.03 25,
   Lumière C 28, D 30, E 32, Masteri and Solari as tagged). Untagged Rainbow towers 30 (SV2.1: the gate-side tower reads
   about 30), S2.05 35 (R). Untagged Origami towers `22 + (id % 5)` (22 to 26; SV2.2 "22-28", R "20/26"). The Opus One
   OS1, OS2, OS3, OS5: 33 (R; see "Defaults" for the site look). BE1 to BE7 stay 30. VinMall: levels 5, `"height": 28.0`
   (SV4). F-Town 3: levels 7, height 28.0, style `"tower"` (R). The Ginza block (the 1 555 m2 footprint at (3033, -405)):
   levels 4, height 16.0 (SV2.3).
3. **Skins (new field `"skin"`)**, the contract of stream towers. `style` does not change (ViceStyle, the window grid
   and every existing test key on it).

   | skin | buildings |
   |---|---|
   | `beverly` | Tòa BE1, BE2, BE3, BE5, BE6, BE7 |
   | `oasis` | the BS towers inside the area "The Oasis": BS11, BS12, BS15, BS16 |
   | `solari` | BS7, BS8, BS9, BS10 |
   | `glory` | GH1, GH2, GH3, GH5, GH6 |
   | `rainbow` | S1.xx to S5.xx (all, restored included) |
   | `origami` | S6.xx to S10.xx (all, restored included) |
   | `masteri` | Masteri Centre Point Tower A, B, D, E and the "Tower C" at (3413, -126) |
   | `lumiere` | Lumière Boulevard Tower A, B ("Tower B" at (3277, 171)), C, D, E |
   | `opus` | Tòa OS1, OS2, OS3, OS5 |
   | `mall` | VinMall Grand Park |
   | `ginza` | the Ginza block |
   | `office` | F-Town 3, the office tower of "Defaults" |

   Also per building: `"podium"` (storeys of shop base: 2 for the tower skins, 1 for `lumiere`, 0 for `mall`, `ginza`,
   `opus`) and `"crown"` (`flat`, `step3` for origami, `gold_band` for glory, `led` for lumiere, `site` for opus).
4. **Names.** Add `DISPLAY_BY_ID` (OSM id beats name, because two buildings are called "Tower C"): "Tower B" (3277, 171)
   -> "Lumière Boulevard - Tower B"; "Tower C" (3413, -126) -> "Masteri Centre Point - Tower C"; "Tower C" (3236, 254) ->
   "Lumière Boulevard - Tower C"; "Lumière Boulevard, Tower E" -> "Lumière Boulevard - Tower E". Water 1503809268 (the
   eagle, centre (3619, -383)) gets `"display": "Hồ Đại Bàng"`. `tests/test_no_real_brands.gd` must still pass (never
   write the real mall brand in a string).
5. **Road profiles (new fields on roads):** `"real_width": true` where the width changed, `"walk"` (apron metres),
   `"walk_kind"` (`tiles`, `tiles2` two-tone beige and grey, `forecourt` concrete and earth), `"verge"` (`palm`,
   `broadleaf`, `shade`, `none`), `"median"` on one-way pairs (`planted`, `barrier`), `"deck_h"` on bridges.

   | road (OSM name or id) | carriageway m | lanes | walk | walk_kind | verge | median | source |
   |---|---|---|---|---|---|---|---|
   | Đường D2A, one-way pieces | 7.0 each | 2 | 4.0 | tiles | palm | planted (1.5 m, red and white kerbs) | SV6 |
   | Đường D2A, two-way pieces (1278461375, 1414545027) | 9.0 | 2 | 4.0 | tiles | palm | - | SV6 |
   | Đường Anh Đào, Đường Anh Đào 3 | 14.0 | 4 (double yellow centre) | 5.0 | tiles (`tiles2` on the ways within 30 m of the Ginza block) | broadleaf (palm there, SV2.3) | - | SV2.2, R S25 |
   | Đường Anh Đào 2, Anh Đào 5 | 10.0 | 2 | 4.0 | tiles | broadleaf | - | (S) |
   | Đường Hải Đăng | 9.5 | 2 | 4.0 | tiles | palm (tower side only) | - | SV1 |
   | Đường Cầu Vồng 2, 3, 5 | 8.5 | 2 | 3.0 | tiles | broadleaf | - | SV2.1 |
   | Đại lộ mua sắm Rodeo | 11.0 | 2 | 5.0 | tiles2 | palm (8 m) | - | SV3.1, R5.7 |
   | Đường N2, Hoa Giấy, D9, V3, M1, T2 to T18, Masteri Centre Point, Đường D1 (VGP piece) | 10.0 | 2 | 4.0 | tiles (`tiles2` for Masteri Centre Point) | broadleaf (palm for Masteri Centre Point) | - | SV6 "8-12 m" |
   | Nguyễn Xiển north of the gate (1187210564, 1215959106, 292072052, 1215959105, 1427314732) | 8.0 (unchanged) | 2 | 3.0 | forecourt | none | - | SV7.1 |
   | Nguyễn Xiển south of the gate, the one-way pair (32899387, 1187210566) | 7.0 each | 2 | 3.0 | forecourt | shade (east side only) | barrier | SV7.1 |
   | Cầu Vồng 5 junction piece, Cầu Rạch Hầm, every campus road, Phước Thiện, Nguyễn Văn Tăng | unchanged | | 3.0 | tiles (forecourt on Nguyễn Văn Tăng) | unchanged | - | cine rule below |
   | Cầu cạn Đường vành đai 3 (both ways) | 11.0 (unchanged) | | - | - | - | - | `deck_h` 9.0 (SV9) |
   | Đường D1 at the campus (primary pairs) | unchanged | | - | - | - | wide (lawn) | SV8 |

   Guards: a widened carriageway (plus kerb) may not overlap an OSM building footprint (clamp it to 0.5 m clear and
   print the road); no road with `real_width` lies within 45 m of a baked cinematic stage (`NightRoads.cine_clear_points`,
   spec 2.7; the three stages at the Rạch Hầm bridge (2113, 111), (2145, 150), (2180, 160) are why the bridge and its
   approaches keep their width).
6. **Landmarks (new keys in `landmarks`)**, read through `MapData.landmark()`:
   `vgp_gate` [2178, 255, yaw] (on the Cầu Vồng 5 centreline 25 m east of the Nguyễn Xiển junction (2154, 263), yaw
   along the road; SV7.3 places it at about (2170-2190, 264)); `golden_eagle` [3619, -383] (the wing meeting point of
   water 1503809268; SV5.3 pin (3624, -388)); `light_park` [3753, 97] (SV5.2); `light_trees`: the 15 beds as
   [x, z, radius, height] (ids 1114716615, 1507677952, 1507677953 are the three 171 m2 beds, height 17; the twelve 67 m2
   beds 1114716622 and 1507677941 to 1507677951 alternate 13 and 9 by id); `central_lawn` [3871, 59, 55] (park
   1114728515, 9 519 m2, SV5.1 "110-120 m across"); `mall_entrance` [x, z, yaw] (the midpoint of the mall edge whose
   outward normal is closest to +z, the D2A side; SV4 saw the entrance canopy from the south); `night_market`
   [3850, 180, 3910, 310] (R1.5); `vinbus_depot` [3583, -510, 3649, -430]; `oasis_pool` [3678, -606];
   `oasis_sign` (the edge point of "The Oasis" nearest (3588, -508)); `ginza_block` (its building id); `opus_site` (the
   area "The Opus One"); `beach_line` (a candidate: the longest run, up to 400 m, of lake-water edge within 300 m of
   `light_park` on the side facing it; printed so the parks stream confirms it on the aerial shot);
   `footbridge` (a straight water crossing of 70 to 110 m within 250 m of `light_park` if one exists, else absent).
7. **The office tower (synthetic, "Defaults" below):** one building, id 9100000001, `"source": "synthetic"`, name and
   display "Tòa văn phòng 45 tầng", a 40 x 32 m rectangle centred at (3560, 620) (free of map buildings, roads and water
   by 26 m), levels 45, style `tower`, skin `office`, `skyline`.
8. **Helpers.** `scripts/city/PodiumPlan.gd` (static, no autoload names): `bay_kind(building_id, edge, bay) -> String`
   with the weights of R5.3, drinks 35 %, shops 25 %, services 25 %, food 15 %, deterministic; `cell_of(kind, seed) ->
   int` (the podium atlas cell, see stream towers). `scripts/city/CityProps.gd`: `date_palm_mesh(height)` (SV: Phoenix
   type, 4 to 6 m, a squat 0.5 m six-sided trunk with a diamond-ringed code-drawn bark #8F8578, 16 arching fronds
   #4E7A3E), `multimesh(parent, mesh, xforms, range_m)` (one MultiMeshInstance3D, no shadow beyond 120 m, the visibility
   range set). Both used by several streams, so they land first.
9. **RoamExtras paths:** add `res://scripts/city/RoadDress.gd`, `res://scripts/city/Landmarks.gd`,
   `res://scripts/city/ParkLife.gd` (the street layer's path is already there).
10. **Shot rows and before shots.** Every row of "Views" below, all in one group `rs` (the "groups" column says who
    compares which pair), at the end of `tools/shots/shot_table.gd`. Check each one frames what it names (move the
    camera if it sits inside a building). Take the before shots on main after Wave 8 and before your own data change:
    `SHOTS_OUT=<main>/docs/shots/rs-before bash tools/shots/run.sh rs`, with mean brightness and draw calls. Then the
    same after your data change into `docs/shots/rs-data/`.

Tests: `tests/test_mapdata.gd` (at least 57 buildings of style tower or beverly in the vinhomes region, 40 today;
every `building=apartments` in VGP has a `skin`; the 17 ids present with `skyline`; levels of item 2; the BE6 checks
unchanged); new `tests/test_mapdata_real.gd` (the road table, the two guards, every landmark key present and inside the map, the beds count 15 with three at 17 m, display
names, PodiumPlan shares within 3 points of the weights over 2 000 bays); `tests/test_no_real_brands.gd`,
`tests/test_mapbuilder.gd`, `tests/test_free_roam.gd`, `tests/test_roam_traffic.gd` (stays green; the four lanes are
in the data: `lanes` 4 on Anh Đào, Anh Đào 3 and N2, 2 on Anh Đào 5 per SV13.3, checked by test_mapdata_real; RoamTraffic
still lays one lane per direction, four-lane traffic is an optional named line for roads, review rs-data S10),
`tests/test_road_nav.gd`, `tests/test_night_roads.gd`, `tests/test_palms.gd`, `tests/test_cine_transition.gd`,
`tests/test_story_framing.gd`, `tests/test_story_cines.gd`. The route roads Hải Đăng, D2A, Anh Đào 5 and Cầu Vồng 5
change width, so: `tests/test_stage1_race.gd -- --sloppy` on Thường and Dễ over 8 seeds and `tests/sim_side_race.gd`,
before and after means in the report.

## Stream towers: every subdivision in its own clothes (SV1 to SV4, SV11; R5.2, R5.3, R5.4, R5.20)

One kit for every skinned building, one atlas per skin, the same three surfaces per building as today (walls, roof,
parapet), so the draw calls do not grow with the detail.

**The atlas contract** (write it in the `TowerKit.gd` header; `tests/test_tower_kit.gd` enforces it):
`assets/textures/city_skin_<skin>.png`, 512 x 768 px, nine rows of 85.3 px. Row 0 is the crown storey, rows 1 to 6 the
body (six storeys that repeat, so bands every 1, 2 or 3 floors tile), rows 7 and 8 the podium. Rows 0 to 6: `u` spans
18 m (six bays of 3 m, two groups of three for the stepped bands). Rows 7 and 8: eight shopfront cells, one bay each,
two storeys tall, cell = `PodiumPlan.cell_of(kind, seed)` (0 to 2 drinks: CÀ PHÊ, TRÀ SỮA, NƯỚC ÉP; 3 and 4 shops:
MINIMART, TẠP HÓA; 5 and 6 services: NHÀ THUỐC, NGÂN HÀNG; 7 food: CƠM PHỞ; generic words, no chain colours). Emission
`city_skin_<skin>_e.png`, 256 x 256: an 8 x 8 grid of one-bay one-storey cells on UV2 as in Wave 8 T2 (body rows 1 to 6
with about 35 % lit, warm 60 %, cool 25 %, TV blue 15 %, shifted per building), row 7 all lit as shop glow, row 0 dark
except the `led` and `mall` skins. Body windows are drawn at 30 to 40 % value and signs at full value, and the skin
materials use `ViceStyle.sign_energy` (1.6), so signs bloom above the 1.4 threshold and windows do not. Classic and vice
both get the skins (real colours are not a look), and the night emission follows `vice_neon` rules as today.

1. **`TowerKit` and the delegate.** `TowerKit.handles(b, o)` is true for a building with a `skin` at lod 0 or 1 (lod 2
   keeps the boxes of `_build_buildings`, Màn 1's Vinhomes view). `TowerKit.build` emits walls through the atlas rows
   (podium storeys, body storeys with `v` per storey index mod 6, the crown storey), the roof and the parapet with
   `MapBuilder`'s own helpers, the same collider and roof light rules, and the same node name and meta. Test
   `test_tower_kit.gd`: the surface count is 3 per building, UV rows match the storey kinds, UV2 present, no mirrored
   podium sign, the delegate is off for unskinned buildings and at lod 2, `test_mapbuilder.gd` still passes.
2. **The colour table** in `TowerSkins.gd` (one dictionary per skin; `generate_city_textures.py` draws the atlases from
   the same numbers, `tests/test_city_textures.py` checks the main hexes at sample pixels within 6 %):

   | skin | body | bands and accents | podium | crown |
   |---|---|---|---|---|
   | beverly | charcoal #46484D, glass #3A4652 | gold floor bands #C9A04A every 2 floors, stepped one floor on alternate 3-bay groups; white rounded frames #EDEDEA: a vertical strip at each corner, a horizontal band every 4 floors; top 6 storeys with a white band every 2 floors (SV1) | dark glass with a gold transom | white parapet 1.5 m |
   | oasis | brown-grey #5A524C | cream bands #D9CBB0 every 3 floors, cream vertical frames stepping one bay sideways at each band (zig-zag); short faces glass in light grey #C9CCCF (SV3.1) | beige stone #D8C9B0 | plain, top 3 storeys 10 % lighter |
   | solari | taupe-grey #6E6A66 | gold bands #C9A04A every 3 floors, white balcony frames #EDEDE8 (SV3.1) | light stone, glass | plain |
   | glory | charcoal #3B3E44 | gold vertical strips #E3B33A in every second bay recess, white slab band #EDEDE8 every floor, glass balcony rails (SV3.1, R1.3 photo) | light podium, glass | gold parapet band 2 m #E3B33A |
   | rainbow | white #F1F1EE, windows #4C5A68 | grey full-height recess strips #9DA1A6 at bays 2 and 5 of the 18 m tile (about every 9 m), charcoal balcony frames #3A3C40; no colour bands (SV2.1: the rainbow is only in the gate and the park) | white pilotis and glass | plain |
   | origami | light grey-white #E6E8EA | grey recess strips #9DA1A6, dark window bands #4A5560 (SV2.2) | glass | `step3` (task 4) |
   | masteri | white #F2F3F3 | an even 3 m x 3.2 m square window grid, dark grey glass #4A4F55 in white frames; top 5 storeys blue glass curtain wall #7FA7C9 (SV3.2) | bronze frames #6B5640 with glass | white and glass |
   | lumiere | cream #EEE9E0 | greige vertical panels #B7AA98 every third bay, two full-height green-wall strips #4E7A3E per long face from storey 3, planter boxes in the balcony recesses (SV3.3) | 1 storey dark grey stone #4A4A4A | `led` (task 5) |
   | opus | concrete #A9A9A4 | green safety mesh #4F8F5A on 40 % of the body bays | none | `site` (task 6) |
   | mall | aqua glass curtain wall #6FC3D6 with lighter mullions #A7DCE6, a floor band #E8EEF0 every 5.6 m | silver-blue pleat panels #B9D3E3 (task 7); the east part plain light blue-grey #A9B8C2 (SV4) | shopfront banners in the ground band | 2 m parapet, raised 2 m on the middle third |
   | ginza | ground floor beige-tan stone #D8C49A with round-arched openings (4 m wide, 5 m tall, dark glass, 5 m rhythm); upper floors cream #EFE8DA with pilasters, rectangular and arched windows, balustrade balconies (SV2.3) | (the ground storey is the arcade) | white cornice and a row of half-round white dormers every 5 m |
   | office | white #F2F3F3 with blue ribbon windows #6F94B8 every storey; F-Town 3 adds a planter line #4E7A3E every second floor (R3) | glass | plain |

3. **Podium and canopy (R5.3, spec 13.1 last bullet).** Podium storeys use rows 7 and 8 on every edge; on edges that face
   a carriageway within 25 m (the `MapBuilder._near_carriageway` test) the bays get their `PodiumPlan` cell and a 1.6 m
   deep canopy slab at 4.0 m, emitted into the parapet surface (no new surface). BE1, BE2, BE3, BE5, BE7 also get the
   lower-detail entrance of 13.1 on the edge nearest their road: a 6 m canopy, a glass door, a plaque with the tower
   code (real code, e.g. "BE3"). **BE6 is skinned but keeps its footprint, has no podium or canopy and no rounded
   corners**: its podium, lobby and site are Wave 10's, and the baked BE6 stages must not change.
4. **Shapes.** Beverly towers (not BE6): every convex corner of about 90 degrees whose two edges are 8 m or longer is
   rounded, radius 3 m in 3 segments, the facade `u` continuous round the arc (SV1). Origami `step3`: three setbacks of 2
   storeys at the top, each inset 2.5 m on the two longest faces (SV2.2). Ginza: the cornice as a 0.6 m projecting band
   and 0.8 m dormers in the roof surface. Colliders stay the footprint prisms.
5. **Lumière LED crown (R1.3, not seen at night by SV):** thin emissive lines on the four vertical corners and the
   parapet edge, warm white, night only, as row 0 and a corner column of the emission grid.
6. **The Opus One site ("Defaults"):** the top 8 of 33 storeys are an open concrete frame (0.3 m slabs, columns every
   6 m, no walls) emitted into the walls surface; two tower cranes over the four towers (yellow #F2C200, a 1.6 m square
   lattice mast to tower height + 15 m, a 50 m jib, a 15 m counter-jib, a red warning light on the jib tip in
   `vice_neon`), one MultiMesh of crane parts; blue hoarding 2.4 m #2E7DBA along the road edges of `opus_site`.
7. **VinMall (SV4, R5.4).** Height 28 m from the data; pleat panels on the two corner sections facing south and west,
   each about 20 m wide: triangular pyramids of 3 m base standing 0.8 m out from the wall, in the walls surface; at night
   emissive lines along the pleat edges, cyan #7FF3FF, at the sign energy (R "smart lighting"; not seen at night by SV).
   The entrance canopy, the lettering and the plaza are stream landmarks'.
8. **Look sets.** `LookSwitch` kind "tòa" by day: A "đúng màu" (the table), B "nắng chiều" (bodies 15 % toward #F4D9B8,
   glass 10 % lighter). Default A. Add the street and parks rows when they arrive (named lines).
9. **Shots and report.** The views whose groups column names towers, by day and at night, both sets, mean brightness
   and draw calls before and after; `tests/test_mayhem_perf.gd` and `tests/test_bike_perf.gd` with the skins on.

## Stream roads: widths, medians, kerbs, lamps, trees, the viaduct (SV6, SV7.1, SV8, SV9; R5.8, R5.16)

The widths arrive with the data; this stream makes the roads look like their cross-sections.

1. **Aprons per road.** `_emit_apron` uses `walk` (default `APRON_W` 3 m) and `walk_kind`: `tiles` the sidewalk material,
   `tiles2` a two-tone beige #D8C9A8 and grey #A9A9A4 pattern (`road_tiles2.png`, 1 m tile), `forecourt` mottled concrete
   #B5B0A6 with earth patches #9A7B5A (`road_forecourt.png`, 4 m tile, SV7.1 "earth-and-concrete forecourts"). One extra
   material per region at most. Test: apron widths follow the field, no collider, aprons still skip water.
2. **Kerb paint.** Red and white 1 m stripes (#C8302C / #EEEEEA) on median kerbs and on the first 6 m of kerb either side
   of a junction disc in VGP (SV6). One striped kerb material, so at most one more surface per region.
3. **Medians (`RoadDress`).** Between the two carriageways of a pair marked `median`: `planted` (D2A): the strip between
   the inner kerbs as low shrubs #3E7030 on soil, red and white kerbs; `barrier` (Nguyễn Xiển south of the gate): a
   0.5 m high, 0.4 m wide concrete barrier with red and white chevrons, a box collider chain merged into one body; `wide`
   (D1 outside the campus plot): lawn, date palms every 18 m (`CityProps`), rounded shrub mounds every 12 m (SV8). Test
   `test_road_dress.gd`: no median piece inside a carriageway, a junction disc or 45 m of a cinematic stage.
4. **Street trees.** `verge` `broadleaf`: rounded broadleaf trees of 8 to 12 m every 9 m on both verges, at the outer
   edge of the carriageway + 1.5 m, in a 1.2 m grass square drawn into the apron (SV2.1, SV6); `palm`: the existing
   palms at 8 m on Rodeo and 14 m elsewhere; `shade`: big rain trees 12 to 15 m every 18 m on the east verge of Nguyễn
   Xiển south of the gate with a grass verge under them (SV7.1); `none`: nothing. Palms and broadleaf never share a verge
   (`palm_points` skips `broadleaf` and `none` verges). Skips as the palms: 12 m of a junction, 8 m of a bus stop or a
   story anchor, 45 m of a cinematic stage. One MultiMesh per kind per 160 m cell, visibility 450 m, at most 1 400
   broadleaf trees per region (spacing grows to fit). Test: `test_palms.gd` updated, counts in band, no tree on a road,
   in water or in a building.
5. **Lamps (`NightRoads`).** VGP roads: single-arm grey steel poles 9 m on one verge (the park side where a park area
   touches, else the right-hand side), every 32 m; medians: double-arm 11 m poles every 36 m (D2A, D1); flat LED heads
   warm white #FFE9C8 in VGP, sodium elsewhere as today (SV6). The four real lights and the 4 Hz rule are unchanged.
   Test: `test_night_roads.gd` (spacing, pole kinds, none within 45 m of a stage, lights still capped).
6. **The Ring Road 3 viaduct (SV9, R5.16).** Bridge ways with `deck_h` rise to 9.0 m (the ramp rule unchanged, so only
   the far ends ramp; Cầu Rạch Hầm and every other bridge keep 6 m); single oval piers 2.4 x 1.6 m every 38 m; a solid
   1.1 m parapet; clean light grey concrete #B9BBB8; no traffic on the deck (it opens after 30 Nov 2026). A tree belt of
   two rows each side at 24 m and 30 m from the midline of the pair, every 10 m, from (2952, 384) to (3372, -753), and a
   1.8 m green mesh fence #4F8F5A at 20 m. Test: deck height, pier spacing, belt trees off roads and buildings.
7. **Signs.** Yellow and black street-name plates (#F2C200, black letters) on 3 m grey poles at VGP junctions of named
   roads, one per road per junction, at most 80, the real street name as a `Label3D` (visibility 35 m, group
   `world_name_labels` so cinematics hide it); "30" speed signs at the five VGP entrances; six yellow rumble bars 0.35 m
   wide, 1 m apart, 15 m before each named junction on Cầu Vồng 5 (SV2.1), in the overlay batch. EV charging posts
   (white 1.4 m post, blue screen emissive at night) in yellow-marked bays: 20 on the park side of Hải Đăng between
   x 3900 and 4100 and 12 on D2A near the Light Park (SV1, SV6), one MultiMesh.
8. **Shots and report.** The views naming roads, the F3 draw calls, and the perf gates with `RoadDress` on.

## Stream street: the street layer for VGP and Nguyễn Xiển (spec 14.6 pulled forward; SV7, R5.6, R5.10, R5.11)

Build `StreetLayer` exactly as spec 14.6 describes (three sub-layers, merged cell meshes, visibility 300 m, the density
rule, the colliders rule, the keep-clear rule, the two density sets), with one scope predicate,
`StreetLayer.in_scope(p)`: inside the vinhomes region (restored towers included) or within 30 m of any Nguyễn Xiển way.
Wave 10 widens that predicate; keep it one function. No seated people in this wave (they need the crowd work of 14.7).

1. **The frame and the atlas.** `generate_street_textures.py`: a 2048 x 1024 sign atlas (32 lightbox cells, 8 banner
   cells, 16 stall cells), corrugated sheet in blue-green #5F8F9A, green #3F7A4A and rust #8C7A6B, a cable strip. Text
   from `StreetNames` and the sign words below only. `owns_poi(p)` true for POIs in scope that got a sign. Test
   `test_street_layer.gd` (the 14.6 list: nothing in a carriageway, a building, water or a keep-clear circle; counts in
   the density band; cell meshes carry a visibility range).
2. **Nguyễn Xiển power line (SV7.2).** Concrete poles 11 m every 35 m (plus or minus 3 m) on the east side, 0.6 m
   behind the apron edge, two crossarms each, a transformer pair on every fourth pole; a sagging bundle of 10 wires
   (1.2 m sag mid-span, alpha-scissor ribbons) pole to pole, crossing the road to a west pole every fourth span.
   Nothing within 45 m of the three bridge stages (the line ends at a pole on each side of that gap). "KHOAN CẮT BÊ TÔNG
   0123 456 789" stencils on one pole in three.
3. **The west frontage, a "home and car" strip (SV7.2, R2).** For each front edge within 30 m of Nguyễn Xiển: a deep
   metal awning (2 m, rust or blue corrugated) on 60 %; a freestanding signboard (1.2 x 2.4 m panel on two posts, 3 m
   high, at the road edge) for one front in two; vertical lightbox signs as 14.6. Sign words by weight: NỘI THẤT 15 %,
   RÈM CỬA 10 %, SỬA XE 12 %, RỬA XE 8 %, ĐIỆN NƯỚC 10 %, CƠM BÌNH DÂN 12 %, LẨU DÊ 8 %, CẮT TÓC 8 %, NHÀ THUỐC 7 %, GẠO
   5 %, TẠP HÓA 5 %, each half the time with a `StreetNames` name of its kind (Nội Thất Ế Ẩm, Rửa Xe Bọt Tuyết Mùa Hè,
   Điện Nước Rò Rỉ, Lẩu Dê Ông Nội, Gạo Ngon Hết Sẩy, Cắt Tóc Chú Ba Kéo, Nhà Thuốc Uống Là Khỏi, Tiệm Sửa Xe Tư Lốp).
   Sign colours: red #D7262E with yellow #FFD400 letters, white with red, yellow with black; at night the 14.2 sign
   energy. House paint follows the existing shophouse tints; the SV7.2 colours (#E9E3D3, #F2E3A4, #BFD7E6, #BFE3CF) are
   the check for the shots.
4. **Real gaps stay gaps (SV7.2, R5.11).** A frontage gap of 8 m or more between front footprints gets a corrugated
   fence 2.2 m tall at the building line, a 3 m gate on 30 % of them, a "CẤM ĐỔ RÁC" board on 20 %, shrub tufts behind.
   Never fill a gap with a building.
5. **The east side (SV7.2).** Roadside stalls north of the bridge gap and between it and the gate: 6 umbrella stalls, a
   bánh mì cart, a coffee kiosk with a lit sign (Cà Phê Thức Tới Sáng), plastic stools, two lottery stands, a shipper
   asleep on his bike; corrugated fences before the vacant VGP lots.
6. **VGP ground props.** Motorbike strips at tower fronts (on the kerb side of tower edges facing a road within 25 m,
   0.8 m per bike, 70 % filled, 20 to 40 m runs; SV1); café sets (stools, low tables) in front of one podium bay in two
   whose `PodiumPlan.bay_kind` is drinks or food; the Ginza forecourt: 8 café tables and 6 signboard stands on the
   `tiles2` apron of the road in front of the block (Đường Anh Đào; SV2.3).
7. **The night market at the Light Park (R1.5, R5.6).** Night only (the nodes in `vice_neon`): 60 stalls in set "phố
   đông", 40 in "phố thưa", inside `night_market`, on aprons and lawn edges, never on a carriageway, 8 m clear of the
   three Light Park bus stops; red canopies 2.5 x 2 m, umbrellas, 3 food-truck boxes 5 x 2.2 x 2.6 m, string lights;
   stall signs BÁNH TRÁNG TRỘN, BÁNH MÌ CHẢO, KEM QUE, BÁNH BỘT LỌC, BÁNH XÈO and `StreetNames` food and drinks names.
   Buying is not in this wave (12.1 is Wave 9's).
8. **Shots and report.** The views naming street by day and at night in both density sets; draw calls; the perf gates.

## Stream landmarks: the places a resident points at (SV3, SV4, SV5.3, SV7.3; R5.4, R5.9, R5.13 to R5.15)

`Landmarks` builds once on attach, from the landmark keys; nothing ticks. Text is a `TextMesh` (the HUD font, 0.15 m
deep). Day geometry always visible; night glow as a separate overlay in `vice_neon`. Colliders are boxes or cylinders.

1. **The diamond gate at `vgp_gate` (SV7.3).** Two pylons 12 m either side of the Cầu Vồng 5 centreline (24 m span). Each:
   three curving golden legs #E0B43C, radius 0.35 m, splaying from a 3 m triangle at the ground to 0.8 m at 6 m; a gem
   cap 8 m across centred at 8.5 m (a 1.5 m pyramid top, a 0.8 m girdle, a 2.7 m inverted cone below), its triangles
   coloured per face from red #D7263D, orange #F28C28, magenta #E0389A, purple #7B3FBF, teal #2FB7B0, yellow #F6C945,
   with dark frames #2A2A30. A beam 24 x 1.6 x 1.0 m at girdle height, dark, with 14 multicoloured rhombus decals, and
   white letters "VINHOMES GRAND PARK" 1.1 m tall on top; a plain teal rhombus at the left (never a copy of the real
   logo). Lawn, croton and agave beds round the feet. Night: facets and rhombi emissive at the sign energy (SV had no
   night image). Clearance under the beam 7.7 m. Colliders: one cylinder per leg group.
2. **The VinMall front at `mall_entrance` (SV4).** A faceted canopy 24 x 8 m of dark triangular pyramids #3C3F44 at 6 m
   on four columns; "VinMall Grand Park" in white letters 2.4 m tall over it, emissive at night; an entrance plaza 40 x
   25 m of two-tone tiles; four 6 x 4 m poster banners in the ground band (food and sale posters drawn in code, parody
   names only).
3. **Golden Eagle at `golden_eagle` (SV5.3, R1.5).** A white column #F3F3F0, 13 m, 1.2 m across, on a 3 m plinth at the
   wing meeting point; a gold eagle #D4A537 with 5 m spread wings (two flat wing plates, a body, a head); 8 fountain jets
   (white translucent by day, gold emissive cones at night); "GOLDEN EAGLE" in gold letters 1.2 m tall at the south water
   edge, lit at night (a real place name); 100 date palms (`CityProps`) on a ring 8 to 40 m from the water edge, clear of
   roads and towers, warm uplights at night. The wing-shaped water is the map's own polygon.
4. **The Oasis (R5.14, SV3.1).** On the pool at `oasis_pool`: a 3 m white deck ring #F2EFE6, a slim white fountain tower
   10 m tall and 0.8 m across in the middle, two thatched umbrella kiosks (cones of 2.2 m radius, #B08A55), 12 palms. At
   `oasis_sign`: a low stone wall 6 x 1 x 1 m #D8C9B0 with gold letters "The Oasis" in a planted bed with palms.
5. **The VèoBus depot in `vinbus_depot` (SV3.1, R5.9).** Eight lime-green buses (the VèoBus model the traffic uses, read
   only) in 60-degree diagonal bays; a shelter 30 x 8 m with a green roof #4E9A3A on eight posts; a white office 12 x 8 x
   4 m; a 1.2 m hedge and a fence round the yard. Static; one box per bus.
6. **Lumière entrance (SV3.3).** At (3171, 126): a dark stone monolith 1.2 x 3 x 0.6 m #4A4A4A with metal letters
   "LUMIÈRE BOULEVARD", a barrier arm, a 3 x 3 x 3 m white guardhouse, a round hedge island with a palm.
7. **Rainbow Park waterfalls (R5.15; not seen by SV, from text only).** In Công viên Cầu Vồng (2954..3077, -79..9), on
   both sides of the pond: a stone wall 12 m long and 2.5 m high #8C8478 with a white water sheet; at night seven-colour
   emissive strips that cycle through a small shader on `TIME` (GPU only, no script tick); a 20 x 20 m plaza and 8 gym
   machines.
8. **Shots and report.** The views naming landmarks by day and at night; draw calls; the perf gates.

## Stream parks: the Light Park, the 36 ha park, the water park, the golf range (SV5.1, SV5.2, SV5.5; R5.5, R5.12, R5.18, R5.19)

`ParkLife` builds once on attach; the night colour work runs in shaders on `TIME`, never in a script tick.

1. **The super trees on `light_trees` (SV5.2).** Fifteen trees: three of 17 m on the big beds, the others 13 m and 9 m as
   the data says. A six-sided tapered lattice trunk 1.8 m across at the base and 0.6 m at the top; an inverted cone
   canopy of lattice, radius 4.5 m (5 m on the 17 m trees), 2 m deep. Day: white lattice #F3F3F0 (alpha-scissor lattice
   texture). Night overlay: LED pixels on trunk and canopy cycling cyan #34E0FF, magenta #FF3FB4, violet #8A5CFF, green
   #4CFF7A and white, a phase per tree; the planter kerb ring lit blue #2F7BFF. One collider cylinder per trunk.
2. **Around them.** 30 low globe bollards (0.8 m, warm white #FFE2B0) in pairs round the beds, 12 black post-top lamps
   4 m with white globes, 6 white classical statues on 1.2 m plinths along the edge (SV5.2), red bedding plants in
   curved beds; the lantern zone: 8 ordinary trees at the west edge with fairy-light dots at night (SV5.2, the 2020
   phase).
3. **The central lawn on `central_lawn` (SV5.1).** A 4 m grey path ring #B9B6AE round the lawn outline, 37 date palms on
   a ring 4 m outside it, four 20 m floodlight masts with a ring of 8 lamps at the top, a white and grey striped big-top
   tent (#F2F2F0 / #9DA1A6) 36 m across and 14 m tall south of the lawn and clear of D2A by 25 m, a striped carousel tent
   of 6 m radius beside it, a white teepee tent.
4. **The beach on `beach_line` (SV5.1, R5.12).** Confirm the line on `rs_park_air_day`; if it is wrong, say so and use
   the edge you can see. White sand #EDE3CC 25 m wide, 300 m long by default; coconut palms in two staggered rows behind
   it every 8 m; kayaks (six) pulled up on the sand. The `footbridge`, if the data found one: a timber deck #8B6A48 3.5 m
   wide, 0.8 m above the water, railings; else skip and report.
5. **VinWonders as a skyline (SV5.5, R5.18).** On the water-park pools: the 4 569 m2 pool at (4144, 90) as the dark-blue
   wave pool (#1F4E9A, an 80 x 60 m ellipse decal over it); five tube slides on 14 m grey towers in orange #F28C28,
   yellow #F6C945 and teal #2FB7B0 (swept tubes, radius 0.6 m); a six-lane rainbow-striped slide; a rainbow fan ride of
   10 m radius on a 12 m mast; a red ride line 120 m long on yellow posts every 8 m, 6 to 12 m up, along the east edge of
   the north island (place it on the aerial shot). No rides run; a box collider per tower.
6. **The golf range (R5.19).** On the area (3407..3539, -115..54): a two-tier bay shed 72 x 10 x 7 m with 36 bays on the
   west edge facing east; net poles 28 m every 30 m round the other three sides with sparse green netting #3E6B3E
   (alpha-scissor grid). One box collider for the shed.
7. **Look sets.** "cây đèn" A 1.6, B 2.4 (default), C 3.2 for the super-tree night energy (named line in `LookSwitch`).
8. **Shots and report.** The views naming parks by day and at night in the three sets; draw calls; the perf gates.

## Views (before and after the same places)

Step 0 writes these rows (`tp` and `pos` as `["abs", x, y, z]` unless said; `look` is the point looked at) and takes
the before shots; each stream reruns the group `rs` (or only the ids that name it, if `run.sh` filters by id).
Existing `w8-city` rows are reused by name. Every view is shot by day (`morning`); the ones marked N also at night.

| id | camera at (x, y, z) | looks at | N | groups |
|---|---|---|---|---|
| rs_gate | (2128, 1.7, 270) | (2180, 7, 258) | N | landmarks, roads, street |
| rs_gate_ride | bike, route 2180 m, facing forward | the gate from inside VGP | | landmarks, towers |
| rs_rainbow_ride | bike, route 1700 m | `["route", 1700, 60, 20, 40]` (the restored S2, S3 towers) | | data, towers, roads |
| rs_rainbow_air | (2450, 140, 650) | (2550, 40, 300) | N | data, towers |
| rs_origami | (3005, 1.7, -372) | (3033, 8, -405) (Ginza and Origami) | N | towers, street, roads |
| rs_origami_air | (2700, 150, -700) | (2950, 50, -400) | | data, towers |
| rs_beverly_up | (3942, 1.7, -288) (the SV1 pano) | (3935, 45, -335) | N | towers |
| rs_haidang | (3942, 1.7, -288) | (3890, 3, -260) (SV1 heading 240) | N | roads, street |
| rs_oasis | (3588, 1.7, -508) (the SV3.1 pano) | (3610, 35, -600) | | towers, landmarks |
| rs_depot | (3588, 1.7, -508) | (3615, 3, -470) | | landmarks |
| rs_masteri_up | (3416, 1.7, -193) | (3369, 60, -178) | | towers |
| rs_lumiere | (3171, 1.7, 126) | (3237, 30, 120) | | towers, landmarks |
| rs_mall | (3570, 1.7, -110) | (3570, 12, -150) | N | towers, landmarks |
| rs_rodeo | (3527, 1.7, -330) | (3555, 3, -430) | | roads, street, towers |
| rs_eagle | (3624, 6, -320) | (3620, 6, -385) | N | landmarks |
| rs_lightpark | (3700, 1.7, 140) | (3753, 8, 85) | N | parks |
| rs_lawn | (3800, 12, 0) | (3871, 4, 80) | | parks |
| rs_park_air | (3600, 160, 300) | (3950, 20, 100) | N | parks, street |
| rs_d2a | (3880, 1.7, 210) | (3780, 3, 222) | N | roads, street |
| rs_vinwonders_air | (3950, 120, -150) | (4150, 10, 60) | | parks |
| rs_golf | (3400, 1.7, -130) | (3475, 10, -14) | | parks |
| rs_nx_south | (2163, 1.7, 393) (the SV7 "565" pano) | (2160, 3, 300) | N | roads, street |
| rs_viaduct | (3008, 1.7, 14) (the SV9 pano) | (3100, 9, 45) | | roads |
| rs_d1 | bike, route 5330 m | forward | | roads |
| nx_day, nx_night, nx_shops_day, nx_shops_night, nx_traffic_day | (w8-city rows, Nguyễn Xiển north of the bridge) | | | street, roads |
| vin_air_day, be6_air_night, be6_day, vin_street_day, vin_pavement_day, vincom_night | (w8-city rows) | | | towers, roads |

For each pair the report says in one line what changed and whether it now matches the SV description of that spot
(the SV pano positions above are where the notes were written). Night views stay between 40 and 80 mean brightness (the
Wave 8 range, "night stays night").

## Perf limits

The gate is the same as every wave: under 3 ms per physics frame in `tests/test_mayhem_perf.gd` and
`tests/test_bike_perf.gd` with every node of this wave on, alone, on AC power, by each stream before its final report
and by the integrator after the last merge. Nothing of this wave runs a script per frame: everything is built once;
colour cycling is shader `TIME`; no node lookup or allocation in `_process`.

| Stream | Draw calls added (max, any of its views, against `rs-before`) | Build time added to free roam | New collision shapes | Other |
|---|---|---|---|---|
| data | +60 (17 towers x 3 surfaces, plus the office tower) | +120 ms | 18 tower trimeshes | road widths: the Màn 1 sim means within 0.3 fails of before |
| towers | +20 over data (materials, the crane MultiMesh) | +150 ms | 2 (crane masts) | new textures 12 skins at 512 x 768 + emission 256 x 256 |
| roads | +40 | +200 ms | the barrier chain (one body), no tree colliders | at most 1 400 broadleaf trees per region, 80 sign plates |
| street | +120 (the 14.6 cell meshes) | +250 ms | one box per cart and bike row, at most 80 | visibility 300 m on every cell |
| landmarks | +40 | +150 ms | at most 40 | 5 `TextMesh` texts |
| parks | +40 | +150 ms | at most 30 | visibility 900 m on the VinWonders and golf silhouettes, 400 m on small props |

Whole wave: free-roam start at most 1.0 s slower than `rs-before` (the report gives the `build_ms` metas and the
loading time); new textures at most 32 MB in memory; the `vincom_night` and `vin_street_day` views (about 6 500 draw
calls in Wave 8) at most +150.

## Defaults chosen for the owner's open questions

Each default is built so the owner can see it; each note says what changes if the owner answers otherwise.

1. **The 45-storey office tower** (R1.5: grade-A, "the tallest building in VGP", "next to The Manhattan"; SV10: not
   found). Default: a 40 x 32 m tower of 45 storeys (144 m, plus a 6 m crown) centred at (3560, 620), skin `office`,
   white with blue ribbon windows, the first free spot near the Manhattan addresses in the map (it is outside the map
   data's 900 m scope, so "free" only means free of mapped things). Note: if the owner points at the real lot, step 0's
   item 7 moves one rectangle; nothing else depends on it. If the owner says it is not built yet, delete the one record.
2. **The diamond gate.** Was open (R1.1, R5.17); settled by SV7.3: built, at Nguyễn Xiển x Cầu Vồng 5. Default: built at
   (2178, 255) across Cầu Vồng 5. Note: if the owner remembers it a few metres off, move `vgp_gate`; Màn 1 does not show
   it in this wave.
3. **The Opus One** (SV10: a construction site with a podium and cranes; R: 32 to 34 storeys). Default: the four towers at
   33 storeys with the top 8 as an open frame, safety mesh, two cranes and hoarding. Note: if the owner says they are
   finished, set `crown` to `flat` and `skin` to `masteri`-like white; one data line each.
4. **Beverly Solari tower count** (R: 13; OSM: BS7 to BS16, 8 mapped; SV: not counted). Default: the 8 mapped towers.
   Note: missing ones need footprints the extract does not have; not in this wave.
5. **Origami storeys** (R 20/26 vs 21-30; SV about 22-28). Default: 22 to 26 by id. Note: one formula in step 0.
6. **Light tree heights** (R up to 20 m; SV about 8-16 m). Default: 17, 13, 9 m. Note: one table.
7. **Night colours nobody has seen** (the gate, the mall facets, Lumière LED): built as described with (S) or (R) marks,
   behind the look sets where one exists; the owner's night ride decides.
8. **The beach line and the footbridge** are computed candidates; stream parks confirms them on the aerial shot and
   reports what it used.

## Process, for every stream

1. Write a plan at `docs/superpowers/plans/2026-11-19-rs-<stream>.md` with checkbox tasks, commit it, then one commit per
   task with explicit paths (never `.import` files except the new texture stubs the generators write; new `.gd.uid`
   files go with their scripts). A fresh agent must be able to resume from the plan.
2. After each task: `bash tools/gdtest.sh --check`, `tests/smoke_all_stages.gd`, and the tests that cover what you
   touched. Every task adds or extends a headless test; the ones above are named.
3. Anything near the BE6 or Rạch Hầm stages: keep 45 m clear (`NightRoads.cine_clear_points()`), and run
   `tests/test_cine_transition.gd`, `tests/test_story_framing.gd`, `tests/test_story_cines.gd`. Re-baking is not in this
   wave: if something must stand closer, leave it out and report it.
4. Visual work: before and after screenshots of the same views (the table above), looked at with your own eyes, written
   to `docs/shots/rs-<stream>/` in the MAIN checkout through `SHOTS_OUT`, never into git. Night work reports mean
   brightness.
5. New `class_name` scripts follow spec 2.7: no autoload names; images through `FPTUCampusBuilder.load_texture` or
   `GameFX.load_image_any`.
6. Keep each tool call under about 8 minutes; long batches in the background. One Godot at a time while other agents
   share the laptop; perf gates only alone and on AC power.
7. Final report, short: the commits, what changed per task, what was skipped and why, the tests and results, the
   screenshot pairs with one line each, the draw-call and build-time numbers against the limits, the named lines you
   touched, and what the owner should ride past by hand.

## Not in this wave

- The skyline ring, the canteen hall, thinner palms, canal scroll, the time-of-day cross-fade, SMAA (spec 14.11, Wave 11).
- The street layer outside VGP and Nguyễn Xiển (Nguyễn Văn Tăng, the corridor side streets, the campus roads) and the
  seated people (Wave 10 street), the crowd archetypes (14.7, Wave 10).
- BE6's podium, lobby, guard booth, playground and room (13.1, 13.2, Wave 10 home), and any re-bake of cinematic stages.
- Cầu Rạch Hầm's guardrail and painted kerbs (SV7.1): inside the 45 m of three baked stages; with a future re-bake.
- The gate and the other landmarks inside Màn 1's scenery (`RoadManager`); Màn 1 only gets the tower skins.
- Buying at the night market or the stalls (spec 12.1, Wave 9 shops); the GRP1 bus loop and bus traffic (12.3).
- Vinmec Grand Park (R1.5: groundbreaking 2023, not seen by SV), The Manhattan low-rise rows and the Broadway shophouses
  (outside the map's scope), the flower route along Kênh Hoa Giấy (R5.22, not confirmed), The Star and The Resort parks
  and the Beverly Hotel (not seen).
- Phước Thiện as a dual carriageway at VinWonders (SV5.5) and the at-grade Ring Road 3 carriageway (not in the map data).
- Vehicles, sky, rain (14.8 to 14.10, Wave 11).
