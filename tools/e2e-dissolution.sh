#!/usr/bin/env bash
# Bounded in-game leg for slice 48: redstone control modes on the
# Chemical Dissolution Chamber (command fallback for upstream's GUI
# tab — the pin has no custom-screen surface, slice 43 gate verdict).
# The gate sits before the energy-slot drain, the neighbour acid
# pull and process_dissolve_tick, so a frozen chamber spends no
# acid: the acid window is part of the byte-identical frozen proof.
#
# D1 (high/no signal): the dissolution HOLDS — two info windows 60
# ticks apart are byte-identical (40000 FE, progress 0/100, acid
# 1000/10000 unspent, ore untouched).
# D2 (disabled/no signal): always-active runs the exact dissolution
# (0 FE, iron_ore consumed, dirty_iron 1000/10000 out, acid
# 1000 -> 900 at 1 a tick over 100 ticks).
#
# SELFTEST=dissolution flips D1's frozen assertion (expects the
# operation to run): FAIL + EXIT:1 naming the observed window.
#
# Uses the env block the hosted workflow exports (GAME, CTL, SOCK,
# E2E_TMP, RES) and ends with the `EXIT:<status>` line.
set -euo pipefail
exec 1>&2

PORT=$(cd "$(dirname "$0")/.." && pwd)
GAME=${GAME:?set GAME to the launcher-built horizon-client}
CTL=${CTL:-$(dirname "$GAME")/horizon-ctl}
SOCK=${SOCK:-/tmp/opencode/mekanism-dissolution.sock}
RES=${RES:-${HORIZON_RES:-}}
SELFTEST=${SELFTEST:-0}
export SELFTEST
TMP_ROOT=${E2E_TMP:-/tmp/opencode}
mkdir -p "$TMP_ROOT"
SCRATCH=$(mktemp -d "$TMP_ROOT"/mekanism-dissolution.XXXXXX)
export HORIZON_HOME=$SCRATCH/game
export HORIZON_LAUNCHER_HOME=$SCRATCH/launcher
export XDG_DATA_HOME=$SCRATCH/data
export XDG_CONFIG_HOME=$SCRATCH/config
export HORIZON_NO_AUDIO=1
mkdir -p "$(dirname "$SOCK")" "$XDG_CONFIG_HOME"
rm -f "$SOCK"
WORLD_NOW=MekanismDissolution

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
wait_ticks() { local n=$1; while [ "$n" -gt 0 ]; do ctl wait 10 >/dev/null; n=$((n - 10)); done; }

chat_once() { # chat_once PREFIX -- FULL_COMMAND_AFTER_SLASH...
    local prefix=$1
    shift 2
    local before after line=""
    before=$(grep -acE "\[CHAT\] $prefix" "$HORIZON_HOME/logs/latest.log" 2>/dev/null || true)
    case "$before" in ''|*[!0-9]*) before=0 ;; esac
    say "$*" >/dev/null
    for _ in $(seq 1 200); do
        ctl wait 4 >/dev/null
        after=$(grep -acE "\[CHAT\] $prefix" "$HORIZON_HOME/logs/latest.log" 2>/dev/null || true)
        case "$after" in ''|*[!0-9]*) after=0 ;; esac
        if [ "$after" -gt "$before" ]; then
            sleep 0.2
            line=$(grep -aE "\[CHAT\] $prefix" "$HORIZON_HOME/logs/latest.log" 2>/dev/null | tail -1 | sed 's/.*\[CHAT\] //' || true)
            printf '%s' "$line"
            return
        fi
    done
    fail "no new '$prefix' answer after /$*"
}
expect_chat() { # expect_chat PREFIX TEXT -- CMD...
    local prefix=$1 want=$2 line
    shift 3
    line=$(chat_once "$prefix" -- "$@")
    echo "  $*: $line"
    case "$line" in
        *"$want"*) ;;
        *) fail "expected /$* to say '$want', got '$line'" ;;
    esac
}
expect_chem() { expect_chat "chemical: " "$1" -- mekanism chemical "${@:3}"; }
expect_fluid() { expect_chat "fluid: " "$1" -- mekanism fluid "${@:3}"; }
expect_side() { expect_chat "side: " "$1" -- mekanism side "${@:3}"; }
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
frozen_window() { # frozen_window X Y Z BLOCK_ID MUST_CONTAIN
    local l1 l2
    l1=$(info_once "$1" "$2" "$3" "$4")
    echo "  window1: $l1"
    ctl wait 60 >/dev/null
    l2=$(info_once "$1" "$2" "$3" "$4")
    echo "  window2: $l2"
    if [ "$SELFTEST" = "dissolution" ]; then
        case "$l2" in
            *"progress 1/100"*) ;;
            *) fail "selftest: expected the dissolution to run with no signal in high mode, but observed '$l2' (frozen: 40000 FE, progress 0/100, acid 1000/10000)" ;;
        esac
    fi
    case "$l1" in
        *"$5"*) ;;
        *) fail "window1 missing '$5': '$l1'" ;;
    esac
    [ "$l1" = "$l2" ] || fail "operation not frozen: window1 '$l1' != window2 '$l2'"
}
DISSOLVE=mekanism:chemical_dissolution_chamber
ACID=mekanism:sulfuric_acid
ORE=minecraft:iron_ore

echo "== D1: dissolution chamber high mode with no signal holds frozen, acid unspent =="
end "setblock 0 64 0 $DISSOLVE" >/dev/null
ctl wait 10 >/dev/null
expect_chat "redstone: " "redstone: mode set to high" -- mekanism redstone high 0 64 0
expect_contains 0 64 0 "$DISSOLVE" "redstone high"
expect_chem "inserted 1000 $ACID into $DISSOLVE (1000/10000)" -- insert 1000 $ACID 0 64 0
end "item replace block 0 64 0 container.0 with minecraft:iron_ore 1" >/dev/null
ctl wait 5 >/dev/null
expect_chat "Energy set to" "Energy set to 40000 FE." -- mekanism energy 40000 0 64 0
frozen_window 0 64 0 "$DISSOLVE" "40000/160000 FE, progress 0/100, input $ORE x1, acid $ACID 1000/10000, output empty 0/10000"
echo "  frozen windows byte-identical parsed (40000 FE held, progress 0/100, acid 1000/10000 unspent)"
expect_chem "holds $ACID 1000/10000 (answered by mekanism)" -- read 0 64 0
echo "  acid tank still holds 1000/10000 parsed after the frozen windows (no per-tick spend while held)"

echo "== D2: disabled (always-active) runs the exact dissolution with no signal =="
expect_chat "redstone: " "redstone: mode set to disabled" -- mekanism redstone disabled 0 64 0
line=$(info_once 0 64 0 "$DISSOLVE")
echo "  info after disabling: $line"
case "$line" in
    *", redstone "*) fail "disabled mode still reported in info: '$line'" ;;
esac
wait_ticks 135
expect_contains 0 64 0 "$DISSOLVE" "0/160000 FE, progress 0/100, input empty x0, acid $ACID 900/10000, output mekanism:dirty_iron 1000/10000"
expect_chem "holds $ACID 900/10000 (answered by mekanism)" -- read 0 64 0
echo "  always-active with no signal ran the exact dissolution (40000 FE spent, iron_ore consumed, dirty_iron 1000/10000 out, acid 1000 -> 900 parsed)"

echo "PASS: redstone modes gate the dissolution chamber exactly (high holds frozen with no signal — progress, energy and acid windows byte-identical, no acid spent — and disabled always runs the exact dissolution)"
