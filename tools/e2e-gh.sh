#!/usr/bin/env bash
# Hosted-pipeline e2e entry (slices 43-49): the bounded legs —
# side-config, its inverted SELFTEST, side-ext (slice 44) + its
# inverted SELFTEST, redstone (slice 45) + its inverted SELFTEST,
# redstone-ext (slice 46) + its inverted SELFTEST,
# gasfactories (slice 47) + its inverted SELFTEST,
# dissolution (slice 48) + its inverted SELFTEST,
# oxidizer (slice 49) + its inverted SELFTEST,
# infuserred (slice 50) + its inverted SELFTEST,
# separatorred (slice 51) + its inverted SELFTEST,
# condred (slice 52) + its inverted SELFTEST,
# metalred (slice 53) + its inverted SELFTEST,
# minerred (slice 54) + its inverted SELFTEST,
# the Digital Miner leg and the fluid-upgrades leg — run
# sequentially against the workflow-exported game (GAME/CTL/SOCK/
# E2E_TMP/RES env from the template's export step). Each inverted
# leg must fail; this wrapper exits non-zero unless it does.
set -uo pipefail
exec 1>&2

fail() { echo "FAIL: $*"; exit 1; }

echo "== GH leg 1/20: side-config (main) =="
bash tools/e2e-sideconfig.sh || fail "e2e-sideconfig.sh failed"
echo "== GH leg 2/20: side-config inverted SELFTEST (must fail) =="
if SELFTEST=side-config bash tools/e2e-sideconfig.sh > /tmp/opencode/sideconfig-selftest.log 2>&1; then
    cat /tmp/opencode/sideconfig-selftest.log
    fail "SELFTEST=side-config run PASSED — the inverted assertion did not fail"
fi
grep -E "^FAIL:" /tmp/opencode/sideconfig-selftest.log || true
echo "  inverted leg failed as required"
echo "== GH leg 3/20: side-ext (main, slice 44) =="
bash tools/e2e-sideext.sh || fail "e2e-sideext.sh failed"
echo "== GH leg 4/20: side-ext inverted SELFTEST (must fail) =="
if SELFTEST=side-config bash tools/e2e-sideext.sh > /tmp/opencode/sideext-selftest.log 2>&1; then
    cat /tmp/opencode/sideext-selftest.log
    fail "SELFTEST=side-config sideext run PASSED — the inverted assertion did not fail"
fi
grep -E "^FAIL:" /tmp/opencode/sideext-selftest.log || true
echo "  inverted sideext leg failed as required"
echo "== GH leg 5/20: redstone (main, slice 45) =="
bash tools/e2e-redstone.sh || fail "e2e-redstone.sh failed"
echo "== GH leg 6/20: redstone inverted SELFTEST (must fail) =="
if SELFTEST=redstone bash tools/e2e-redstone.sh > /tmp/opencode/redstone-selftest.log 2>&1; then
    cat /tmp/opencode/redstone-selftest.log
    fail "SELFTEST=redstone run PASSED — the inverted assertion did not fail"
fi
grep -E "^FAIL:" /tmp/opencode/redstone-selftest.log || true
echo "  inverted redstone leg failed as required"
echo "== GH leg 7/20: digital-miner (main) =="
bash tools/e2e-digitalminer.sh || fail "e2e-digitalminer.sh failed"
echo "== GH leg 8/20: fluid-upgrades (main) =="
bash tools/e2e-fluidupgrades.sh || fail "e2e-fluidupgrades.sh failed"
echo "== GH leg 9/20: redstone-ext (main, slice 46) =="
bash tools/e2e-redstoneext.sh || fail "e2e-redstoneext.sh failed"
echo "== GH leg 10/20: redstone-ext inverted SELFTEST (must fail) =="
if SELFTEST=redstone-ext bash tools/e2e-redstoneext.sh > /tmp/opencode/redstoneext-selftest.log 2>&1; then
    cat /tmp/opencode/redstoneext-selftest.log
    fail "SELFTEST=redstone-ext run PASSED — the inverted assertion did not fail"
fi
grep -E "^FAIL:" /tmp/opencode/redstoneext-selftest.log || true
echo "  inverted redstoneext leg failed as required"
echo "== GH leg 11/20: gasfactories (main, slice 47) =="
bash tools/e2e-gasfactories.sh || fail "e2e-gasfactories.sh failed"
echo "== GH leg 12/20: gasfactories inverted SELFTEST (must fail) =="
if SELFTEST=gasfactories bash tools/e2e-gasfactories.sh > /tmp/opencode/gasfactories-selftest.log 2>&1; then
    cat /tmp/opencode/gasfactories-selftest.log
    fail "SELFTEST=gasfactories run PASSED — the inverted assertion did not fail"
