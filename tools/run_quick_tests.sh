#!/usr/bin/env bash
# Runs the quick headless tests (each well under a minute or two) one after
# another and fails if any test exits non-zero or prints FAIL / SCRIPT ERROR.
# CI runs this on every push and pull request (.github/workflows/tests.yml).
#
#   GODOT=/path/to/godot tools/run_quick_tests.sh            # all quick tests
#   GODOT=/path/to/godot tools/run_quick_tests.sh keytest    # just some
#
# Run "$GODOT --headless --path . --import" once on a fresh clone first.
# Slow, flaky and xvfb-only tests are left out; see docs/DEVELOPMENT.md.
set -u
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
TESTS=(${@:-adapttest airtest behaviourpagetest broodtest cannibaltest cloudinatest clutchtest combatsfxtest covertest crinoidtest difficultytest displaytest eyelesstest filtertest fintest frondtest gauntlettest griptest herdtest inktest itemtest jettest keytest latchtest lineagetest lysosometest molttest musictest pausetest raketest rushtest scartest scenerytest shelltest silktest sketchtest spitwindtest swarmtest territorytest tracetest walltest wavetest windtest worldtest wormtest yourfossiltest })
LOGS="${TEST_LOGS:-build/test-logs}"
mkdir -p "$LOGS"
failed=()
for t in "${TESTS[@]}"; do
	start=$(date +%s)
	timeout 300 "$GODOT" --headless --path . -s "res://tools/$t.gd" > "$LOGS/$t.log" 2>&1
	rc=$?
	secs=$(( $(date +%s) - start ))
	if [ $rc -ne 0 ] || grep -q -E "FAIL|SCRIPT ERROR" "$LOGS/$t.log"; then
		echo "FAILED  $t (exit $rc, ${secs}s)"
		grep -E "FAIL|SCRIPT ERROR" "$LOGS/$t.log" | head -20 | sed 's/^/    /'
		failed+=("$t")
	else
		echo "ok      $t (${secs}s)"
	fi
done
echo
if [ ${#failed[@]} -gt 0 ]; then
	echo "${#failed[@]} of ${#TESTS[@]} tests failed: ${failed[*]}"
	echo "Logs are in $LOGS/."
	exit 1
fi
echo "All ${#TESTS[@]} tests passed."
