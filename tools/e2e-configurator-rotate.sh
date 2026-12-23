#!/usr/bin/env bash
# Bounded in-game leg for slice 63: the Configurator's ROTATE mode on the
# shipped machines (upstream ItemConfigurator.useOn's ROTATE branch:
# `tileMekanism.setFacing(player.isShiftKeyDown() ? side.getOpposite() : side)`,
# written to the machine's facing block property as Level.setBlockAndUpdate
# does; the pin's route is `set_block_property`). The mode is saved on the
# held stack's `mekanism:configurator_mode` component (upstream's
# CONFIGURATOR_MODE data component), set here through
# `/mekanism configurator mode <mode>` - the harness stand-in for upstream's
# radial menu this port has no screen surface for.
#
# Setup: a smelter at 0,64,0 facing north, a basic chemical tank at 4,64,0 (a
# real mod block entity with no facing property), and the player working
# around the smelter with a mekanism:configurator in hand.
#
# R0 (the saved mode): `/mekanism configurator mode rotate` answers
#    "configurator: mode rotate" and the held stack is still the one item.
# R1 (plain click): `ctl interact 0 64 0 east` from the east side - the block
#    state parses `facing=east` (the clicked side).
# R2 (sneak click): `ctl interact 0 64 0 south --sneak` from the south side -
#    the state parses `facing=north` (the clicked side's opposite).
# R3 (one item, two modes): `/mekanism configurator mode items` then a plain
#    east click leaves facing north and sets the saved eject map east output
#    (slice 62's rule); back to rotate, the next east click moves facing to
#    east and leaves that saved map alone.
# R4 (control): the same rotate clicks on the chemical tank change no block
#    state (it has no facing property and no Configurator click Part).
#
# SELFTEST=rotate inverts R1's read (expects facing=north after the first
# click) and fails with EXIT:1 when the click really rotated the machine -
# the inverted assertion fails exactly because the feature works.
#
# Uses the env block the hosted workflow exports (GAME, CTL, SOCK, E2E_TMP,
# RES, SHOT_DIR) and ends with the `EXIT:<status>` line.
set -euo pipefail
exec 1>&2

GAME=${GAME:?set GAME to the launcher-built horizon-client}
CTL=${CTL:-$(dirname "$GAME")/horizon-ctl}
SOCK=${SOCK:-/tmp/opencode/mekanism-configurator-rotate.sock}
RES=${RES:-${HORIZON_RES:-}}
SELFTEST=${SELFTEST:-0}
export SELFTEST
TMP_ROOT=${E2E_TMP:-/tmp/opencode}
mkdir -p "$TMP_ROOT"
SCRATCH=$(mktemp -d "$TMP_ROOT"/mekanism-configurator-rotate.XXXXXX)
export HORIZON_HOME=$SCRATCH/game
export HORIZON_LAUNCHER_HOME=$SCRATCH/launcher
export XDG_DATA_HOME=$SCRATCH/data
export XDG_CONFIG_HOME=$SCRATCH/config
export HORIZON_NO_AUDIO=1
mkdir -p "$(dirname "$SOCK")" "$XDG_CONFIG_HOME"
rm -f "$SOCK"
WORLD_NOW=MekanismConfiguratorRotate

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
end "tp @s 0.5 64 2.5 180 15" >/dev/null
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
block_state() { ctl block "$1" "$2" "$3" | jq -r '.state // empty'; }
block_data() { ctl command "data get block $1 $2 $3 $4" | jq -r '.chat[0] // ""'; }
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

# Click one face: echo the ctl reply, then let the interaction settle.
# The End's win/credits screen opens after the setup kills the dragon and
# blocks every interact until it is dismissed (slice 63 run 50225581264 read
# "the win screen is open; close it first"), so each click closes first.
click() { # click X Y Z FACE [--sneak]
    local reply
    ctl close >/dev/null 2>&1 || true
    reply=$(ctl interact "$@" 2>&1 | head -c 400 || true)
    echo "  interact $*: $reply"
    ctl wait 5 >/dev/null
}

SMELTER=mekanism:energized_smelter
TANK=mekanism:basic_chemical_tank

