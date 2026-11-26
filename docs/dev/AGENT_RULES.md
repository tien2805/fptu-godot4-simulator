# Rules for agents working on this project

These rules are binding for every agent (builder or reviewer). They live in the repo because the session scratchpad is a
temp folder and gets wiped after about a week: never keep rules, backups or anything you need later only in a scratchpad.

## The owner's rules
- Reply to the owner in Vietnamese. Code, comments, commit messages and docs for developers are in English; the game's
  text and the owner-facing docs (`docs/HUONG_DAN_CHOI.md`, `docs/PLAYTEST_FORM.md`, `docs/NHAC_CAN_TAI.md`) are in
  Vietnamese.
- Push, tag or release only with the owner's explicit permission. The repo is local.
- Download nothing without permission. Never download copyrighted music; the owner downloads their own tracks.
- Never enter passwords or credentials.
- Never permanently delete the owner's files without a confirmed list. Back up before overwriting an owner file, and keep
  the backup in a durable, git-ignored place that Godot does not import (`.claude/backup/<date>/` in the repo), not in a
  temp folder.
- No AI-generated images. Textures are drawn by code (Pillow or GDScript). The only exception is the optional AI video
  clips the owner generates themselves.
- Never use a real person's likeness, name or voice. No real brand assets.
- No code-synthesized music: every music slot plays a real track from `user://music`, and a missing slot is silent.
  Synthesized sound effects are fine (the "loa kẹo kéo" bolero is an approved exception).
- The owner's audio and media stay local in `user://`. Never commit them, and never commit `assets/local/`.
- No emoji or decorative symbols in UI text. Write "..." not "…".
- No gore. "Giảm hù dọa" must soften every scare.
- Do not touch the owner's uncommitted edits (for example in `docs/NHAC_CAN_TAI.md`).
- Screenshots: allowed since 2026-11-17 (the owner said "bạn có thể chụp ảnh trong game được"). Use `tools/shots/` and
  write images under `docs/shots/` (git-ignored). Before that date the rule was no renders at all.
- The owner has little time and tests the game themselves at the end. Do not gate work on a mid-way playtest.

## Git
- Never stage `.import` files. Never `git add -A` or `git add .`: commit with explicit paths.
- Commit new `.gd.uid` files with their scripts; never edit or delete a `.uid` file, and move it with its script.
- Do not stage `docs/cinematics/*.txt` files that differ only in line endings.
- End commit messages with the attribution trailer the session gives (currently
  `Co-Authored-By: Claude Fable 5.2 <noreply@anthropic.com>`).
- Work in a worktree under `.claude/worktrees/<name>` on its own branch. Remove the worktree once its branch is merged.
- Merge into main with `git merge --no-ff`, then re-import, run the check, the smoke test and the touched tests.
- Do not work around a permission denial, and do not do an action for another agent that was denied it.

## Running Godot
- The engine is `godot` (4.7.2). A fresh worktree, a merge or a new `class_name` needs
  `bash tools/gdtest.sh --import` first.
- Check: `bash tools/gdtest.sh --check`. Smoke: `bash tools/gdtest.sh tests/smoke_all_stages.gd`. Every Godot run of an
  agent goes through `tools/gdtest.sh` (or `tools/shots/run.sh`): a bare `godot ...` in the project writes its engine log
  into the owner's `user://logs` and rotates the owner's own logs away.
- Never pipe Godot output into `grep` or `head`: write it to a log file, then read the file. Grep the log for both
  `ERROR:` and `SCRIPT ERROR`.
- Exit code 139 after `SUCCESS` is a known crash on exit, not a failure.
- The fake `.ogv` "has no video stream" error in the video tests is expected.
- Run a test with `bash tools/gdtest.sh tests/test_x.gd [logfile]`, not with a bare `godot --headless --script`: the
  launcher gives the run a throwaway `user://` (so the owner's settings, saves, music and the crash logs in `user://logs`
  are never read, written or rotated away), writes the log file and prints one summary line with the exit code, the error
  count and any file the test left behind (`LEFTOVER`).
- Tests use per-process temporary paths (`tests/support/tmp_user.gd` gives a folder outside `user://`). Never touch the
  owner's real save, settings or music from a test or a tool, and clean up what a test creates on every exit path.
  The game's own files at their real paths (`settings.cfg`, the saves, `progress.cfg`, the chapter files) are only read
  or written by the game itself and by a windowed `--script` run that a launcher sandboxed (`FPTU_SANDBOX_USER=1`, set by
  `tools/gdtest.sh` and `tools/shots/run.sh`): never headless, never by a `--script` started by hand
  (`SaveFile.user_files_ok()`). Point `GameFX.settings_path`, `StoryDirector.save_path` and the `StoryChapters` paths at
  temp files to test them. Headless, `SaveFile` also keeps no `.bak` beside a temp save (`SaveFile.headless_full = true`
  to test that). A windowed script (the old `tests/preview_*.gd`): `GDTEST_WINDOW=1 GDTEST_KEEP=1 bash tools/gdtest.sh
  tests/preview_x.gd`.
