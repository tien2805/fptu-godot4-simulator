#!/usr/bin/env bash
# File: tools/gdtest.sh
# Runs ONE headless Godot script (a test, a sim, the smoke test) inside a throwaway user folder.
#   usage: bash tools/gdtest.sh tests/test_x.gd [LOGFILE]
# Why: Godot's user:// is %APPDATA%/Godot/app_userdata/<project>. A test run with the plain `godot --headless --script`
# command shares that folder with the owner's game: it reads the owner's settings, can leave test_* files there, and its
# engine log rotates the owner's own crash logs out of user://logs (only five are kept). This launcher points APPDATA at
# a per-run sandbox, so user:// is empty at the start (default settings, no save, no music) and nothing of the run
# reaches the owner's folder.
# What it does:
#   - sandbox: <system temp>/fptu_test_user/<pid>, removed at the end (set GDTEST_KEEP=1 to keep it);
#   - Godot's output goes to LOGFILE (default <system temp>/fptu_test_logs/<script name>.log), never through a pipe;
#   - prints one summary line: the script, the exit code ("0(139)" = the known crash on exit after a pass), the last
#     SUCCESS / FAIL / ALL SCENES OK line, the count of ERROR lines, and LEFTOVER when the script left files of its own in
#     user:// (a test must clean up what it creates; engine folders such as logs and shader_cache do not count).
# Exit code: 0 on a pass (SUCCESS / ALL SCENES OK in the log), 1 otherwise. Env: GODOT (the binary, default "godot").
set -u
cd "$(dirname "$0")/.." || exit 2
script="${1:?usage: bash tools/gdtest.sh tests/test_x.gd [LOGFILE]}"
name="$(basename "$script" .gd)"
tmp="${TMPDIR:-${TEMP:-/tmp}}"
log="${2:-$tmp/fptu_test_logs/$name.log}"
mkdir -p "$(dirname "$log")"
sandbox="$tmp/fptu_test_user/$$"
mkdir -p "$sandbox" || exit 2
if command -v cygpath >/dev/null 2>&1; then sandbox_w="$(cygpath -w "$sandbox")"; else sandbox_w="$sandbox"; fi

# in a subshell: bash's own "Segmentation fault" line for the known crash on exit lands in the log, not on the terminal
( APPDATA="$sandbox_w" XDG_DATA_HOME="$sandbox_w" "${GODOT:-godot}" --headless --path . --script "$script"; exit $? ) > "$log" 2>&1
rc=$?

if [ "$name" = "smoke_all_stages" ]; then ok_re="ALL SCENES OK"; else ok_re="SUCCESS"; fi
pass=1
grep -q "$ok_re" "$log" && pass=0
shown="$rc"
[ "$rc" -eq 139 ] && [ "$pass" -eq 0 ] && shown="0(139)"
errors="$(grep -c 'SCRIPT ERROR\|^ERROR:' "$log")"
# what the script itself left in user:// (the engine's own folders are not the test's)
left="$(cd "$sandbox" 2>/dev/null && find . -mindepth 4 \( -type f -o -type d \) 2>/dev/null \
	| grep -v -E '/(logs|shader_cache|vulkan|objectdb_snapshots)(/|$)' | sed -E 's|^\./Godot/app_userdata/[^/]+/||' | head -20 | paste -sd' ' -)"
[ "${GDTEST_KEEP:-0}" = "1" ] || rm -rf "$sandbox"
line="$name exit=$shown errors=$errors :: $(grep -E 'SUCCESS|FAIL|ALL SCENES OK' "$log" | tail -1 | cut -c1-140)"
[ -n "$left" ] && line="$line :: LEFTOVER in user://: $left"
echo "$line"
exit $pass
