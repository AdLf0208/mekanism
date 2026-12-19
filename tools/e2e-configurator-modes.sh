#!/usr/bin/env bash
# Bounded in-game leg for slice 65: the Configurator's configurating modes
# (upstream ItemConfigurator.useOn's configurating branch: CONFIGURATE_FLUIDS,
# CONFIGURATE_CHEMICALS and CONFIGURATE_ENERGY toggle the clicked side in that
# transmission's side config; the mode is saved on the held stack's
# `mekanism:configurator_mode` component, set here through
# `/mekanism configurator mode <mode>` - the harness stand-in for upstream's
# radial menu this port has no screen for).
#
# Setup: a washer at 0,64,0, a basic chemical tank at 4,64,0 (a real mod block
# entity with no Configurator click Part - the control), a smelter at 0,64,4
# for the energy map, and the player working around them with a
# mekanism:configurator in hand.
#
# M0: `/mekanism configurator mode fluids` answers "configurator: mode fluids".
# M1: `/mekanism side fluid east blocked 0 64 0` blocks the washer's east
#     face; `data get block ... side_fluid_blocked` parses [east].
# M2: a fluids-mode click on the east face reopens it (the parsed list loses
#     east); a second click blocks it again (the list parses [east]).
# M3: `/mekanism configurator mode chemicals`, then a chemicals-mode click on
#     the same face adds east to `side_chemical_blocked` and leaves
#     `side_fluid_blocked` alone; a second click clears the chemical list.
# M4: the fluids map really gates: with east blocked, an east-face water
#     insert moves nothing while the west face lands 500; after a fluids click
#     reopens east, its 250 mB insert lands.
# M5 (control): a fluids-mode click on the chemical tank writes no map (it has
#     no Configurator click Part).
# M6 (energy): the smelter's east energy face is blocked by an energy-mode
#     click; a charged cable beside it cannot fill the smelter; after the click
#     reopens the face, the same cable fills it.
#
# SELFTEST=fluid-mode inverts M2's first fluid-list read (it expects east to
# stay blocked) and fails with EXIT:1 when the fluids click really reopened the
# face - the inverted assertion fails exactly because the feature works.
#
# Uses the env block the hosted workflow exports (GAME, CTL, SOCK, E2E_TMP,
# RES, SHOT_DIR) and ends with the `EXIT:<status>` line.
set -euo pipefail
exec 1>&2

GAME=${GAME:?set GAME to the launcher-built horizon-client}
CTL=${CTL:-$(dirname "$GAME")/horizon-ctl}
SOCK=${SOCK:-/tmp/opencode/mekanism-configurator-modes.sock}
RES=${RES:-${HORIZON_RES:-}}
SELFTEST=${SELFTEST:-0}
export SELFTEST
TMP_ROOT=${E2E_TMP:-/tmp/opencode}
mkdir -p "$TMP_ROOT"
SCRATCH=$(mktemp -d "$TMP_ROOT"/mekanism-configurator-modes.XXXXXX)
export HORIZON_HOME=$SCRATCH/game
export HORIZON_LAUNCHER_HOME=$SCRATCH/launcher
export XDG_DATA_HOME=$SCRATCH/data
export XDG_CONFIG_HOME=$SCRATCH/config
export HORIZON_NO_AUDIO=1
mkdir -p "$(dirname "$SOCK")" "$XDG_CONFIG_HOME"
rm -f "$SOCK"
WORLD_NOW=MekanismConfiguratorModes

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
block_data() { ctl command "data get block $1 $2 $3 $4" | jq -r '.chat[0] // ""'; }
fe_at() { # fe_at X Y Z -> the saved energy int at a position (0 if absent)
    local v
    v=$(block_data "$1" "$2" "$3" energy | grep -oE '[0-9]+$' | tail -1)
    echo "${v:-0}"
}
tick_step() { end "tick step 1" >/dev/null; ctl wait 2 >/dev/null; }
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
    chat_once "configurator: " -- mekanism configurator mode "$1"
}
fluid_lines() { grep -acE "\[CHAT\] fluid: " "$HORIZON_HOME/logs/latest.log" 2>/dev/null || true; }
fluid_last() { grep -aE "\[CHAT\] fluid: " "$HORIZON_HOME/logs/latest.log" 2>/dev/null | tail -1 | sed 's/.*\[CHAT\] //' || true; }
fluid_once() { # fluid_once ARGS...
    local ask=("$@") before
    before=$(fluid_lines)
    say "mekanism fluid ${ask[*]}" >/dev/null
    for _ in $(seq 1 150); do
        ctl wait 4 >/dev/null
        if [ "$(fluid_lines)" -gt "$before" ]; then
            sleep 0.2
            fluid_last
            return
        fi
    done
    fail "no new fluid answer after /mekanism fluid ${ask[*]} (last: $(fluid_last))"
}
expect_fluid() { # expect_fluid TEXT -- ARGS...
    local want=$1 line
    shift 2
    line=$(fluid_once "$@")
    echo "  fluid $*: $line"
    case "$line" in
        *"$want"*) ;;
        *) fail "expected /mekanism fluid $* to say '$want', got '$line'" ;;
    esac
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
expect_map() { # expect_map X Y Z TAG WANT|absent
    local line="" ok=0
    for _ in $(seq 1 10); do
        line=$(block_data "$1" "$2" "$3" "$4")
        case "$5" in
            absent) case "$line" in *east*) ;; *) ok=1; break ;; esac ;;
            *) case "$line" in *"$5"*) ok=1; break ;; esac ;;
        esac
        ctl wait 5 >/dev/null
    done
    echo "  data($1,$2,$3).$4: $line"
    [ "$ok" = 1 ] || fail "expected $4 at $1,$2,$3 to contain '$5', got '$line'"
}

