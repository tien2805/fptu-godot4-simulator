#!/usr/bin/env bash
# Full regression: import, check, every tests/test_*.gd one at a time, then the smoke test.
# usage: bash tools/regress.sh WORKTREE LOGDIR
# Each test writes LOGDIR/<test>.log; the summary goes to stdout (redirect it to a file).
# Exit 139 after SUCCESS is the known crash on exit and is reported as "0(139)".
# Failures in a busy run may be flakes: see docs/qa/FLAKY_TESTS.md and tools/rerun_failed.sh.
cd "$1" || exit 2
L="$2"; mkdir -p "$L"
godot --headless --import --path . > "$L/import.log" 2>&1; echo "import exit=$?"
godot --headless --quit --check-only --path . > "$L/check.log" 2>&1; echo "check exit=$? errors=$(grep -c ERROR "$L/check.log")"
for t in $(ls tests/test_*.gd | xargs -n1 basename | sed 's/\.gd$//'); do
  godot --headless --path . --script tests/$t.gd > "$L/$t.log" 2>&1; rc=$?
  if [ $rc -eq 139 ] && grep -q SUCCESS "$L/$t.log"; then rc="0(139)"; fi
  echo "$t exit=$rc :: $(grep -E 'SUCCESS|FAIL' "$L/$t.log" | tail -1 | cut -c1-140)"
done
godot --headless --path . --script tests/smoke_all_stages.gd > "$L/smoke.log" 2>&1
echo "smoke exit=$? errors=$(grep -c 'SCRIPT ERROR\|^ERROR:' "$L/smoke.log")"
echo DONE
