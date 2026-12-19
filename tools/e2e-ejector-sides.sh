#!/usr/bin/env bash
# Bounded in-game leg for slice 61: the ejector's per-side output configuration
# (upstream's DataType side map - each side is input/output/none per
# transmission; this port saves one shared map, the recorded subset; the
# command is the fallback for upstream's GUI side config, the slice-43/57
# precedent).
#
# Setup: smelters at y=64 facing north, one iron ore in the input slot and
# 20,000 FE - one 200-tick smelt leaves an iron ingot in the output slot
# (slot 2). Chests stand on the south (back) and north (front) faces.
#
# S1 (per-side config): smelter A with `/mekanism eject side south output`
# and `/mekanism eject side north none`, eject on: the south chest parses the
# ingot, the north chest stays empty and A's output slot is empty. Readback:
# the command replies name each mode, `data get block ... machine_eject_sides`
# parses both, and `/mekanism info` names the output side.
# S2 (control, eject off): smelter B with the same sides but eject off keeps
# the ingot, both chests empty.
# S3 (control, side none): smelter C with south none and a chest on the south
# face, eject on: the ingot stays in the machine and the chest stays empty (a
# none side refuses the eject even with a handler on it).
#
# SELFTEST=eject inverts S1's eject (expects the ingot KEPT): FAIL + EXIT:1
# naming what the chest took.
# SELFTEST=eject-sides inverts S1's side rule: it fails only when the north
# (none) chest stayed empty (the feature works), and exits 0 when the north
# chest received the stack (the feature is broken).
#
# Uses the env block the hosted workflow exports (GAME, CTL, SOCK, E2E_TMP,
# RES, SHOT_DIR) and ends with the `EXIT:<status>` line.
set -euo pipefail
exec 1>&2

GAME=${GAME:?set GAME to the launcher-built horizon-client}
CTL=${CTL:-$(dirname "$GAME")/horizon-ctl}
SOCK=${SOCK:-/tmp/opencode/mekanism-ejectorsides.sock}
RES=${RES:-${HORIZON_RES:-}}
SELFTEST=${SELFTEST:-0}
export SELFTEST
TMP_ROOT=${E2E_TMP:-/tmp/opencode}
mkdir -p "$TMP_ROOT"
SCRATCH=$(mktemp -d "$TMP_ROOT"/mekanism-ejectorsides.XXXXXX)
export HORIZON_HOME=$SCRATCH/game
export HORIZON_LAUNCHER_HOME=$SCRATCH/launcher
export XDG_DATA_HOME=$SCRATCH/data
export XDG_CONFIG_HOME=$SCRATCH/config
export HORIZON_NO_AUDIO=1
mkdir -p "$(dirname "$SOCK")" "$XDG_CONFIG_HOME"
rm -f "$SOCK"
WORLD_NOW=MekanismEjectorSides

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
end "tp @s 0.5 64 -5.5 0 15" >/dev/null
for _ in $(seq 1 120); do
    ctl wait 5 >/dev/null
    [ "$(ctl block 0 63 0 | jq -r '.loaded // false')" = true ] && break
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
eject_once() { # eject_once ARGS...
    local before line="" n
    before=$(grep -acE '\[CHAT\] eject: ' "$HORIZON_HOME/logs/latest.log" 2>/dev/null || echo 0)
    say "mekanism eject $*" >/dev/null
    for _ in $(seq 1 150); do
        ctl wait 4 >/dev/null
        n=$(grep -acE '\[CHAT\] eject: ' "$HORIZON_HOME/logs/latest.log" 2>/dev/null || echo 0)
        case "$n" in ''|*[!0-9]*) n=0 ;; esac
        case "$before" in ''|*[!0-9]*) before=0 ;; esac
        if [ "$n" -gt "$before" ]; then
            line=$(grep -aE '\[CHAT\] eject: ' "$HORIZON_HOME/logs/latest.log" | tail -1 | sed 's/.*\[CHAT\] //' || true)
            break
        fi
    done
    printf '%s' "$line"
}
expect_eject() { # expect_eject TEXT -- ARGS...
    local want="$1" line
    shift 2
    line=$(eject_once "$@")
    echo "  eject $*: $line"
    case "$line" in
        *"$want"*) ;;
        *) fail "expected /mekanism eject $* to say '$want', got '$line'" ;;
    esac
}
# The newest `/mekanism info` line for a block id, freshness-guarded.
info_once() { # info_once X Y Z BLOCK_ID
    local before after line=""
    before=$(grep -acE "\[CHAT\] $4: " "$HORIZON_HOME/logs/latest.log" 2>/dev/null || true)
    case "$before" in ''|*[!0-9]*) before=0 ;; esac
    say "mekanism info $1 $2 $3" >/dev/null
    for _ in $(seq 1 40); do
        ctl wait 4 >/dev/null
        after=$(grep -acE "\[CHAT\] $4: " "$HORIZON_HOME/logs/latest.log" 2>/dev/null || true)
        case "$after" in ''|*[!0-9]*) after=0 ;; esac
        if [ "$after" -gt "$before" ]; then
            sleep 0.2
            line=$(grep -aE "\[CHAT\] $4: " "$HORIZON_HOME/logs/latest.log" 2>/dev/null | tail -1 | sed 's/.*\[CHAT\] //' || true)
            break
        fi
    done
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
block_data() { ctl command "data get block $1 $2 $3 $4" | jq -r '.chat[0] // ""'; }
slot_data() { block_data "$1" "$2" "$3" "Items[{Slot:${4}b}]"; }
expect_items() { # expect_items X Y Z NEEDLE
    local line="" ok=0
    for _ in $(seq 1 20); do
        line=$(block_data "$1" "$2" "$3" Items)
        case "$line" in
            *"$4"*) ok=1; break ;;
        esac
        ctl wait 5 >/dev/null
    done
    echo "  data($1,$2,$3).Items: $line"
    [ "$ok" = 1 ] || fail "expected Items at $1,$2,$3 to contain $4, got '$line'"
}
refuse_items() { # refuse_items X Y Z NEEDLE
    local line
    line=$(block_data "$1" "$2" "$3" Items)
    echo "  data($1,$2,$3).Items: $line"
    case "$line" in
        *"$4"*) fail "expected Items at $1,$2,$3 NOT to contain $4, got '$line'" ;;
    esac
}
SMELTER=mekanism:energized_smelter

