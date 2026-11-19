#!/usr/bin/env bash
# File: tools/shots/run.sh
# Launcher of the screenshot tool (tools/shots/shoot.gd). Usage, from Git Bash:
#   bash tools/shots/run.sh                 every shot of the table
#   bash tools/shots/run.sh world ui        only these groups
#   SHOTS=be6_tower_day,menu_main bash tools/shots/run.sh      only these ids
# Env: SHOTS_OUT (output folder, default docs/shots/<today> of this checkout), SHOTS_LOGS (log folder, default
# <out>/logs), SHOTS_SANDBOX (throwaway user folder, default <system temp>/shots_sandbox), SHOTS_RES (default 1600x900),
# SHOTS_QUALITY, SHOTS_STYLE, SHOTS_REDO=1 (retake images that already exist; otherwise only missing ones are taken),
# SHOTS_MAX_S (time limit of one Godot run, default 420), SHOTS_MAX_RUNS (default 12), GODOT (the binary, default "godot").
# What it does:
#   - sets APPDATA to the sandbox, so Godot's user:// is a throwaway folder: the owner's settings, saves and local music
#     are never read or written (shoot.gd refuses to run without it), and FPTU_SANDBOX_USER=1, which tells the game that
#     user:// is a sandbox: a windowed --script run only uses its user files with it (SaveFile.user_files_ok);
#   - writes Godot's output to <logs>/run_*.log (never piped through grep / head);
#   - runs Godot in short runs (SHOTS_MAX_S each, killed 60 s later if it hangs) until every selected shot is saved; a
#     shot that crashed, hung or timed out a run is skipped on the next run (its id is in <out>/.current) and listed in
#     <out>/failed.txt. Exit code 139 after the last image is the known crash on exit: judge by the files.
set -u
cd "$(dirname "$0")/../.." || exit 2
GODOT="${GODOT:-godot}"
RES="${SHOTS_RES:-1600x900}"
OUT="${SHOTS_OUT:-$(pwd)/docs/shots/$(date +%Y-%m-%d)}"
SANDBOX="${SHOTS_SANDBOX:-${TMPDIR:-${TEMP:-/tmp}}/shots_sandbox}"
MAX_S="${SHOTS_MAX_S:-420}"
MAX_RUNS="${SHOTS_MAX_RUNS:-12}"
LOGS="${SHOTS_LOGS:-$OUT/logs}"
mkdir -p "$OUT" "$LOGS" "$SANDBOX" || exit 2
case "$SANDBOX" in *shots_sandbox*) ;; *) echo "SHOTS_SANDBOX must contain 'shots_sandbox'"; exit 2 ;; esac
if command -v cygpath >/dev/null 2>&1; then
	SANDBOX_W="$(cygpath -w "$SANDBOX")"; OUT_W="$(cygpath -m "$OUT")"
else
	SANDBOX_W="$SANDBOX"; OUT_W="$OUT"
fi
GROUPS_CSV="$(IFS=,; echo "$*")"
SKIP="$OUT/.skip"
: > "$SKIP"
run=0
redo="${SHOTS_REDO:-0}"
while [ "$run" -lt "$MAX_RUNS" ]; do
	run=$((run + 1))
	log="$LOGS/run_$(date +%H%M%S)_$run.log"
	rm -f "$OUT/.current"
	APPDATA="$SANDBOX_W" FPTU_SANDBOX_USER=1 SHOTS_OUT="$OUT_W" SHOTS_GROUP="$GROUPS_CSV" SHOTS_SKIP="$(paste -sd, "$SKIP")" \
		SHOTS_MAX_S="$MAX_S" SHOTS_RESUME=1 SHOTS_REDO="$redo" \
		timeout -k 10 "$((MAX_S + 60))" "$GODOT" --path . --resolution "$RES" --script tools/shots/shoot.gd > "$log" 2>&1
	code=$?
	echo "run $run: exit $code, log $log"
	redo=0   # a re-run after a crash only takes what is still missing
	if [ -f "$OUT/.current" ]; then
		bad="$(cat "$OUT/.current")"
		if grep -q "SHOTS TIMEOUT" "$log"; then
			echo "  time limit reached at '$bad': continuing from it in a new run"
			# a shot that hits the limit twice in a row is skipped
			if [ "${last_bad:-}" = "$bad" ]; then echo "$bad" >> "$SKIP"; echo "$bad" >> "$OUT/failed.txt"; fi
		else
			echo "  shot '$bad' crashed or hung the run: skipped"
			echo "$bad" >> "$SKIP"; echo "$bad" >> "$OUT/failed.txt"
		fi
		last_bad="$bad"
		continue
	fi
	break
done
rm -f "$SKIP" "$OUT/.current"
tail -n 2 "$log"
