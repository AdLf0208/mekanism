#!/usr/bin/env bash
# Bounded in-game leg for slice 32: the energy-slot tablet drain on the
# factories (proven on the Basic Smelting Factory, the minimum the brief
# names; the other factories share its two Parts).
#
# S1 (charge): tablets in two Basic Smelting Factories' energy slots
# (container.6, after the three process input/output pairs) stand beside
# charged advanced cubes: A is charged to a parsed 30,000 FE, B's tablet
# stays empty (0). Every cube is then removed (`minecraft:air` read back):
# no cube, no cable beside either factory from here on.
# S2 (one parallel operation): one iron ore in each of A's three process
# inputs, the tablet alone as its energy source: three ingots out over
# 200 ticks, the tablet falls exactly 30,000 FE (3 processes x 10,000 FE,
# the buffer's whole 30,000 lack from 0), the saved buffer ends 0.
# S3 (empty tablet): a second set of three ore beside B's empty tablet
# makes nothing (ore untouched parsed, buffer saved 0, tablet still 0).
#
# SELFTEST=energy-slot-factory flips S3's assertion (expects the empty
# tablet to smelt): FAIL + EXIT:1.
#
# Uses the env block `hosted workflow env (gh-slice.sh) mekanism` exports (GAME, CTL,
# SOCK, E2E_TMP, RES).
set -euo pipefail
exec 1>&2

PORT=$(cd "$(dirname "$0")/.." && pwd)
GAME=${GAME:?set GAME to the launcher-built horizon-client}
CTL=${CTL:-$(dirname "$GAME")/horizon-ctl}
SOCK=${SOCK:-/tmp/opencode/mekanism-energyfactory.sock}
RES=${RES:-${HORIZON_RES:-}}
SELFTEST=${SELFTEST:-0}
export SELFTEST
TMP_ROOT=${E2E_TMP:-/tmp/opencode}
mkdir -p "$TMP_ROOT"
SCRATCH=$(mktemp -d "$TMP_ROOT"/mekanism-energyfactory.XXXXXX)
export HORIZON_HOME=$SCRATCH/game
export HORIZON_LAUNCHER_HOME=$SCRATCH/launcher
export XDG_DATA_HOME=$SCRATCH/data
export XDG_CONFIG_HOME=$SCRATCH/config
export HORIZON_NO_AUDIO=1
mkdir -p "$(dirname "$SOCK")" "$XDG_CONFIG_HOME"
rm -f "$SOCK"
WORLD_NOW=MekanismEnergyfactory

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
# line count (the slice-28 stale-line guard copied from tools/e2e.sh).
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
FACTORY=mekanism:basic_smelting_factory
CUBE=mekanism:advanced_energy_cube

echo "== S1: charge A's energy-slot tablet parsed to 30,000 FE, then take every cube away =="
end "setblock 0 64 0 $FACTORY" >/dev/null
end "setblock 1 64 0 $CUBE" >/dev/null
end "setblock 4 64 0 $FACTORY" >/dev/null
end "setblock 5 64 0 $CUBE" >/dev/null
ctl wait 10 >/dev/null
# The factory energy slot is container.6: after inputs 0-2 and outputs 3-5.
for x in 0 4; do
    end "item replace block $x 64 0 container.6 with mekanism:energy_tablet 1" >/dev/null
done
ctl wait 10 >/dev/null
# A: 30,000 FE at 5,000 a call from a 60,000 FE cube.
say "mekanism energy 60000 1 64 0" >/dev/null
expect_energy 1 64 0 60000
for n in $(seq 1 6); do
    t=$((n * 5000)); c=$((60000 - t))
    expect_tablet "charged 5000 FE into the energy_tablet (tablet $t/1000000, mekanism:advanced_energy_cube $c/16000000)" -- charge 10000 0 64 0
done
expect_tablet "energy_tablet holds 30000/1000000 FE" -- read 0 64 0
# B's tablet stays empty.
expect_tablet "energy_tablet holds 0/1000000 FE" -- read 4 64 0
# Every cube goes: no cube, no cable beside either factory from here on.
for x in 1 5; do
    end "setblock $x 64 0 minecraft:air" >/dev/null
done
ctl wait 4 >/dev/null
for x in 1 5; do
    echo "  block($x,64,0) after removing its cube: $(block_name "$x" 64 0)"
    [ "$(block_name "$x" 64 0)" = "minecraft:air" ] || fail "the charging cube at $x,64,0 is still there"
done
echo "  tablets parsed before any operation: A 30000, B 0 FE"

echo "== S2: the tablet alone runs one parallel operation, falling exactly 30,000 FE =="
for slot in 0 1 2; do
    end "item replace block 0 64 0 container.$slot with minecraft:iron_ore 1" >/dev/null
done
ctl wait 260 >/dev/null
expect_contains 0 64 0 "$FACTORY" "input empty x0, output minecraft:iron_ingot x3"
expect_tablet "energy_tablet holds 0/1000000 FE" -- read 0 64 0
expect_energy 0 64 0 0
echo "  tablet parsed 30000 -> 0 FE over one parallel operation (3 x 10,000 FE), three ingots out, saved buffer 0"

echo "== S3: an empty tablet beside a second set of three ore smelts nothing =="
for slot in 0 1 2; do
    end "item replace block 4 64 0 container.$slot with minecraft:iron_ore 1" >/dev/null
done
ctl wait 230 >/dev/null
if [ "$SELFTEST" = "energy-slot-factory" ]; then
    # Flipped on purpose: the empty tablet must NOT smelt, so this fails.
    expect_contains 4 64 0 "$FACTORY" "output minecraft:iron_ingot x3"
fi
expect_contains 4 64 0 "$FACTORY" "0/30000 FE (3 processes), progress 0/200, input minecraft:iron_ore x3, output empty x0"
expect_tablet "energy_tablet holds 0/1000000 FE" -- read 4 64 0
expect_energy 4 64 0 0
echo "  the ore is untouched parsed, the buffer saved 0 and the tablet still 0"

echo "PASS: a tablet parsed in a Basic Smelting Factory's energy slot falls exactly the 30,000 FE one parallel operation lacks (30000 -> 0 for three ingots) with no cube or cable beside it; an empty tablet beside a second set of three ore makes nothing (ore untouched parsed, buffer 0)"