# One smelter's setup: place it facing north, feed one ore and 20,000 FE,
# and wait out one 200-tick smelt. $1 x, $2 y, $3 z.
setup_smelter() {
    end "setblock $1 $2 $3 $SMELTER[facing=north]" >/dev/null
    ctl wait 10 >/dev/null
    expect_chat "Energy set to" "Energy set to 20000 FE." -- mekanism energy 20000 "$1" "$2" "$3"
    expect_chat "item: " "inserted 1 minecraft:iron_ore" -- mekanism item insert-side up 1 minecraft:iron_ore "$1" "$2" "$3"
    wait_ticks 240
    expect_items "$1" "$2" "$3" iron_ingot
}

echo "== S1: per-side config - south output takes the ingot, north none refuses it =="
setup_smelter 0 64 0
end "setblock 0 64 1 minecraft:chest" >/dev/null
end "setblock 0 64 -1 minecraft:chest" >/dev/null
ctl wait 5 >/dev/null
expect_eject "side south output" -- side south output 0 64 0
expect_eject "side north none" -- side north none 0 64 0
expect_eject "eject: on" -- on 0 64 0
map=$(block_data 0 64 0 machine_eject_sides)
echo "  data(0,64,0).machine_eject_sides: $map"
case "$map" in
    *'south: "output"'*) ;;
    *) fail "expected the saved map to hold south: \"output\", got '$map'" ;;
esac
case "$map" in
    *'north: "none"'*) ;;
    *) fail "expected the saved map to hold north: \"none\", got '$map'" ;;
esac
expect_contains 0 64 0 "$SMELTER" "eject south"
wait_ticks 40
out=$(slot_data 0 64 0 2)
echo "  data(0,64,0).Items[{Slot:2b}]: $out"
if [ "$SELFTEST" = "eject" ]; then
    case "$out" in
        *iron_ingot*) ;;
        *) fail "selftest: expected the eject to leave the smelted stack in the machine, but the output slot is empty (the south chest took it)" ;;
    esac
fi
case "$out" in
    *iron_ingot*) fail "the eject left the smelted stack in the machine's output slot: '$out'" ;;
esac
expect_items 0 64 1 iron_ingot
echo "  south chest parsed the ingot, machine output empty"
if [ "$SELFTEST" = "eject-sides" ]; then
    north=$(block_data 0 64 -1 Items)
    echo "  selftest data(0,64,-1).Items: $north"
    case "$north" in
        *iron_ingot*) echo "  selftest: the north (none) side received the stack - the per-side config is ignored"; exit 0 ;;
    esac
    fail "selftest: the north (none) chest stayed empty, so the per-side config works - the inverted assertion fails as required"
fi
refuse_items 0 64 -1 iron_ingot
echo "  north (none) chest stayed empty"
shot ejector-sides

echo "== S2: control - eject off keeps the output in the machine, both chests empty =="
setup_smelter 0 64 8
end "setblock 0 64 9 minecraft:chest" >/dev/null
end "setblock 0 64 7 minecraft:chest" >/dev/null
ctl wait 5 >/dev/null
expect_eject "side south output" -- side south output 0 64 8
expect_eject "side north none" -- side north none 0 64 8
expect_eject "eject: off" -- off 0 64 8
wait_ticks 40
expect_items 0 64 8 iron_ingot
refuse_items 0 64 9 iron_ingot
refuse_items 0 64 7 iron_ingot
echo "  machine kept the ingot, both chests empty"

echo "== S3: control - a none side refuses the eject even with a chest on it =="
setup_smelter 0 64 16
end "setblock 0 64 17 minecraft:chest" >/dev/null
ctl wait 5 >/dev/null
expect_eject "side south none" -- side south none 0 64 16
expect_eject "eject: on" -- on 0 64 16
wait_ticks 40
expect_items 0 64 16 iron_ingot
refuse_items 0 64 17 iron_ingot
echo "  none side: the ingot stays in the machine, the chest empty"

echo "PASS: the ejector's per-side map pushes a machine's output only into the sides saved output (south chest parsed, north none chest empty, output slot empty) while the eject-off and none-side controls keep theirs"
