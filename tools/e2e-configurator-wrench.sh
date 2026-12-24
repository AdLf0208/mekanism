#!/usr/bin/env bash
# Bounded in-game leg for slice 66: the Configurator's WRENCH mode (upstream
# ConfiguratorMode.WRENCH through TileEntityMekanism.tryWrench's dismantle
# branch: the machine's own drops are rolled and the block is removed; the
# mode is saved on the held stack's `mekanism:configurator_mode` component,
# set here through `/mekanism configurator mode wrench` - the harness
# stand-in for upstream's radial menu this port has no screen for).
#
# Setup: three smelters at x=0, 4 and 8 (y=64, z=0, facing north), a hopper
# under each south drop cell (x,63,1) as the drop oracle (only item entities
# can enter it), and the player working around them with a
# mekanism:configurator in hand. The click is made from 4.5 blocks out so the
# player's pickup area (its box inflated by 1) cannot reach the drops.
#
# W0: `/mekanism configurator mode wrench` answers "configurator: mode wrench".
# W1: one ore in the smelter at 0,64,0, no energy: the plain wrench click
#     dismantles it - `ctl block` parses air and the hopper parses exactly one
#     energized_smelter.
# W2: the sneak click (the item route vanilla hands to the item) dismantles
#     the smelter at 4,64,0 the same way.
# W3 (control, items mode): the identical smelter at 8,64,0 stays standing and
#     its hopper gains nothing.
#
# SELFTEST=wrench inverts W1's first block read (it expects the smelter to
# stand) and fails with EXIT:1 when the wrench click really dismantled it -
# the inverted assertion fails exactly because the feature works.
#
# Uses the env block the hosted workflow exports (GAME, CTL, SOCK, E2E_TMP,
# RES, SHOT_DIR) and ends with the `EXIT:<status>` line.
set -euo pipefail
exec 1>&2

GAME=${GAME:?set GAME to the launcher-built horizon-client}
CTL=${CTL:-$(dirname "$GAME")/horizon-ctl}
SOCK=${SOCK:-/tmp/opencode/mekanism-configurator-wrench.sock}
RES=${RES:-${HORIZON_RES:-}}
SELFTEST=${SELFTEST:-0}
export SELFTEST
TMP_ROOT=${E2E_TMP:-/tmp/opencode}
mkdir -p "$TMP_ROOT"
SCRATCH=$(mktemp -d "$TMP_ROOT"/mekanism-configurator-wrench.XXXXXX)
export HORIZON_HOME=$SCRATCH/game
export HORIZON_LAUNCHER_HOME=$SCRATCH/launcher
export XDG_DATA_HOME=$SCRATCH/data
export XDG_CONFIG_HOME=$SCRATCH/config
export HORIZON_NO_AUDIO=1
mkdir -p "$(dirname "$SOCK")" "$XDG_CONFIG_HOME"
rm -f "$SOCK"
WORLD_NOW=MekanismConfiguratorWrench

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
end "tp @s 0.5 64 4.5 180 15" >/dev/null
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
block_data() { ctl command "data get block $1 $2 $3 $4" | jq -r '.chat[0] // ""'; }
block_at() { ctl block "$1" "$2" "$3" | jq -r '.name // .block // empty'; }
# One /mekanism command whose chat answer is waited for by its prefix.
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
            break
        fi
    done
    printf '%s' "$line"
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
mode_once() { # mode_once MODE - set the held configurator's mode, echo its answer
    local before after line="" tag="configurator: "
    before=$(grep -acF "[CHAT] $tag" "$HORIZON_HOME/logs/latest.log" 2>/dev/null || true)
    case "$before" in ''|*[!0-9]*) before=0 ;; esac
    say "mekanism configurator mode $1" >/dev/null
    for _ in $(seq 1 40); do
        ctl wait 4 >/dev/null
        after=$(grep -acF "[CHAT] $tag" "$HORIZON_HOME/logs/latest.log" 2>/dev/null || true)
        case "$after" in ''|*[!0-9]*) after=0 ;; esac
        if [ "$after" -gt "$before" ]; then
            sleep 0.2
            line=$(grep -aF "[CHAT] $tag" "$HORIZON_HOME/logs/latest.log" 2>/dev/null | tail -1 | sed 's/.*\[CHAT\] //' || true)
            break
        fi
    done
    printf '%s' "$line"
}
# Click one face: echo the ctl reply, then let the interaction settle. The
# End's win screen blocks every interact until dismissed (slice 63).
click() { # click X Y Z FACE [--sneak]
    local reply
    ctl close >/dev/null 2>&1 || true
    reply=$(ctl interact "$@" 2>&1 | head -c 400 || true)
    echo "  interact $*: $reply"
    ctl wait 5 >/dev/null
}
expect_machine() { # expect_machine X Y Z NEEDLE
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
hopper_items() { block_data "$1" 63 1 Items; }
# Count NEEDLE in HAY, 0 when absent: the `|| true` keeps pipefail from
# aborting the script on grep's no-match exit 1 (an empty hopper is expected).
count_of() { printf '%s' "$2" | grep -o -- "$1" | wc -l || true; }
# Wait up to 100 ticks for the hopper under X's drop cell to hold exactly one
# smelter item of count 1.
expect_one_smelter() { # expect_one_smelter X
    local line="" n=0
    for _ in $(seq 1 20); do
        line=$(hopper_items "$1")
        n=$(count_of "$SMELTER" "$line")
        [ "$n" -eq 1 ] && break
        ctl wait 5 >/dev/null
    done
    echo "  hopper($1,63,1).Items: $line"
    [ "$n" -eq 1 ] || fail "expected exactly one $SMELTER in the hopper at $1,63,1, got $n: '$line'"
    printf '%s' "$line" | grep -Eq "count: 1, Slot: [0-9]+b, id: \"$SMELTER\"" \
        || fail "expected the hopper's smelter stack to be a single item: '$line'"
}
expect_no_smelter() { # expect_no_smelter X
    local line n
    line=$(hopper_items "$1")
    n=$(count_of "$SMELTER" "$line")
    echo "  hopper($1,63,1).Items: $line"
    [ "$n" -eq 0 ] || fail "expected no $SMELTER in the hopper at $1,63,1, got $n: '$line'"
}

SMELTER=mekanism:energized_smelter

echo "== W-setup: three smelters, three drop hoppers and the held configurator =="
for x in 0 4 8; do
    end "setblock $x 64 0 $SMELTER[facing=north]" >/dev/null
    # The hopper under the drop cell is the oracle: only item entities can enter it.
    end "setblock $x 63 1 minecraft:hopper" >/dev/null
done
# The End podium's wall torches sit around the exit portal; clear the drop-cell
# row so the click rays are unobstructed (slice 62's lesson, re-measured here:
# run 50744850351 read "minecraft:wall_torch at [0, 64, 1] is in the way").
end "fill -1 64 1 9 64 1 minecraft:air" >/dev/null
ctl wait 5 >/dev/null
for x in 0 4 8; do
    [ "$(block_at "$x" 64 0)" = "$SMELTER" ] || fail "expected a smelter at $x,64,0, got '$(block_at "$x" 64 0)'"
done
ctl command "clear @s" >/dev/null
ctl command "item replace entity @s hotbar.0 with mekanism:configurator" >/dev/null
ctl wait 5 >/dev/null
ctl select 1 >/dev/null || fail "selecting the configurator in hotbar slot 1 failed"
ctl wait 5 >/dev/null
held=$(ctl inventory | jq -c '.held // empty' 2>/dev/null || true)
echo "  held: $held"

echo "== W0: the saved mode on the stack is set to wrench =="
answer=$(mode_once wrench)
echo "  /mekanism configurator mode wrench: $answer"
case "$answer" in
    *"configurator: mode wrench"*) ;;
    *) fail "expected the mode command to answer 'configurator: mode wrench', got '$answer'" ;;
