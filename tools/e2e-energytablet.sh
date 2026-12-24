#!/usr/bin/env bash
# Bounded in-game leg for slice 29: the Energy Tablet and the tier recipes it
# unblocks.
#
# T1 (charge/discharge): an energy tablet in a smelter's energy slot
# (container.1) beside a charged advanced energy cube. `tablet read` answers
# 0/1000000 through `horizon:item_energy`; `tablet charge 10000` moves
# exactly 5,000 (the jar's `tabletChargeRate` cap; the advanced cube's
# 16,000 extract cap does not bind first) and the cube's saved `energy`
# drops by exactly 5,000; `tablet discharge 10000` moves exactly 5,000 into
# the smelter's buffer (tablet back to 0, buffer read from saved data), and
# a second discharge from the empty tablet moves 0. A stone in the energy
# slot answers "no energy tablet" and moves nothing (the counterfactual).
#
# T2 (recipes): every carried shaped recipe in a real crafting table through
# `tools/craft_check.py` — the tablet's own RIR/AIA/RIR and the three
# advanced/elite/ultimate energy-cube rows (AEA/IPI/AEA, two tablets each)
# among them, each asserting result id/count and consumed ingredients, with
# wrong-grid controls leaving the result empty.
#
# SELFTEST=energy-tablet puts a stick where an energy tablet goes in the
# advanced energy cube recipe (inside craft_check.py), so that craft makes
# nothing where one cube is asserted: FAIL + EXIT:1.
#
# Uses the env block `hosted workflow env (gh-slice.sh) mekanism` exports (GAME, CTL,
# SOCK, E2E_TMP, RES).
set -euo pipefail
exec 1>&2

PORT=$(cd "$(dirname "$0")/.." && pwd)
GAME=${GAME:?set GAME to the launcher-built horizon-client}
CTL=${CTL:-$(dirname "$GAME")/horizon-ctl}
SOCK=${SOCK:-/tmp/opencode/mekanism-energytablet.sock}
RES=${RES:-${HORIZON_RES:-}}
SELFTEST=${SELFTEST:-0}
export SELFTEST
TMP_ROOT=${E2E_TMP:-/tmp/opencode}
mkdir -p "$TMP_ROOT"
SCRATCH=$(mktemp -d "$TMP_ROOT"/mekanism-energytablet.XXXXXX)
export HORIZON_HOME=$SCRATCH/game
export HORIZON_LAUNCHER_HOME=$SCRATCH/launcher
export XDG_DATA_HOME=$SCRATCH/data
export XDG_CONFIG_HOME=$SCRATCH/config
export HORIZON_NO_AUDIO=1
mkdir -p "$(dirname "$SOCK")" "$XDG_CONFIG_HOME"
rm -f "$SOCK"
WORLD_NOW=MekanismEnergytablet

ctl() { "$CTL" --socket "$SOCK" "$@"; }
end() { ctl command "execute in minecraft:the_end run $1"; }
say() { ctl chat "/$1" >/dev/null; }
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

