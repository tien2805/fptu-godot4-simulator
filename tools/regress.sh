#!/usr/bin/env bash
# Full regression: import, check, every tests/test_*.gd one at a time, then the smoke test.
# usage: bash tools/regress.sh WORKTREE LOGDIR
# Each test writes LOGDIR/<test>.log; the summary goes to stdout (redirect it to a file).
# Every test runs through tools/gdtest.sh: a throwaway user folder per test, so the owner's settings, saves, music and
# crash logs (user://logs) are neither read nor touched, and a test that leaves files behind is reported ("LEFTOVER").
# Exit 139 after SUCCESS is the known crash on exit and is reported as "0(139)".
# Failures in a busy run may be flakes: see docs/qa/FLAKY_TESTS.md and tools/rerun_failed.sh.
cd "$1" || exit 2
L="$2"; mkdir -p "$L"
godot --headless --import --path . > "$L/import.log" 2>&1; echo "import exit=$?"
godot --headless --quit --check-only --path . > "$L/check.log" 2>&1; echo "check exit=$? errors=$(grep -c ERROR "$L/check.log")"
for t in $(ls tests/test_*.gd | xargs -n1 basename | sed 's/\.gd$//'); do
  bash tools/gdtest.sh tests/$t.gd "$L/$t.log"
done
bash tools/gdtest.sh tests/smoke_all_stages.gd "$L/smoke.log"
echo DONE
