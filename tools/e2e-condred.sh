#!/usr/bin/env bash
# Bounded in-game leg for slice 52: redstone control modes on the rotary
# Condensentrator (command fallback for upstream's GUI tab — the pin
# has no custom-screen surface, slice 43 gate verdict). The gate sits
# before the energy-slot drain, the directional process tick and the gas
# push, in BOTH modes, so a frozen condensentrator spends nothing and
# pushes nothing: energy, progress, water and gas are part of the
# frozen proof, and the neighbour tank is preloaded so "untouched" is
# parsed, not just empty.
#
# Setup mirrors the slice-19 condensentrator leg: exactly one
# operation's 50 FE in the buffer, 1000 mB of water, and a neighbour
# tank holding 3 water vapour (1,64,0). The default direction
# (decondensentrating) turns water into vapour and pushes it out.
#
# R1 (high/no signal): the condensentrator HOLDS — two info windows
# 60 ticks apart are byte-identical (50 FE, progress 0/1, water
# 1000/10000 mB, gas 0/10000), and the neighbour tank still holds its
# preloaded vapour parsed (nothing pushed).
# R2 (disabled/no signal): always-active runs the exact condensing row
# in its one tick (0 FE, water 999/10000, gas pushed out, neighbour
# tank 3+1=4/64000).
#
# SELFTEST=condred flips R1's frozen assertion (expects the operation
# to run): FAIL + EXIT:1 naming the observed window.
#
# Uses the env block the hosted workflow exports (GAME, CTL, SOCK,
# E2E_TMP, RES) and ends with the `EXIT:<status>` line.
set -euo pipefail
exec 1>&2

PORT=$(cd "$(dirname "$0")/.." && pwd)
GAME=${GAME:?set GAME to the launcher-built horizon-client}
CTL=${CTL:-$(dirname "$GAME")/horizon-ctl}
SOCK=${SOCK:-/tmp/opencode/mekanism-condred.sock}
RES=${RES:-${HORIZON_RES:-}}
SELFTEST=${SELFTEST:-0}
export SELFTEST
TMP_ROOT=${E2E_TMP:-/tmp/opencode}
mkdir -p "$TMP_ROOT"
SCRATCH=$(mktemp -d "$TMP_ROOT"/mekanism-condred.XXXXXX)
export HORIZON_HOME=$SCRATCH/game
export HORIZON_LAUNCHER_HOME=$SCRATCH/launcher
export XDG_DATA_HOME=$SCRATCH/data
export XDG_CONFIG_HOME=$SCRATCH/config
export HORIZON_NO_AUDIO=1
mkdir -p "$(dirname "$SOCK")" "$XDG_CONFIG_HOME"
rm -f "$SOCK"
WORLD_NOW=MekanismCondRed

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
block_data() { ctl command "data get block $1 $2 $3 $4" | jq -r '.chat[0] // ""'; }
expect_saved() { # expect_saved X Y Z PATH VALUE
    local line="" ok=0
    for _ in $(seq 1 20); do
        line=$(block_data "$1" "$2" "$3" "$4")
        case "$line" in
            *"block data: $5"*) ok=1; break ;;
        esac
        ctl wait 5 >/dev/null
    done
    echo "  data($1,$2,$3).$4: $line"
    [ "$ok" = 1 ] || fail "expected saved $4 $5 at $1,$2,$3, got '$line'"
}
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
    if [ "$SELFTEST" = "condred" ]; then
        case "$l2" in
            *"0/20000 FE, progress 0/1, water 999/10000 mB"*) ;;
            *) fail "selftest: expected the condensing to run with no signal in high mode, but observed '$l2' (frozen: 50 FE, progress 0/1, water 1000/10000 mB, gas empty)" ;;
        esac
    fi
    case "$l1" in
        *"$5"*) ;;
        *) fail "window1 missing '$5': '$l1'" ;;
    esac
    [ "$l1" = "$l2" ] || fail "operation not frozen: window1 '$l1' != window2 '$l2'"
}
CONDENSENTRATOR=mekanism:rotary_condensentrator
TANK=mekanism:basic_chemical_tank
VAPOUR=mekanism:water_vapor

echo "== R1: condensentrator high mode with no signal holds frozen, energy/progress/water/gas windows and neighbour untouched =="
end "setblock 0 64 0 $CONDENSENTRATOR" >/dev/null
end "setblock 1 64 0 $TANK" >/dev/null
ctl wait 10 >/dev/null
expect_chat "redstone: " "redstone: mode set to high" -- mekanism redstone high 0 64 0
expect_contains 0 64 0 "$CONDENSENTRATOR" "redstone high"
expect_chat "Energy set to" "Energy set to 50 FE." -- mekanism energy 50 0 64 0
expect_fluid "inserted 1000 minecraft:water into $CONDENSENTRATOR (1000/10000)" -- insert 1000 0 64 0
expect_chem "inserted 3 $VAPOUR into $TANK (3/64000)" -- insert 3 $VAPOUR 1 64 0
frozen_window 0 64 0 "$CONDENSENTRATOR" "50/20000 FE, progress 0/1, water 1000/10000 mB, gas empty 0/10000"
echo "  frozen windows byte-identical parsed (50 FE held, progress 0/1, water 1000/10000 mB spent nothing, gas tank empty — nothing made)"
expect_chem "holds $VAPOUR 3/64000 (answered by mekanism)" -- read 1 64 0
echo "  the neighbouring tank still holds its preloaded vapour parsed after the frozen windows (no push while held)"

echo "== R2: disabled (always-active) runs the exact condensing row with no signal =="
expect_chat "redstone: " "redstone: mode set to disabled" -- mekanism redstone disabled 0 64 0
line=$(info_once 0 64 0 "$CONDENSENTRATOR")
echo "  info after disabling: $line"
case "$line" in
    *", redstone "*) fail "disabled mode still reported in info: '$line'" ;;
esac
wait_ticks 40
expect_contains 0 64 0 "$CONDENSENTRATOR" "0/20000 FE, progress 0/1, water 999/10000 mB, gas empty 0/10000"
expect_chem "holds $VAPOUR 4/64000 (answered by mekanism)" -- read 1 64 0
expect_saved 1 64 0 amount 4
echo "  always-active with no signal ran the exact condensing row in one tick (50 FE spent, 1 mB water spent, 1 vapour pushed onto the neighbour tank (3+1=4), machine gas tank pushed empty parsed)"

echo "PASS: redstone modes gate the rotary condensentrator exactly (high holds frozen with no signal — energy, progress, water and gas windows byte-identical and the neighbouring tank untouched — and disabled always runs the exact condensing row, spent buffers and pushed vapour parsed)"