fi
grep -E "^FAIL:" /tmp/opencode/gasfactories-selftest.log || true
echo "  inverted gasfactories leg failed as required"
echo "== GH leg 13/20: dissolution (main, slice 48) =="
bash tools/e2e-dissolution.sh || fail "e2e-dissolution.sh failed"
echo "== GH leg 14/20: dissolution inverted SELFTEST (must fail) =="
if SELFTEST=dissolution bash tools/e2e-dissolution.sh > /tmp/opencode/dissolution-selftest.log 2>&1; then
    cat /tmp/opencode/dissolution-selftest.log
    fail "SELFTEST=dissolution run PASSED — the inverted assertion did not fail"
fi
grep -E "^FAIL:" /tmp/opencode/dissolution-selftest.log || true
echo "  inverted dissolution leg failed as required"
echo "== GH leg 15/20: oxidizer (main, slice 49) =="
bash tools/e2e-oxidizer.sh || fail "e2e-oxidizer.sh failed"
echo "== GH leg 16/20: oxidizer inverted SELFTEST (must fail) =="
if SELFTEST=oxidizer bash tools/e2e-oxidizer.sh > /tmp/opencode/oxidizer-selftest.log 2>&1; then
    cat /tmp/opencode/oxidizer-selftest.log
    fail "SELFTEST=oxidizer run PASSED — the inverted assertion did not fail"
fi
grep -E "^FAIL:" /tmp/opencode/oxidizer-selftest.log || true
echo "  inverted oxidizer leg failed as required"
echo "== GH leg 17/20: infuserred (main, slice 50) =="
bash tools/e2e-infuserred.sh || fail "e2e-infuserred.sh failed"
echo "== GH leg 18/20: infuserred inverted SELFTEST (must fail) =="
if SELFTEST=infuserred bash tools/e2e-infuserred.sh > /tmp/opencode/infuserred-selftest.log 2>&1; then
    cat /tmp/opencode/infuserred-selftest.log
    fail "SELFTEST=infuserred run PASSED — the inverted assertion did not fail"
fi
grep -E "^FAIL:" /tmp/opencode/infuserred-selftest.log || true
echo "  inverted infuserred leg failed as required"
echo "== GH leg 19/20: separatorred (main, slice 51) =="
bash tools/e2e-separatorred.sh || fail "e2e-separatorred.sh failed"
echo "== GH leg 20/20: separatorred inverted SELFTEST (must fail) =="
if SELFTEST=separatorred bash tools/e2e-separatorred.sh > /tmp/opencode/separatorred-selftest.log 2>&1; then
    cat /tmp/opencode/separatorred-selftest.log
    fail "SELFTEST=separatorred run PASSED — the inverted assertion did not fail"
fi
grep -E "^FAIL:" /tmp/opencode/separatorred-selftest.log || true
echo "  inverted separatorred leg failed as required"
echo "== GH leg 21/22: condred (main, slice 52) =="
bash tools/e2e-condred.sh || fail "e2e-condred.sh failed"
echo "== GH leg 22/22: condred inverted SELFTEST (must fail) =="
if SELFTEST=condred bash tools/e2e-condred.sh > /tmp/opencode/condred-selftest.log 2>&1; then
    cat /tmp/opencode/condred-selftest.log
    fail "SELFTEST=condred run PASSED — the inverted assertion did not fail"
fi
grep -E "^FAIL:" /tmp/opencode/condred-selftest.log || true
echo "  inverted condred leg failed as required"
echo "== GH leg 23/24: metalred (main, slice 53) =="
bash tools/e2e-metalred.sh || fail "e2e-metalred.sh failed"
echo "== GH leg 24/24: metalred inverted SELFTEST (must fail) =="
if SELFTEST=metalred bash tools/e2e-metalred.sh > /tmp/opencode/metalred-selftest.log 2>&1; then
    cat /tmp/opencode/metalred-selftest.log
    fail "SELFTEST=metalred run PASSED — the inverted assertion did not fail"
fi
grep -E "^FAIL:" /tmp/opencode/metalred-selftest.log || true
echo "  inverted metalred leg failed as required"
echo "== GH leg 25/26: minerred (main, slice 54) =="
bash tools/e2e-minerred.sh || fail "e2e-minerred.sh failed"
echo "== GH leg 26/28: minerred inverted SELFTEST (must fail) =="
if SELFTEST=minerred bash tools/e2e-minerred.sh > /tmp/opencode/minerred-selftest.log 2>&1; then
    cat /tmp/opencode/minerred-selftest.log
    fail "SELFTEST=minerred run PASSED — the inverted assertion did not fail"
