#!/usr/bin/env bash
# Bounded in-game leg for slice 30: the machine energy slot drains its tablet
# on tick.
#
# S1 (charge, no ore yet): tablets in three smelters' energy slots
# (container.1) are charged to a parsed 10,000 FE through `tablet charge`
# from an advanced cube beside each (5,000 a call, the slice-29 command
# path). The cubes are then removed (`minecraft:air` read back): no cube,
# no cable beside any smelter from here on.
# S2 (idle gate): a charged tablet beside a smelter with no ore moves
# nothing over 60 ticks (tablet still 10,000 parsed, buffer saved 0) - the
# drain runs only when the operation could spend this tick.
# S3 (the operation): an ore in the charged smelter's input smelts with no
# cube or cable anywhere near: the ingot lands in the output, the tablet's
# parsed charge falls exactly the operation's 10,000 FE (10,000 -> 0,
# component readback through `tablet read`), and the saved buffer ends 0.
# S4 (empty tablet): an ore beside an empty tablet does not smelt over
# 230 ticks (ore untouched parsed, buffer saved 0, tablet 0).
#
# SELFTEST=energy-slot flips S4's assertion (expects the empty tablet to
# smelt): FAIL + EXIT:1.
#
# Uses the env block `hosted workflow env (gh-slice.sh) mekanism` exports (GAME, CTL,
# SOCK, E2E_TMP, RES).
set -euo pipefail
exec 1>&2

PORT=$(cd "$(dirname "$0")/.." && pwd)
GAME=${GAME:?set GAME to the launcher-built horizon-client}
CTL=${CTL:-$(dirname "$GAME")/horizon-ctl}
SOCK=${SOCK:-/tmp/opencode/mekanism-energyslot.sock}
RES=${RES:-${HORIZON_RES:-}}
SELFTEST=${SELFTEST:-0}
export SELFTEST
TMP_ROOT=${E2E_TMP:-/tmp/opencode}
mkdir -p "$TMP_ROOT"
SCRATCH=$(mktemp -d "$TMP_ROOT"/mekanism-energyslot.XXXXXX)
export HORIZON_HOME=$SCRATCH/game
export HORIZON_LAUNCHER_HOME=$SCRATCH/launcher
export XDG_DATA_HOME=$SCRATCH/data
export XDG_CONFIG_HOME=$SCRATCH/config
export HORIZON_NO_AUDIO=1
mkdir -p "$(dirname "$SOCK")" "$XDG_CONFIG_HOME"
rm -f "$SOCK"
WORLD_NOW=MekanismEnergyslot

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
expect_energy() { # expect_energy X Y Z VALUE (the saved `energy` int)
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
block_name() { ctl block "$1" "$2" "$3" | jq -r '.name // .block // empty'; }

# The newest `/mekanism info` line for a block id, freshness-guarded by log
# line count (the slice-28 stale-line guard copied from tools/e2e.sh): the
# three smelters here share one block id and their lines carry no position.
info_once() { # info_once X Y Z BLOCK_ID
    local before_after
    before_after=$(grep -acE "\[CHAT\] $4: " "$HORIZON_HOME/logs/latest.log" 2>/dev/null || true)
    local before=${before_after:-0}
    say "mekanism info $1 $2 $3" >/dev/null
    ctl wait 4 >/dev/null
    sleep 0.5
    local line=""
    local after
    after=$(grep -acE "\[CHAT\] $4: " "$HORIZON_HOME/logs/latest.log" 2>/dev/null || true)
    case "$after" in ''|*[!0-9]*) after=0 ;; esac
    case "$before" in ''|*[!0-9]*) before=0 ;; esac
    if [ "$after" -gt "$before" ]; then
        line=$(grep -aE "\[CHAT\] $4: " "$HORIZON_HOME/logs/latest.log" 2>/dev/null | tail -1 | sed 's/.*\[CHAT\] //' || true)
    fi
    if [ -z "$line" ]; then
        line=$(ctl messages 2>/dev/null | jq -r --arg p "$4: " '.chat[]? | select(startswith($p))' 2>/dev/null | head -1 || true)
    fi
    printf '%s' "$line"
}
expect_contains() { # expect_contains X Y Z BLOCK_ID TEXT
    local line="" ok=0
    for _ in $(seq 1 30); do
        line=$(info_once "$1" "$2" "$3" "$4")
        case "$line" in
            *"$5"*) ok=1; break ;;
        esac
    done
    echo "  info($1,$2,$3): $line"
    [ "$ok" = 1 ] || fail "expected /mekanism info at $1,$2,$3 to say '$5', got '$line'"
}
SMELTER=mekanism:energized_smelter

