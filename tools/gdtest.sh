#!/usr/bin/env bash
# File: tools/gdtest.sh
# Runs ONE Godot command of this project inside a throwaway user folder.
#   bash tools/gdtest.sh tests/test_x.gd [LOGFILE]     one headless script (a test, a sim, the smoke test)
#   bash tools/gdtest.sh --check [LOGFILE]             godot --headless --quit --check-only
#   bash tools/gdtest.sh --import [LOGFILE]            godot --headless --import (a fresh worktree, a new class_name)
#   GDTEST_WINDOW=1 GDTEST_KEEP=1 bash tools/gdtest.sh tests/preview_x.gd     a windowed script (the old previews)
# Why: Godot's user:// is %APPDATA%/Godot/app_userdata/<project>. A run with the plain `godot ...` command shares that
# folder with the owner's game: it can read the owner's settings, leave files there, and its engine log rotates the
# owner's own crash logs out of user://logs (only five are kept). This launcher points APPDATA at a per-run sandbox, so
# user:// is empty at the start (default settings, no save, no music) and nothing of the run reaches the owner's folder.
# What it does:
#   - sandbox: <system temp>/fptu_test_user/<pid>, removed at the end (GDTEST_KEEP=1 keeps it and prints where it is);
#   - sets FPTU_SANDBOX_USER=1: the game only uses its user files (settings.cfg, the saves, progress.cfg, the chapter
#     files) in a windowed --script run when this is set (SaveFile.user_files_ok); headless it never uses them at all;
#   - Godot's output goes to LOGFILE (default <system temp>/fptu_test_logs/<name>.log), never through a pipe;
#   - prints one summary line: the name, the exit code ("0(139)" = the known crash on exit after a pass), the last
#     SUCCESS / FAIL / ALL SCENES OK line, the count of ERROR lines, and LEFTOVER when the script left files of its own in
#     user:// (a test must clean up what it creates; engine folders such as logs and shader_cache do not count).
# Exit code: 0 on a pass, 1 otherwise. A script passes with SUCCESS (the smoke test: ALL SCENES OK) in its log; --check
# and --import pass with exit code 0 and no ERROR line. Env: GODOT (the binary, default "godot").
set -u
cd "$(dirname "$0")/.." || exit 2
what="${1:?usage: bash tools/gdtest.sh tests/test_x.gd | --check | --import  [LOGFILE]}"
case "$what" in
	--check) name="check"; args=(--headless --quit --check-only --path .) ;;
	--import) name="import"; args=(--headless --import --path .) ;;
	*) name="$(basename "$what" .gd)"
		if [ "${GDTEST_WINDOW:-0}" = "1" ]; then args=(--path . --script "$what"); else args=(--headless --path . --script "$what"); fi ;;
esac
tmp="${TMPDIR:-${TEMP:-/tmp}}"
log="${2:-$tmp/fptu_test_logs/$name.log}"
mkdir -p "$(dirname "$log")"
sandbox="$tmp/fptu_test_user/$$"
mkdir -p "$sandbox" || exit 2
if command -v cygpath >/dev/null 2>&1; then sandbox_w="$(cygpath -w "$sandbox")"; else sandbox_w="$sandbox"; fi

# in a subshell: bash's own "Segmentation fault" line for the known crash on exit lands in the log, not on the terminal
( APPDATA="$sandbox_w" XDG_DATA_HOME="$sandbox_w" FPTU_SANDBOX_USER=1 "${GODOT:-godot}" "${args[@]}"; exit $? ) > "$log" 2>&1
rc=$?

errors="$(grep -c 'SCRIPT ERROR\|^ERROR:' "$log")"
pass=1
case "$what" in
	--check|--import) [ "$rc" -eq 0 ] && [ "$errors" -eq 0 ] && pass=0 ;;
	*) if [ "$name" = "smoke_all_stages" ]; then ok_re="ALL SCENES OK"; else ok_re="SUCCESS"; fi
		grep -q "$ok_re" "$log" && pass=0 ;;
esac
shown="$rc"
[ "$rc" -eq 139 ] && [ "$pass" -eq 0 ] && shown="0(139)"
# what the run itself left in user:// (the engine's own folders are not the test's)
left="$(cd "$sandbox" 2>/dev/null && find . -mindepth 4 \( -type f -o -type d \) 2>/dev/null \
	| grep -v -E '/(logs|shader_cache|vulkan|objectdb_snapshots)(/|$)' | sed -E 's|^\./Godot/app_userdata/[^/]+/||' | head -20 | paste -sd' ' -)"
if [ "${GDTEST_KEEP:-0}" = "1" ]; then echo "sandbox kept: $sandbox"; else rm -rf "$sandbox"; fi
line="$name exit=$shown errors=$errors :: $(grep -E 'SUCCESS|FAIL|ALL SCENES OK' "$log" | tail -1 | cut -c1-140)"
[ -n "$left" ] && [ "${GDTEST_KEEP:-0}" != "1" ] && [ "$what" != "--import" ] && line="$line :: LEFTOVER in user://: $left"
echo "$line"
exit $pass