fi
grep -E "^FAIL:" /tmp/opencode/minerred-selftest.log || true
echo "  inverted minerred leg failed as required"
echo "== GH leg 27/28: minerplace (main, slice 55) =="
bash tools/e2e-minerplace.sh || fail "e2e-minerplace.sh failed"
echo "== GH leg 28/28: minerplace inverted SELFTEST (must fail) =="
if SELFTEST=minerplace bash tools/e2e-minerplace.sh > /tmp/opencode/minerplace-selftest.log 2>&1; then
    cat /tmp/opencode/minerplace-selftest.log
    fail "SELFTEST=minerplace run PASSED - the inverted assertion did not fail"
fi
grep -E "^FAIL:" /tmp/opencode/minerplace-selftest.log || true
echo "  inverted minerplace leg failed as required"
echo "== GH leg 29/30: minerfilter (main, slice 56) =="
bash tools/e2e-minerfilter.sh || fail "e2e-minerfilter.sh failed"
echo "== GH leg 30/30: minerfilter inverted SELFTEST (must fail) =="
if SELFTEST=minerfilter bash tools/e2e-minerfilter.sh > /tmp/opencode/minerfilter-selftest.log 2>&1; then
    cat /tmp/opencode/minerfilter-selftest.log
    fail "SELFTEST=minerfilter run PASSED - the inverted assertion did not fail"
fi
grep -E "^FAIL:" /tmp/opencode/minerfilter-selftest.log || true
echo "  inverted minerfilter leg failed as required"
echo "== GH leg 31/32: ejector (main, slice 57) =="
bash tools/e2e-ejector.sh || fail "e2e-ejector.sh failed"
echo "== GH leg 32/32: ejector inverted SELFTEST (must fail) =="
if SELFTEST=eject bash tools/e2e-ejector.sh > /tmp/opencode/ejector-selftest.log 2>&1; then
    cat /tmp/opencode/ejector-selftest.log
    fail "SELFTEST=eject run PASSED - the inverted assertion did not fail"
fi
grep -E "^FAIL:" /tmp/opencode/ejector-selftest.log || true
echo "  inverted ejector leg failed as required"
echo "== GH leg 33/34: factoryeject (main, slice 58) =="
bash tools/e2e-factoryeject.sh || fail "e2e-factoryeject.sh failed"
echo "== GH leg 34/34: factoryeject inverted SELFTEST (must fail) =="
if SELFTEST=eject bash tools/e2e-factoryeject.sh > /tmp/opencode/factoryeject-selftest.log 2>&1; then
    cat /tmp/opencode/factoryeject-selftest.log
    fail "SELFTEST=eject factoryeject run PASSED - the inverted assertion did not fail"
fi
grep -E "^FAIL:" /tmp/opencode/factoryeject-selftest.log || true
echo "  inverted factoryeject leg failed as required"
echo "== GH leg 35/36: gasfactoryeject (main, slice 59) =="
bash tools/e2e-gasfactoryeject.sh || fail "e2e-gasfactoryeject.sh failed"
echo "== GH leg 36/36: gasfactoryeject inverted SELFTEST (must fail) =="
if SELFTEST=eject bash tools/e2e-gasfactoryeject.sh > /tmp/opencode/gasfactoryeject-selftest.log 2>&1; then
    cat /tmp/opencode/gasfactoryeject-selftest.log
    fail "SELFTEST=eject gasfactoryeject run PASSED - the inverted assertion did not fail"
fi
grep -E "^FAIL:" /tmp/opencode/gasfactoryeject-selftest.log || true
echo "  inverted gasfactoryeject leg failed as required"
echo "== GH leg 37/39: ejector-parts (main, slice 60) =="
bash tools/e2e-ejector-parts.sh || fail "e2e-ejector-parts.sh failed"
echo "== GH leg 38/39: ejector-parts inverted SELFTEST=eject (must fail) =="
if SELFTEST=eject bash tools/e2e-ejector-parts.sh > /tmp/opencode/ejectorparts-selftest.log 2>&1; then
    cat /tmp/opencode/ejectorparts-selftest.log
    fail "SELFTEST=eject ejector-parts run PASSED - the inverted assertion did not fail"
fi
grep -E "^FAIL:" /tmp/opencode/ejectorparts-selftest.log || true
echo "  inverted ejector-parts leg failed as required"
echo "== GH leg 39/39: ejector-parts inverted SELFTEST=eject-washer (must fail) =="
if SELFTEST=eject-washer bash tools/e2e-ejector-parts.sh > /tmp/opencode/ejectorparts-washer-selftest.log 2>&1; then
    cat /tmp/opencode/ejectorparts-washer-selftest.log
    fail "SELFTEST=eject-washer ejector-parts run PASSED - the inverted assertion did not fail"