WASHER=mekanism:chemical_washer
SMELTER=mekanism:energized_smelter
TANK=mekanism:basic_chemical_tank
CABLE=mekanism:basic_universal_cable
CUBE=mekanism:basic_energy_cube

echo "== M-setup: the washer, the tank, the smelter and the held configurator =="
end "setblock 0 64 0 $WASHER" >/dev/null
end "setblock 4 64 0 $TANK" >/dev/null
end "setblock 0 64 4 $SMELTER[facing=north]" >/dev/null
# The End podium's wall torches sit around the exit portal at 0,64,0; clear
# the lines of sight the clicks need (east and north approaches).
end "setblock 1 64 0 minecraft:air" >/dev/null
end "setblock 0 64 1 minecraft:air" >/dev/null
end "setblock 1 64 4 minecraft:air" >/dev/null
end "setblock 0 64 5 minecraft:air" >/dev/null
ctl wait 5 >/dev/null
end "tp @s 2.5 64 0.5 90 15" >/dev/null
ctl wait 5 >/dev/null
ctl command "clear @s" >/dev/null
ctl command "item replace entity @s hotbar.0 with mekanism:configurator" >/dev/null
ctl wait 5 >/dev/null
ctl select 1 >/dev/null || fail "selecting the configurator in hotbar slot 1 failed"
ctl wait 5 >/dev/null
held=$(ctl inventory | jq -c '.held // empty' 2>/dev/null || true)
echo "  held: $held"

echo "== M0: the saved mode on the stack is set to fluids =="
answer=$(mode_once fluids)
echo "  /mekanism configurator mode fluids: $answer"
case "$answer" in
    *"configurator: mode fluids"*) ;;
    *) fail "expected the mode command to answer 'configurator: mode fluids', got '$answer'" ;;
esac

echo "== M1: the washer's east fluid face starts blocked =="
expect_chat "side: " "side: fluid east blocked" -- mekanism side fluid east blocked 0 64 0
expect_map 0 64 0 side_fluid_blocked east

echo "== M2: a fluids-mode click reopens east; a second click blocks it again =="
click 0 64 0 east
line=$(block_data 0 64 0 side_fluid_blocked)
echo "  data(0,64,0).side_fluid_blocked: $line"
if [ "$SELFTEST" = fluid-mode ]; then
    case "$line" in
        *east*) echo "  selftest: east stayed blocked - the inverted assertion would pass"; exit 0 ;;
    esac
    fail "selftest: the inverted read expected east to stay blocked, but the fluids-mode click reopened it - the FLUIDS mode works, so the inverted assertion fails as required"
fi
case "$line" in
    *east*) fail "the fluids-mode click left east blocked: $line" ;;
esac
click 0 64 0 east
expect_map 0 64 0 side_fluid_blocked east
echo "  the second fluids click cycled east back to blocked"

echo "== M3: the chemicals mode writes its own map and leaves the fluid map =="
answer=$(mode_once chemicals)
echo "  /mekanism configurator mode chemicals: $answer"
case "$answer" in
    *"configurator: mode chemicals"*) ;;
    *) fail "expected the mode command to answer 'configurator: mode chemicals', got '$answer'" ;;