echo "== S1: charge the slot tablets to a parsed 10,000 FE, then take the cubes away =="
end "setblock 0 64 0 mekanism:energized_smelter" >/dev/null
end "setblock 1 64 0 mekanism:advanced_energy_cube" >/dev/null
end "setblock 4 64 0 mekanism:energized_smelter" >/dev/null
end "setblock 8 64 0 mekanism:energized_smelter" >/dev/null
end "setblock 9 64 0 mekanism:advanced_energy_cube" >/dev/null
ctl wait 10 >/dev/null
end "item replace block 0 64 0 container.1 with mekanism:energy_tablet 1" >/dev/null
end "item replace block 4 64 0 container.1 with mekanism:energy_tablet 1" >/dev/null
end "item replace block 8 64 0 container.1 with mekanism:energy_tablet 1" >/dev/null
ctl wait 10 >/dev/null
say "mekanism energy 20000 1 64 0" >/dev/null
expect_energy 1 64 0 20000
expect_tablet "charged 5000 FE into the energy_tablet (tablet 5000/1000000, mekanism:advanced_energy_cube 15000/16000000)" -- charge 10000 0 64 0
expect_tablet "charged 5000 FE into the energy_tablet (tablet 10000/1000000, mekanism:advanced_energy_cube 10000/16000000)" -- charge 10000 0 64 0
expect_tablet "energy_tablet holds 10000/1000000 FE" -- read 0 64 0
end "setblock 1 64 0 minecraft:air" >/dev/null
ctl wait 4 >/dev/null
echo "  block(1,64,0) after removing the cube: $(block_name 1 64 0)"
[ "$(block_name 1 64 0)" = "minecraft:air" ] || fail "the charging cube beside 0,64,0 is still there"
say "mekanism energy 20000 9 64 0" >/dev/null
expect_energy 9 64 0 20000
expect_tablet "charged 5000 FE into the energy_tablet (tablet 5000/1000000, mekanism:advanced_energy_cube 15000/16000000)" -- charge 10000 8 64 0
expect_tablet "charged 5000 FE into the energy_tablet (tablet 10000/1000000, mekanism:advanced_energy_cube 10000/16000000)" -- charge 10000 8 64 0
expect_tablet "energy_tablet holds 10000/1000000 FE" -- read 8 64 0
end "setblock 9 64 0 minecraft:air" >/dev/null
ctl wait 4 >/dev/null
echo "  block(9,64,0) after removing the cube: $(block_name 9 64 0)"
[ "$(block_name 9 64 0)" = "minecraft:air" ] || fail "the charging cube beside 8,64,0 is still there"
expect_tablet "energy_tablet holds 0/1000000 FE" -- read 4 64 0
echo "  both slot tablets parsed at 10,000 FE before any ore, with no cube or cable left beside either smelter"

echo "== S2: a charged tablet with no ore drains nothing =="
ctl wait 60 >/dev/null
expect_tablet "energy_tablet holds 10000/1000000 FE" -- read 8 64 0
expect_energy 8 64 0 0
expect_contains 8 64 0 "$SMELTER" "0/20000 FE, progress 0/200, input empty x0, output empty x0"

echo "== S3: the tablet alone smelts one ore, falling exactly the operation's 10,000 FE =="
end "item replace block 0 64 0 container.0 with minecraft:iron_ore 1" >/dev/null
ctl wait 230 >/dev/null
expect_contains 0 64 0 "$SMELTER" "input empty x0, output minecraft:iron_ingot x1"
expect_tablet "energy_tablet holds 0/1000000 FE" -- read 0 64 0
expect_energy 0 64 0 0
echo "  tablet parsed 10000 -> 0 FE over the operation (exactly 10,000), saved buffer 0, output minecraft:iron_ingot x1"

echo "== S4: an empty tablet smelts nothing =="
end "item replace block 4 64 0 container.0 with minecraft:iron_ore 1" >/dev/null
ctl wait 230 >/dev/null
if [ "$SELFTEST" = "energy-slot" ]; then
    # Flipped on purpose: the empty tablet must NOT smelt, so this fails.
    expect_contains 4 64 0 "$SMELTER" "output minecraft:iron_ingot x1"
fi
expect_contains 4 64 0 "$SMELTER" "0/20000 FE, progress 0/200, input minecraft:iron_ore x1, output empty x0"
expect_tablet "energy_tablet holds 0/1000000 FE" -- read 4 64 0
expect_energy 4 64 0 0
echo "  the ore is untouched parsed, the buffer saved 0 and the tablet still 0"

echo "PASS: a tablet at a parsed 10,000 FE in the smelter energy slot, with ore and no cube or cable, falls exactly the operation's 10,000 FE (10000 -> 0 parsed) and smelts the ingot; an idle charged tablet drains nothing; an empty tablet smelts nothing (ore untouched, buffer 0)"