fi
grep -E "^FAIL:" /tmp/opencode/ejectorparts-washer-selftest.log || true
echo "  inverted ejector-parts washer leg failed as required"
echo "== GH leg 40/42: ejector-sides (main, slice 61) =="
bash tools/e2e-ejector-sides.sh || fail "e2e-ejector-sides.sh failed"
echo "== GH leg 41/42: ejector-sides inverted SELFTEST=eject (must fail) =="
if SELFTEST=eject bash tools/e2e-ejector-sides.sh > /tmp/opencode/ejectorsides-selftest.log 2>&1; then
    cat /tmp/opencode/ejectorsides-selftest.log
    fail "SELFTEST=eject ejector-sides run PASSED - the inverted assertion did not fail"
fi
grep -E "^FAIL:" /tmp/opencode/ejectorsides-selftest.log || true
echo "  inverted ejector-sides leg failed as required"
echo "== GH leg 42/42: ejector-sides inverted SELFTEST=eject-sides (must fail) =="
if SELFTEST=eject-sides bash tools/e2e-ejector-sides.sh > /tmp/opencode/ejectorsides-map-selftest.log 2>&1; then
    cat /tmp/opencode/ejectorsides-map-selftest.log
    fail "SELFTEST=eject-sides ejector-sides run PASSED - the per-side config is ignored"
fi
grep -E "^FAIL:" /tmp/opencode/ejectorsides-map-selftest.log || true
echo "  inverted ejector-sides map leg failed as required"
echo "== GH leg 43/44: configurator (main, slice 62) =="
bash tools/e2e-configurator.sh || fail "e2e-configurator.sh failed"
echo "== GH leg 44/44: configurator inverted SELFTEST=configurator (must fail) =="
if SELFTEST=configurator bash tools/e2e-configurator.sh > /tmp/opencode/configurator-selftest.log 2>&1; then
    cat /tmp/opencode/configurator-selftest.log
    fail "SELFTEST=configurator run PASSED - the inverted assertion did not fail"
fi
grep -E "^FAIL:" /tmp/opencode/configurator-selftest.log || true
echo "  inverted configurator leg failed as required"
echo "== GH leg 45/46: configurator-rotate (main, slice 63) =="
bash tools/e2e-configurator-rotate.sh || fail "e2e-configurator-rotate.sh failed"
echo "== GH leg 46/46: configurator-rotate inverted SELFTEST=rotate (must fail) =="
if SELFTEST=rotate bash tools/e2e-configurator-rotate.sh > /tmp/opencode/configurator-rotate-selftest.log 2>&1; then
    cat /tmp/opencode/configurator-rotate-selftest.log
    fail "SELFTEST=rotate run PASSED - the inverted assertion did not fail"
fi
grep -E "^FAIL:" /tmp/opencode/configurator-rotate-selftest.log || true
echo "  inverted configurator-rotate leg failed as required"
echo "== GH leg 47/48: configurator-empty (main, slice 64) =="
bash tools/e2e-configurator-empty.sh || fail "e2e-configurator-empty.sh failed"
echo "== GH leg 48/48: configurator-empty inverted SELFTEST=empty (must fail) =="
if SELFTEST=empty bash tools/e2e-configurator-empty.sh > /tmp/opencode/configurator-empty-selftest.log 2>&1; then
    cat /tmp/opencode/configurator-empty-selftest.log
    fail "SELFTEST=empty run PASSED - the inverted assertion did not fail"
fi
grep -E "^FAIL:" /tmp/opencode/configurator-empty-selftest.log || true
echo "  inverted configurator-empty leg failed as required"
echo "== GH leg 49/50: configurator-modes (main, slice 65) =="
bash tools/e2e-configurator-modes.sh || fail "e2e-configurator-modes.sh failed"
echo "== GH leg 50/50: configurator-modes inverted SELFTEST=fluid-mode (must fail) =="
if SELFTEST=fluid-mode bash tools/e2e-configurator-modes.sh > /tmp/opencode/configurator-modes-selftest.log 2>&1; then
    cat /tmp/opencode/configurator-modes-selftest.log
    fail "SELFTEST=fluid-mode run PASSED - the inverted assertion did not fail"