esac
click 0 64 0 east
expect_map 0 64 0 side_chemical_blocked east
expect_map 0 64 0 side_fluid_blocked east
echo "  the chemicals click added east to the chemical map and the fluid map is untouched"
click 0 64 0 east
line=$(block_data 0 64 0 side_chemical_blocked)
echo "  data(0,64,0).side_chemical_blocked after the second click: $line"
case "$line" in
    *east*) fail "the second chemicals click left east in the chemical map: $line" ;;
esac

echo "== M4: the fluids map gates the washer's east insert (west still lands) =="
answer=$(mode_once fluids)
echo "  /mekanism configurator mode fluids: $answer"
expect_fluid "inserted 0 minecraft:water" -- insert-side east 1000 0 64 0
expect_fluid "inserted 500 minecraft:water" -- insert-side west 500 0 64 0
click 0 64 0 east
expect_map 0 64 0 side_fluid_blocked absent
expect_fluid "inserted 250 minecraft:water" -- insert-side east 250 0 64 0
echo "  blocked east moved nothing, open west landed 500, reopened east landed 250"
shot configurator-modes

echo "== M5: control - a fluids click on the chemical tank writes no map =="
click 4 64 0 west
ctl close >/dev/null 2>&1 || true
line=$(block_data 4 64 0 side_fluid_blocked)
echo "  data(4,64,0).side_fluid_blocked: $line"
case "$line" in
    *east*|*west*) fail "the tank click wrote a fluid map: $line" ;;
esac

echo "== M6: the energy mode blocks the smelter's east energy face =="
answer=$(mode_once energy)
echo "  /mekanism configurator mode energy: $answer"
case "$answer" in
    *"configurator: mode energy"*) ;;
    *) fail "expected the mode command to answer 'configurator: mode energy', got '$answer'" ;;
esac
end "tp @s 2.5 64 4.5 90 15" >/dev/null
ctl wait 5 >/dev/null
click 0 64 4 east
expect_map 0 64 4 side_energy_blocked east
end "tp @s 4.5 64 6.5 180 15" >/dev/null
end "setblock 1 64 4 $CABLE" >/dev/null
end "setblock 2 64 4 $CUBE" >/dev/null
expect_chat "Energy set to" "Energy set to 8000 FE." -- mekanism energy 8000 2 64 4
end "tick freeze" >/dev/null
for _ in 1 2 3 4; do tick_step; done
blocked_fe=$(fe_at 0 64 4)
cable_fe=$(fe_at 1 64 4)
echo "  blocked east: smelter $blocked_fe FE, cable $cable_fe FE"
[ "$blocked_fe" = 0 ] || fail "the blocked east energy face let $blocked_fe FE into the smelter"
[ "$cable_fe" -gt 0 ] || fail "the cable beside the blocked face holds no energy ($cable_fe) - the setup never charged it"
end "setblock 1 64 4 minecraft:air" >/dev/null
end "tp @s 2.5 64 4.5 90 15" >/dev/null
ctl wait 5 >/dev/null
click 0 64 4 east
expect_map 0 64 4 side_energy_blocked absent
end "tp @s 4.5 64 6.5 180 15" >/dev/null
end "setblock 1 64 4 $CABLE" >/dev/null
expect_chat "Energy set to" "Energy set to 8000 FE." -- mekanism energy 8000 2 64 4
for _ in 1 2 3 4 5 6; do tick_step; done
open_fe=$(fe_at 0 64 4)
echo "  reopened east: smelter $open_fe FE"
[ "$open_fe" -gt 0 ] || fail "the reopened east energy face moved no energy into the smelter"
end "tick unfreeze" >/dev/null
ctl wait 6 >/dev/null

echo "== M7: the heat mode is refused by name (no heat capability at this pin) =="
answer=$(mode_once heat)
echo "  /mekanism configurator mode heat: $answer"
case "$answer" in
    *"unknown mode heat"*) ;;
    *) fail "expected the heat mode to be refused as unknown, got '$answer'" ;;
esac

echo "PASS: the Configurator's fluids, chemicals and energy modes toggle exactly one face of exactly one transmission's saved map (the fluid map reopens and re-blocks east, the chemical click writes its own map and leaves the fluid one, the blocked fluid face moves no water while the open west face lands 500 and the reopened east face 250, a block with no Configurator part is untouched, and the blocked energy face refuses a charged cable's FE that the reopened face accepts), while the heat mode is refused by name because the pin has no heat capability"