echo "== R-setup: the smelter, the tank and the held configurator =="
end "setblock 0 64 0 $SMELTER[facing=north]" >/dev/null
end "setblock 4 64 0 $TANK" >/dev/null
# The End podium's wall torches sit around the exit portal at 0,64,0; clear the
# lines of sight the clicks need (east and south approaches).
end "setblock 1 64 0 minecraft:air" >/dev/null
end "setblock 0 64 1 minecraft:air" >/dev/null
end "setblock 4 64 1 minecraft:air" >/dev/null
ctl wait 5 >/dev/null
end "tp @s 0.5 64 2.5 180 15" >/dev/null
ctl wait 5 >/dev/null
ctl command "clear @s" >/dev/null
ctl command "item replace entity @s hotbar.0 with mekanism:configurator" >/dev/null
ctl wait 5 >/dev/null
ctl select 1 >/dev/null || fail "selecting the configurator in hotbar slot 1 failed"
ctl wait 5 >/dev/null
held=$(ctl inventory | jq -c '.held // empty' 2>/dev/null || true)
echo "  held: $held"
before=$(block_state 0 64 0)
echo "  state(0,64,0) before: $before"
case "$before" in
    *facing=north*) ;;
    *) fail "expected the smelter to start facing north, got '$before'" ;;
esac

echo "== R0: the saved mode on the stack is set to rotate =="
answer=$(mode_once rotate)
echo "  /mekanism configurator mode rotate: $answer"
case "$answer" in
    *"configurator: mode rotate"*) ;;
    *) fail "expected the mode command to answer 'configurator: mode rotate', got '$answer'" ;;
esac
held=$(ctl inventory | jq -c '.held // empty' 2>/dev/null || true)
echo "  held after the mode set: $held"

echo "== R1: a plain rotate click points the machine at the clicked east face =="
end "tp @s 2.5 64 0.5 90 15" >/dev/null
ctl wait 5 >/dev/null
click 0 64 0 east
state=$(block_state 0 64 0)
echo "  state(0,64,0): $state"
if [ "$SELFTEST" = "rotate" ]; then
    case "$state" in
        *facing=north*) echo "  selftest: the first read is still north - the inverted assertion would pass"; exit 0 ;;
    esac
    fail "selftest: the inverted read expected facing=north after the first click, but it read '$state' - the configurator works, so the inverted assertion fails as required"
fi
case "$state" in
    *facing=east*) ;;
    *) fail "expected the smelter to face east after the east click, got '$state'" ;;
esac
shot configurator-rotate

echo "== R2: a sneak rotate click points it at the opposite of the clicked south face =="
end "tp @s 0.5 64 2.5 180 15" >/dev/null
ctl wait 5 >/dev/null
click 0 64 0 south --sneak
state=$(block_state 0 64 0)
echo "  state(0,64,0): $state"
case "$state" in
    *facing=north*) ;;
    *) fail "expected the sneak south click to face north (the opposite), got '$state'" ;;
esac

echo "== R3: one item serves both modes - items cycles the side, rotate moves the facing =="
answer=$(mode_once items)
echo "  /mekanism configurator mode items: $answer"
end "tp @s 2.5 64 0.5 90 15" >/dev/null
ctl wait 5 >/dev/null
click 0 64 0 east
state=$(block_state 0 64 0)
map=$(block_data 0 64 0 machine_eject_sides)
echo "  state(0,64,0): $state"
echo "  data(0,64,0).machine_eject_sides: $map"
case "$state" in
    *facing=north*) ;;
    *) fail "the items mode moved the facing: '$state'" ;;
esac
case "$map" in
    *'east: "output"'*) ;;
    *) fail "expected the items click to set east output, got '$map'" ;;
esac
answer=$(mode_once rotate)
echo "  /mekanism configurator mode rotate: $answer"
click 0 64 0 east
state=$(block_state 0 64 0)
map=$(block_data 0 64 0 machine_eject_sides)
echo "  state(0,64,0): $state"
echo "  data(0,64,0).machine_eject_sides: $map"
case "$state" in
    *facing=east*) ;;
    *) fail "expected the rotate click to face east, got '$state'" ;;
esac
case "$map" in
    *'east: "output"'*) ;;
    *) fail "the rotate click changed the saved eject map: '$map'" ;;
esac

echo "== R4: control - the same rotate clicks on the chemical tank change nothing =="
end "tp @s 4.5 64 2.5 180 15" >/dev/null
ctl wait 5 >/dev/null
tank_before=$(block_state 4 64 0)
echo "  state(4,64,0) before: $tank_before"
click 4 64 0 south
ctl close >/dev/null 2>&1 || true
ctl wait 3 >/dev/null
click 4 64 0 south --sneak
tank_after=$(block_state 4 64 0)
echo "  state(4,64,0) after: $tank_after"
[ "$tank_before" = "$tank_after" ] || fail "the tank's state changed: '$tank_before' -> '$tank_after'"

echo "PASS: the Configurator's saved rotate mode points a machine at the clicked face on a plain click and at its opposite on a sneak click, the same item serves the items mode, and a non-machine block is untouched"
