#!/usr/bin/env bash
# ATTEMPT-ONLY wrapper (slice 65 iteration): runs just the new bounded leg and
# its inversion against the workflow-exported game. The real wrapper (the full
# bounded-leg list) is restored before the acceptance run.
set -uo pipefail
exec 1>&2

fail() { echo "FAIL: $*"; exit 1; }

echo "== attempt leg 1/2: configurator-modes (main, slice 65) =="
bash tools/e2e-configurator-modes.sh || fail "e2e-configurator-modes.sh failed"
echo "== attempt leg 2/2: configurator-modes inverted SELFTEST=fluid-mode (must fail) =="
if SELFTEST=fluid-mode bash tools/e2e-configurator-modes.sh > /tmp/opencode/configurator-modes-selftest.log 2>&1; then
    cat /tmp/opencode/configurator-modes-selftest.log
    fail "SELFTEST=fluid-mode run PASSED - the inverted assertion did not fail"
fi
grep -E "^FAIL:" /tmp/opencode/configurator-modes-selftest.log || true
echo "  inverted configurator-modes leg failed as required"
echo "PASS: attempt wrapper green (configurator-modes main + inverted only)"
