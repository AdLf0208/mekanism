#!/usr/bin/env bash
# Bounded in-game leg for slice 28's universal-cable tier recipes: the jar's
# three `transmitter/universal_cable/<tier>.json` rows (`PPP/PAP/PPP` over
# eight of the previous tier's cable around the tier alloy, result count 8,
# for advanced, elite and ultimate) crafted in a real crafting table through
# `tools/craft_check.py`, each asserting its result id and count 8 and that
# the previous-tier cables were consumed, with the wrong-grid control (alloy
# where a cable goes) leaving the result empty. The energy-cube tier rows
# beside them census-block on the unregistered `mekanism:energy_tablet` and
# ship no recipe.
#
# SELFTEST=cable-tiers puts a stick where the infused alloy goes in the
# advanced cable recipe (inside craft_check.py), so that craft makes nothing
# where eight are asserted: FAIL + EXIT:1.
#
# Uses the env block `hosted workflow env (gh-slice.sh) mekanism` exports (GAME, CTL,
# SOCK, E2E_TMP, RES).
set -euo pipefail
exec 1>&2

PORT=$(cd "$(dirname "$0")/.." && pwd)
GAME=${GAME:?set GAME to the launcher-built horizon-client}
CTL=${CTL:-$(dirname "$GAME")/horizon-ctl}
SOCK=${SOCK:-/tmp/opencode/mekanism-cabletiers.sock}
RES=${RES:-${HORIZON_RES:-}}
SELFTEST=${SELFTEST:-0}
export SELFTEST
TMP_ROOT=${E2E_TMP:-/tmp/opencode}
mkdir -p "$TMP_ROOT"
SCRATCH=$(mktemp -d "$TMP_ROOT"/mekanism-cabletiers.XXXXXX)
export HORIZON_HOME=$SCRATCH/game
export HORIZON_LAUNCHER_HOME=$SCRATCH/launcher
export XDG_DATA_HOME=$SCRATCH/data
export XDG_CONFIG_HOME=$SCRATCH/config
export HORIZON_NO_AUDIO=1
mkdir -p "$(dirname "$SOCK")" "$XDG_CONFIG_HOME"
rm -f "$SOCK"
WORLD_NOW=MekanismCabletiers

ctl() { "$CTL" --socket "$SOCK" "$@"; }
end() { ctl command "execute in minecraft:the_end run $1"; }
fail() { echo "FAIL: $*"; exit 1; }
cleanup() {
    local status=$?
    ctl quit >/dev/null 2>&1 || true
    sleep 1
    rm -rf "$SCRATCH" 2>/dev/null || true
    echo "EXIT:$status"
}
trap cleanup EXIT

cd "$SCRATCH"
rm -f "$SOCK"
args=(--game "$GAME" --world "$WORLD_NOW" --seed 20261105 --creative --offscreen --wait)
if [ -n "$RES" ]; then args+=(--resources "$RES"); fi
"$CTL" --socket "$SOCK" launch "${args[@]}" >/dev/null
ctl wait-ready 120 >/dev/null
ctl wait 40 >/dev/null
end "tp @s 0.5 64 3.5" >/dev/null
for _ in $(seq 1 120); do
    ctl wait 5 >/dev/null
    [ "$(ctl block 0 63 8 | jq -r '.loaded // false')" = true ] && break
done
end "fill -8 63 -8 26 84 30 minecraft:stone" >/dev/null
end "fill -8 64 -8 26 84 30 minecraft:air" >/dev/null
end "kill @e[type=!player]" >/dev/null
end "difficulty peaceful" >/dev/null
end "gamerule doMobSpawning false" >/dev/null
ctl wait 20 >/dev/null

echo "== T1: every carried shaped recipe in a real crafting table (slice 28's three cable tiers among them) =="
ctl command "execute in minecraft:the_end run tp @s 9.5 64 28.5" >/dev/null
ctl wait 4 >/dev/null
ctl command "gamemode survival @s" >/dev/null
ctl wait 3 >/dev/null
python3 -u "$PORT/tools/craft_check.py" "$SOCK" "$CTL" 10 64 28 \
    || fail "the crafting-table recipe check failed"
ctl command "gamemode creative @s" >/dev/null
ctl command "clear @s" >/dev/null
ctl wait 3 >/dev/null

echo "PASS: the three advanced/elite/ultimate universal-cable tier recipes craft in a real table with their declared result id and count 8 and their eight previous-tier cables consumed (eight basic universal cables + one infused alloy -> eight advanced universal cables), and the wrong-grid control (alloy where a cable goes) leaves the result empty"