- Run tests one at a time when another agent is also running Godot. Flaky tests and the re-run rule are in
  `docs/qa/FLAKY_TESTS.md`; `tools/rerun_failed.sh` re-runs failures alone.
- Run `tests/test_*.gd` plain, never under `--fixed-fps` (the integrator's `.claude/tools/godot_args.sh`, or a `GODOT=`
  that points at it): headless frames then run faster than real time and every wall-clock wait in a test breaks (19
  false failures on 2026-11-26). That wrapper is for the sims (`tests/sim_*.gd`) only.
- Perf gates (`tests/test_*_perf.gd`, under 3 ms per physics frame) count only when run alone, on AC power, with no other
  Godot process. Check the power state with
  `powershell -NoProfile -Command "(Get-CimInstance -Namespace root/wmi -ClassName BatteryStatus).PowerOnline"`.
- Full regression: `bash tools/regress.sh <worktree> <logdir>` (about 40 minutes). For text, rename or small tweaks, run
  only the check, the smoke test and the affected tests.
- Keep any single tool call under about 8 minutes: run long batches in the background and wait for them. A watchdog
  stops agents that show no progress for 10 minutes.
- Kill a Godot process you started if it hangs.

## Godot code rules
- Check `docs/engine-reference/godot/deprecated-apis.md` and the 4.5-4.7 rows of `breaking-changes.md` before using an API
  that changed in 4.4-4.7. Verified on 4.7.2:
  - a typed override must return on every path;
  - an engine packed property must be copied, modified and reassigned (`line.points[i] = v` is silently lost).
- The game runs GodotPhysics3D, not Jolt (no `physics/3d/physics_engine` is set).
- No careless hand edits to `.tscn`: never invent a `uid://`, reuse an id, copy `unique_id=` or change `format=`.
- Search GDScript with a `*.gd` glob, never `type: gdscript` (ripgrep has no such type and returns nothing).
- After every `await`, check `is_instance_valid` on `self` and on any held nodes: cinematics and stage changes free nodes
  mid-coroutine.
- Use `CONNECT_ONE_SHOT` for one-time signals, and disconnect listeners when they are freed.
- No `get_node`, `$`, `find_child` or allocation inside `_process` / `_physics_process`: cache references, and turn off
  processing on idle nodes.
- Load images and sounds at run time through `GameFX.load_image_any` / `GameFX.load_wav` (raw `FileAccess`), because
  `ProjectSettings.globalize_path("res://")` breaks inside an exported PCK.
- Scripts referenced by `class_name` from a `--script` test compile before the autoloads: do not use the `GameFX`
  identifier inside the builders (`CharacterBuilder`, `PropBuilder`, `FPTUCampusBuilder`).
- Save files (`ConfigFile`) are written with `SaveFile.write` and read with `SaveFile.read` (temp file and rename, a
  checksum line, the previous good file as `.bak`, a damaged file kept aside): never a bare `cfg.save(path)` on a file
  the player would miss.
- A new player setting goes in `GameFX.OPTIONS` (saved and loaded for you, `set_option` / `get_option`) and gets its row
  in `scripts/settings/SettingsPanel.gd`; a value that gameplay code reads on every frame or input event lives in the
  static `UserPrefs`. Camera shake and full-screen flashes multiply by `UserPrefs.shake` / `UserPrefs.flash`; mouse
  look by `UserPrefs.mouse_sens` and `UserPrefs.pitch_sens()`.
- Heavy work that can stall a frame: call `PerfOverlay.mark("what is loading")` first, so the hitch log names it.

## Design rules
- Every new mission meets the quality bar in section 2 of
  `docs/superpowers/specs/2026-10-29-quality-overhaul-and-phase-d-plan.md`.
- Tune difficulty with the sloppy bot, never the perfect one. The target is 1-3 fails per mission on Thường.
- Readability first: the player must always see where to go and where the enemies are (GPS line, edge arrows, markers).
- HUD: no fixed pixel positions. A HUD piece claims a slot with `HudSlots.claim` (`scripts/ui/HudSlots.gd`, the one owner
  of HUD positions; a mission or side activity calls `HudSlots.hold` so the free-roam layer goes quiet; a modal card calls
  `HudSlots.curtain`). `tests/test_hud_overlap.gd` fails on any visible HUD unit that covers another, claimed or not.
- Every cinematic stays skippable and keeps each subject's head and torso inside the 8 % safe area; the fight
  cinematics pass the strict shot check in `tests/support/cine_frame.gd`.

## Reports
Keep the final report short: the commits, what changed, the tests run with results (plus perf numbers and the power
state when perf gates ran), and known gaps. State plainly what was not verified.