fi
grep -E "^FAIL:" /tmp/opencode/configurator-modes-selftest.log || true
echo "  inverted configurator-modes leg failed as required"
echo "== GH leg 51/52: configurator-wrench (main, slice 66) =="
bash tools/e2e-configurator-wrench.sh || fail "e2e-configurator-wrench.sh failed"
echo "== GH leg 52/52: configurator-wrench inverted SELFTEST=wrench (must fail) =="
if SELFTEST=wrench bash tools/e2e-configurator-wrench.sh > /tmp/opencode/configurator-wrench-selftest.log 2>&1; then
    cat /tmp/opencode/configurator-wrench-selftest.log
    fail "SELFTEST=wrench run PASSED - the inverted assertion did not fail"
fi
grep -E "^FAIL:|^EXIT:" /tmp/opencode/configurator-wrench-selftest.log || true
echo "  inverted configurator-wrench leg failed as required"
echo "== GH leg 53/54: infuser-eject (main, slice 67) =="
bash tools/e2e-infuser-eject.sh || fail "e2e-infuser-eject.sh failed"
echo "== GH leg 54/54: infuser-eject inverted SELFTEST=eject (must fail) =="
if SELFTEST=eject bash tools/e2e-infuser-eject.sh > /tmp/opencode/infusereject-selftest.log 2>&1; then
    cat /tmp/opencode/infusereject-selftest.log
    fail "SELFTEST=eject infuser-eject run PASSED - the inverted assertion did not fail"
fi
grep -E "^FAIL:|^EXIT:" /tmp/opencode/infusereject-selftest.log || true
echo "  inverted infuser-eject leg failed as required"
echo "== GH leg 55/56: gasinfuser-eject (main, slice 68) =="
bash tools/e2e-gasinfuser-eject.sh || fail "e2e-gasinfuser-eject.sh failed"
echo "== GH leg 56/56: gasinfuser-eject inverted SELFTEST=eject (must fail) =="
if SELFTEST=eject bash tools/e2e-gasinfuser-eject.sh > /tmp/opencode/gasinfusereject-selftest.log 2>&1; then
    cat /tmp/opencode/gasinfusereject-selftest.log
    fail "SELFTEST=eject gasinfuser-eject run PASSED - the inverted assertion did not fail"
fi
grep -E "^FAIL:|^EXIT:" /tmp/opencode/gasinfusereject-selftest.log || true
echo "  inverted gasinfuser-eject leg failed as required"
echo "== GH leg 57/58: tower-pattern (main, slice 70) =="
bash tools/e2e-tower.sh || fail "e2e-tower.sh failed"
echo "== GH leg 58/58: tower-pattern inverted SELFTEST=tower (must fail) =="
if SELFTEST=tower bash tools/e2e-tower.sh > /tmp/opencode/tower-selftest.log 2>&1; then
    cat /tmp/opencode/tower-selftest.log
    fail "SELFTEST=tower run PASSED - the inverted assertion did not fail"
fi
grep -E "^FAIL:|^EXIT:" /tmp/opencode/tower-selftest.log || true
echo "  inverted tower leg failed as required"
echo "== GH leg 59/60: oxidizer-eject (main, slice 71) =="
bash tools/e2e-oxidizer-eject.sh || fail "e2e-oxidizer-eject.sh failed"
echo "== GH leg 60/60: oxidizer-eject inverted SELFTEST=eject (must fail) =="
if SELFTEST=eject bash tools/e2e-oxidizer-eject.sh > /tmp/opencode/oxidizereject-selftest.log 2>&1; then
    cat /tmp/opencode/oxidizereject-selftest.log
    fail "SELFTEST=eject oxidizer-eject run PASSED - the inverted assertion did not fail"
fi
grep -E "^FAIL:|^EXIT:" /tmp/opencode/oxidizereject-selftest.log || true
echo "  inverted oxidizer-eject leg failed as required"
echo "PASS: hosted bounded legs green (side-config main + inverted, side-ext main + inverted, redstone main + inverted, digital-miner, fluid-upgrades, redstone-ext main + inverted, gasfactories main + inverted, dissolution main + inverted, oxidizer main + inverted, infuserred main + inverted, separatorred main + inverted, condred main + inverted, metalred main + inverted, minerred main + inverted, minerplace main + inverted, minerfilter main + inverted, ejector main + inverted, factoryeject main + inverted, gasfactoryeject main + inverted, ejector-parts main + inverted x2, ejector-sides main + inverted x2, configurator main + inverted, configurator-rotate main + inverted, configurator-empty main + inverted, configurator-modes main + inverted, configurator-wrench main + inverted, infuser-eject main + inverted, gasinfuser-eject main + inverted, tower-pattern main + inverted, oxidizer-eject main + inverted)"
