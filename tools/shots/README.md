# tools/shots: in-game screenshots

Takes real in-game screenshots for visual review: the open world, people and vehicles, the UI, the study stages, story
missions in play, cinematic frames, and quality / art-style comparisons. It loads the real scenes and drives them the way
the tests and the old `tests/preview_*.gd` scripts do, lets each picture settle, and saves a PNG at the window size.

## Run

From Git Bash, in the repository (or worktree) root:

```bash
bash tools/shots/run.sh                    # every shot of the table (about 145 images, 20-30 minutes)
bash tools/shots/run.sh world people       # only these groups: world travel people ui stage story cine compare (scout = scouting views)
SHOTS=be6_tower_day,menu_main SHOTS_REDO=1 bash tools/shots/run.sh    # retake these ids
python tools/shots/contact.py <out> --prefix world_ --sheets <folder>   # sanity numbers + contact sheets (Pillow)
python tools/shots/manifest.py <out>       # <out>/manifest.md from <out>/shots.jsonl (+ optional <out>/notes.json)
```

Environment variables of `run.sh`:

| Variable | Default | Meaning |
|---|---|---|
| `SHOTS_OUT` | `docs/shots/<today>` of this checkout | output folder (`docs/shots/` is git-ignored) |
| `SHOTS` | all | comma-separated shot ids |
| `SHOTS_REDO` | 0 | 1 = retake images that already exist (otherwise a run only takes what is missing) |
| `SHOTS_RES` | `1600x900` | window size = image size |
| `SHOTS_ASPECT` | project setting (`keep`) | `expand` = the "expand" stretch aspect for this run (with `SHOTS_RES=1920x1200` the HUD is laid out on 1280x800 design pixels, no bars) |
| `SHOTS_QUALITY` / `SHOTS_STYLE` | `2` / `vice` | `GameFX.visual_quality` and art style for shots that do not set their own |
| `SHOTS_ASPECT` | the game's default | `expand` or `keep`: the stretch aspect (the "Lấp đầy màn hình" setting), to check layouts at 16:10 with `SHOTS_RES=1920x1200` |
| `SHOTS_SCALE` | the game's default (1.0) | 0.5 to 1.0: the 3D render scale (the "Độ phân giải 3D" setting) |
| `SHOTS_MAX_S` | 420 | time limit of one Godot run; the launcher starts another run for what is left |
| `SHOTS_SANDBOX` | `<temp>/shots_sandbox` | throwaway user folder (must contain `shots_sandbox`) |
| `SHOTS_LOGS` | `<out>/logs` | where Godot's output goes (`run_*.log`) |
| `GODOT` | `godot` | the Godot 4.7 binary |

Direct run (what the launcher does), if you need it:

```bash
APPDATA=<a folder whose path contains shots_sandbox> SHOTS_OUT=<dir> SHOTS_GROUP=ui \
  godot --path . --resolution 1600x900 --script tools/shots/shoot.gd > shots.log 2>&1
```

It needs a real window (never `--headless`: the headless renderer draws nothing). Exit code 139 after `SHOTS DONE` is the
known crash on exit; judge by the files. A fresh worktree needs `godot --headless --import --path .` once first.

## Safety

- `shoot.gd` refuses to start unless `user://` is a throwaway folder: `run.sh` points `APPDATA` at the sandbox, so the
  owner's `settings.cfg`, `progress.cfg`, story saves, chapter unlocks and local music are neither read nor written.
- On top of that the save paths of `GameFX`, `StoryDirector` and `StoryChapters` are per-process temp files, as in the tests.
- The quality tier and the art style are set in memory only (`GameFX.save_settings` is never called). Audio is muted.
- Each Godot run is short and is killed if it hangs; a shot that crashes or hangs a run is skipped and listed in
  `<out>/failed.txt`.

## Files

| File | What |
|---|---|
| `shot_table.gd` | the data table: one row per image (id, group, scene, story beat, steps, camera, time of day, HUD, description). Its header explains every key. Add shots here. |
| `shoot.gd` | the runner (a `SceneTree` script): sandbox check, sessions, settle, capture, `shots.jsonl` |
| `shot_ops.gd` | the staging library: opening a scene in a known state (free roam, story beat, lair, stage, menu), the `op_<name>` steps a row can use, camera placement, hiding the HUD |
| `run.sh` | the launcher: sandbox, log files, time limit, re-runs |
| `contact.py` | per-image sanity numbers (mean brightness, deviation, share of black) and contact sheets |
| `manifest.py` | writes `manifest.md` |

## How a shot is staged

- **Session** (`scene`): `roam` = `FreeRoam.tscn` in free play; `story` = `FreeRoam.tscn` with `StoryDirector` at `beat`
  (`new_story`, the day, `_enter(beat)`, as the story tests do; `history: true` enters every earlier beat first so the
  phone and the chapter list are filled); `lair` = the beat's lair scene (`StoryBasement` / `StoryCanal` / `StoryTower`)
  with the story context the director would set; `horror` = the Night Building; `stage` = a study stage scene (with `beat`:
  launched by the story); `menu` / `file` = a scene by `path` (`save_beat` first writes a story save and the chapter
  unlocks into the run's temp files). Consecutive rows with the same session reuse the loaded scene.
- **Steps** (`steps`, then the camera, then `late`; `after` runs after the capture): `marker` ([E] at a story marker),
  `until` (run until a mission / beat / cinematic, finishing cinematics and the 3 a.m. call on the way), `run` (frames
  of live play), `cine` / `cine_to` / `cine_finish` (a cinematic played in real time up to a time, a percentage or a hit
  name of its clock, then held: stepping it there in one go would leave the impact FX of every earlier hit in frame), `call` / `set` / `keep` (a method or property by path), `press` / `walk` (input), `cam_ped` / `cam_vehicle` /
  `officer` / `cast` (people close-ups), `heat` / `bust` (wanted), `route_put` (Stage 1 route), `rank_card`, `call_to`.
- **Camera** (`cam`): `player` and `bike` are the game's own cameras; `game` keeps whatever camera the game has current
  (missions, stages, cinematics); `free` is the tool's camera at `pos` looking at `look`.
- **Places**: points are world `Vector3`, `["campus", u, y, v]`, `["route", metres, right, up, forward]`, `["lvl", x, y, z]`
  (local to the yard / lair level) or `["<place>", right, up, forward]`; `SHOTS_GROUP=scout` prints the named places.
- **HUD**: `hud: true` leaves every layer as the player sees it; otherwise every `CanvasLayer` outside `GameFX` is hidden
  right before each draw.
- **Settle**: 150 frames for the first shot after a scene load, 80 after that, or the row's `settle`.