# One `tablet: ` answer line, sent once and waited on by log-line count (a
# moving command must never be retried: the chemical-drain lesson).
tablet_lines() { grep -acE '\[CHAT\] tablet: ' "$HORIZON_HOME/logs/latest.log" 2>/dev/null || echo 0; }
tablet_once() { # tablet_once ARGS...
    local before line="" n
    before=$(tablet_lines)
    say "mekanism tablet $*" >/dev/null
    for _ in $(seq 1 30); do
        ctl wait 4 >/dev/null
        n=$(tablet_lines)
        case "$n" in ''|*[!0-9]*) n=0 ;; esac
        case "$before" in ''|*[!0-9]*) before=0 ;; esac
        if [ "$n" -gt "$before" ]; then
            line=$(grep -aE '\[CHAT\] tablet: ' "$HORIZON_HOME/logs/latest.log" | tail -1 | sed 's/.*\[CHAT\] //' || true)
            break
        fi
    done
    printf '%s' "$line"
}
expect_tablet() { # expect_tablet TEXT -- ARGS...
    local want="$1" line
    shift 2
    line=$(tablet_once "$@")
    echo "  tablet $*: $line"
    case "$line" in
        *"$want"*) ;;
        *) fail "expected /mekanism tablet $* to say '$want', got '$line'" ;;
    esac
}
block_data() { ctl command "data get block $1 $2 $3 $4" | jq -r '.chat[0] // ""'; }
expect_energy() { # expect_energy X Y Z VALUE
    local line="" ok=0
    for _ in $(seq 1 20); do
        line=$(block_data "$1" "$2" "$3" energy)
        case "$line" in
            *"block data: $4"*) ok=1; break ;;
        esac
        ctl wait 5 >/dev/null
    done
    echo "  data($1,$2,$3).energy: $line"
    [ "$ok" = 1 ] || fail "expected saved energy $4 at $1,$2,$3, got '$line'"
}

echo "== T1: charge and discharge the energy tablet through horizon:item_energy =="
end "setblock 0 64 0 mekanism:energized_smelter" >/dev/null
end "setblock 1 64 0 mekanism:advanced_energy_cube" >/dev/null
end "setblock 4 64 0 mekanism:energized_smelter" >/dev/null
ctl wait 10 >/dev/null
end "item replace block 0 64 0 container.1 with mekanism:energy_tablet 1" >/dev/null
end "item replace block 4 64 0 container.1 with minecraft:stone 1" >/dev/null
ctl wait 10 >/dev/null
say "mekanism energy 20000 1 64 0" >/dev/null
expect_energy 1 64 0 20000
expect_tablet "energy_tablet holds 0/1000000 FE" -- read 0 64 0
expect_tablet "charged 5000 FE into the energy_tablet (tablet 5000/1000000, mekanism:advanced_energy_cube 15000/16000000)" -- charge 10000 0 64 0
expect_energy 1 64 0 15000
expect_tablet "energy_tablet holds 5000/1000000 FE" -- read 0 64 0
expect_tablet "discharged 5000 FE into mekanism:energized_smelter (tablet 0/1000000, mekanism:energized_smelter 5000/20000)" -- discharge 10000 0 64 0
expect_energy 0 64 0 5000
expect_tablet "discharged 0 FE into mekanism:energized_smelter (tablet 0/1000000, mekanism:energized_smelter 5000/20000)" -- discharge 10000 0 64 0
expect_energy 0 64 0 5000
expect_tablet "no energy tablet in the energy slot at 4 64 0" -- read 4 64 0
expect_tablet "no energy tablet in the energy slot at 4 64 0" -- charge 10000 4 64 0
echo "  charge/discharge moved exactly 5000 a call (the tabletChargeRate cap) both ways, the cube and the smelter buffers matching to the FE, and a stone in the slot moves nothing"

echo "== T2: every carried shaped recipe in a real crafting table (the tablet and the three energy-cube tiers among them) =="
ctl command "execute in minecraft:the_end run tp @s 9.5 64 28.5" >/dev/null
ctl wait 4 >/dev/null
ctl command "gamemode survival @s" >/dev/null
ctl wait 3 >/dev/null
python3 -u "$PORT/tools/craft_check.py" "$SOCK" "$CTL" 10 64 28 \
    || fail "the crafting-table recipe check failed"
ctl command "gamemode creative @s" >/dev/null
ctl command "clear @s" >/dev/null
ctl wait 3 >/dev/null

echo "PASS: the energy tablet charges and discharges through horizon:item_energy at exactly 5000 FE a call (cube 20000 -> 15000, tablet 0 -> 5000 -> 0, smelter 0 -> 5000, all parsed), a stone in the energy slot moves nothing, and the tablet and advanced/elite/ultimate energy-cube recipes craft in a real table with their declared ids and counts and their ingredients consumed"