esac

echo "== W1: one ore, no energy - the wrench click dismantles the machine =="
expect_chat "item: " "inserted 1 minecraft:iron_ore" -- mekanism item insert-side up 1 minecraft:iron_ore 0 64 0
expect_machine 0 64 0 iron_ore
end "tp @s 0.5 64 4.5 180 15" >/dev/null
ctl wait 5 >/dev/null
click 0 64 0 south
name=$(block_at 0 64 0)
echo "  block(0,64,0) after the wrench click: $name"
if [ "$SELFTEST" = wrench ]; then
    if [ "$name" = "minecraft:air" ]; then
        fail "selftest: the inverted read expected the smelter to stand, but the wrench click dismantled it - the WRENCH mode works, so the inverted assertion fails as required"
    fi
    echo "  selftest: the smelter stood - the inverted assertion would pass"
    exit 0
fi
[ "$name" = "minecraft:air" ] || fail "the wrench click left the smelter standing: '$name'"
expect_one_smelter 0
shot configurator-wrench

echo "== W2: the sneak click (the item route) dismantles too =="
expect_chat "item: " "inserted 1 minecraft:iron_ore" -- mekanism item insert-side up 1 minecraft:iron_ore 4 64 0
expect_machine 4 64 0 iron_ore
end "tp @s 4.5 64 4.5 180 15" >/dev/null
ctl wait 5 >/dev/null
click 4 64 0 south --sneak
name=$(block_at 4 64 0)
echo "  block(4,64,0) after the wrench sneak click: $name"
[ "$name" = "minecraft:air" ] || fail "the wrench sneak click left the smelter standing: '$name'"
expect_one_smelter 4

echo "== W3: control - an items-mode click leaves the identical smelter standing =="
answer=$(mode_once items)
echo "  /mekanism configurator mode items: $answer"
expect_chat "item: " "inserted 1 minecraft:iron_ore" -- mekanism item insert-side up 1 minecraft:iron_ore 8 64 0
expect_machine 8 64 0 iron_ore
end "tp @s 8.5 64 4.5 180 15" >/dev/null
ctl wait 5 >/dev/null
click 8 64 0 south
name=$(block_at 8 64 0)
echo "  block(8,64,0) after the items click: $name"
[ "$name" = "$SMELTER" ] || fail "the items-mode click removed the smelter: '$name'"
expect_no_smelter 8

echo "PASS: the Configurator's wrench mode dismantles the clicked machine into its own drops (the plain click on 0,64,0 and the sneak click on 4,64,0 both leave the block air and put exactly one energized_smelter in the hopper under the clicked drop cell), while an items-mode click on an identical smelter leaves it standing and drops nothing"
