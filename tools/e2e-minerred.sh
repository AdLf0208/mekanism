#!/usr/bin/env bash
# Bounded in-game leg for slice 54: redstone control modes on the Digital
# Miner (command fallback for upstream's GUI tab - the pin has no
# custom-screen surface, slice 43 gate verdict). The gate sits after the
# saved reads and before the cadence branch, the scan, the energy
# check/spend and the mining action, so a frozen miner holds everything:
# buffer, attempt counter, whitelist and output slots are part of the
# frozen proof, and the whitelisted ore is parsed still standing.
#
# Setup mirrors the slice-42 digital-miner leg: a miner at 0,64,0 with
# radius 2 and a one-id whitelist (minecraft:iron_ore), 5,000 FE in its
# buffer, one whitelisted iron ore at 2,64,0 and a non-whitelisted
# diamond ore at 1,64,1 inside the radius.
#
# R1 (high/no signal): the miner HOLDS - two info windows 60 ticks apart
# are byte-identical (5,000 FE, counter held, whitelist parsed, output
# empty, redstone high) and the whitelisted ore still stands.
# R2 (disabled/no signal): always-active resumes the cadence and mines the
# whitelisted ore, spending exactly 1,000 FE (5,000 -> 4,000) with the
# drop in an output slot; the non-whitelisted diamond ore is untouched.
#
# SELFTEST=minerred flips R1's frozen assertion (expects the ore to have
# been mined): FAIL + EXIT:1 naming the observed window.
#
# Uses the env block the hosted workflow exports (GAME, CTL, SOCK,
# E2E_TMP, RES) and ends with the `EXIT:<status>` line.
set -euo pipefail
exec 1>&2

PORT=$(cd "$(dirname "$0")/.." && pwd)
GAME=${GAME:?set GAME to the launcher-built horizon-client}
CTL=${CTL:-$(dirname "$GAME")/horizon-ctl}
SOCK=${SOCK:-/tmp/opencode/mekanism-minerred.sock}
RES=${RES:-${HORIZON_RES:-}}
SELFTEST=${SELFTEST:-0}
export SELFTEST
TMP_ROOT=${E2E_TMP:-/tmp/opencode}
mkdir -p "$TMP_ROOT"
SCRATCH=$(mktemp -d "$TMP_ROOT"/mekanism-minerred.XXXXXX)
export HORIZON_HOME=$SCRATCH/game
export HORIZON_LAUNCHER_HOME=$SCRATCH/launcher
export XDG_DATA_HOME=$SCRATCH/data
export XDG_CONFIG_HOME=$SCRATCH/config
export HORIZON_NO_AUDIO=1
mkdir -p "$(dirname "$SOCK")" "$XDG_CONFIG_HOME"
rm -f "$SOCK"
WORLD_NOW=MekanismMinerRed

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
end "tp @s 0.5 64 3.5 180 15" >/dev/null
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
# Screenshots are part of this same leg (owner ruling 2026-12-16): the
# hosted workflow exports SHOT_DIR and mirrors the frames for read-open.
shot() { # shot NAME
    [ -n "${SHOT_DIR:-}" ] || return 0
    mkdir -p "$SHOT_DIR"
    if ctl screenshot "$SHOT_DIR/$1.png" >/dev/null 2>&1; then
        echo "  screenshot: $SHOT_DIR/$1.png"
    else
        echo "  screenshot $1 failed (no frame)"
    fi
}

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
miner_once() { # miner_once ARGS...
    local before line="" n
    before=$(grep -acE '\[CHAT\] miner: ' "$HORIZON_HOME/logs/latest.log" 2>/dev/null || echo 0)
    say "mekanism miner $*" >/dev/null
    for _ in $(seq 1 150); do
        ctl wait 4 >/dev/null
        n=$(grep -acE '\[CHAT\] miner: ' "$HORIZON_HOME/logs/latest.log" 2>/dev/null || echo 0)
        case "$n" in ''|*[!0-9]*) n=0 ;; esac
        case "$before" in ''|*[!0-9]*) before=0 ;; esac
        if [ "$n" -gt "$before" ]; then
            line=$(grep -aE '\[CHAT\] miner: ' "$HORIZON_HOME/logs/latest.log" | tail -1 | sed 's/.*\[CHAT\] //' || true)
            break
        fi
    done
    printf '%s' "$line"
}
expect_miner() { # expect_miner TEXT -- ARGS...
    local want="$1" line
    shift 2
    line=$(miner_once "$@")
    echo "  miner $*: $line"
    case "$line" in
        *"$want"*) ;;
        *) fail "expected /mekanism miner $* to say '$want', got '$line'" ;;
    esac
}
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
block_name() { ctl block "$1" "$2" "$3" | jq -r '.name // .block // empty'; }
fe_at() {
    local v line
    line=$(ctl command "data get block $1 $2 $3 energy" | jq -r '.chat[0] // ""')
    v=$(printf '%s' "$line" | grep -oE '[0-9]+$' | tail -1)
    echo "${v:-0}"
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
frozen_window() { # frozen_window X Y Z BLOCK_ID MUST_CONTAIN
    local l1 l2
    l1=$(info_once "$1" "$2" "$3" "$4")
    echo "  window1: $l1"
    ctl wait 60 >/dev/null
    l2=$(info_once "$1" "$2" "$3" "$4")
    echo "  window2: $l2"
    if [ "$SELFTEST" = "minerred" ]; then
        case "$l2" in
            *"output minecraft:raw_iron x1"*) ;;
            *) fail "selftest: expected the mining to run with no signal in high mode, but observed '$l2' (frozen: 5000 FE held, counter held, whitelisted ore untouched, output empty)" ;;
        esac
    fi
    case "$l1" in
        *"$5"*) ;;
        *) fail "window1 missing '$5': '$l1'" ;;
    esac
    [ "$l1" = "$l2" ] || fail "miner not frozen: window1 '$l1' != window2 '$l2'"
}
MINER=mekanism:digital_miner

echo "== R1: miner high mode with no signal holds frozen (buffer, counter, whitelist and output windows parsed identical, whitelisted ore untouched) =="
end "setblock 0 64 0 $MINER" >/dev/null
ctl wait 10 >/dev/null
expect_miner "miner: radius set to 2" -- radius 2 0 64 0
expect_miner "miner: whitelist add minecraft:iron_ore (1 entries: minecraft:iron_ore)" -- whitelist add minecraft:iron_ore 0 64 0
expect_chat "redstone: " "redstone: mode set to high" -- mekanism redstone high 0 64 0
expect_chat "Energy set to" "Energy set to 5000 FE." -- mekanism energy 5000 0 64 0
end "setblock 2 64 0 minecraft:iron_ore" >/dev/null
end "setblock 1 64 1 minecraft:diamond_ore" >/dev/null
ctl wait 5 >/dev/null
frozen_window 0 64 0 "$MINER" "5000/50000 FE"
[ "$(block_name 2 64 0)" = "minecraft:iron_ore" ] || fail "the whitelisted iron ore at 2,64,0 was mined while held (now $(block_name 2 64 0))"
[ "$(block_name 1 64 1)" = "minecraft:diamond_ore" ] || fail "the non-whitelisted diamond ore at 1,64,1 was touched while held (now $(block_name 1 64 1))"
echo "  frozen windows byte-identical parsed (5,000 FE held, counter held, whitelist parsed, output empty) and the whitelisted ore still stands"
shot minerred-frozen

echo "== R2: disabled (always-active) resumes and mines the whitelisted ore for exactly 1,000 FE =="
expect_chat "redstone: " "redstone: mode set to disabled" -- mekanism redstone disabled 0 64 0
wait_ticks 240
[ "$(block_name 2 64 0)" = "minecraft:air" ] || fail "the whitelisted iron ore at 2,64,0 was not mined after disabling (still $(block_name 2 64 0))"
[ "$(block_name 1 64 1)" = "minecraft:diamond_ore" ] || fail "the non-whitelisted diamond ore at 1,64,1 was mined (now $(block_name 1 64 1))"
[ "$(fe_at 0 64 0)" = 4000 ] || fail "the miner did not spend exactly 1000 FE for one block (buffer $(fe_at 0 64 0) of 5000)"
items_line=$(block_data 0 64 0 Items)
echo "  data(0,64,0).Items: $items_line"
case "$items_line" in
    *raw_iron*) ;;
    *) fail "the mined drop is not in the output slots parsed: $items_line" ;;
esac
echo "  always-active with no signal mined the whitelisted ore (buffer 5000 -> 4000 parsed = exactly 1000 FE, drop in slots parsed, diamond ore untouched)"
shot minerred-mined

echo "PASS: redstone modes gate the Digital Miner exactly (high holds frozen with no signal - buffer, counter, whitelist and output windows byte-identical and the whitelisted ore untouched - and disabled mines the whitelisted ore for exactly 1,000 FE with its drop in the output slots, the non-whitelisted ore untouched)"
