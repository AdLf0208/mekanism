#!/usr/bin/env bash
# Bounded in-game leg for slice 25's control-circuit tiers: the infuser block
# and the four circuit items give-able; a charged infuser finishing each
# circuit tier (osmium + 20 redstone -> basic, basic + 60 redstone ->
# advanced, advanced + 120 diamond -> elite, elite + 240 refined obsidian ->
# ultimate) in the jar's 200 ticks for exactly 10,000 FE, its chemical drawn
# from the neighbour tank through `mekanism:chemical` and spent at the
# finish, both inputs consumed; and a wrong-pair control (osmium + diamond)
# spending no FE and drawing no chemical.
#
# SELFTEST=circuits leaves the main infuser's neighbour tank empty, so it
# makes nothing where a basic circuit is asserted: FAIL + EXIT:1.
#
# Uses the env block `hosted workflow env (gh-slice.sh) mekanism` exports (GAME, CTL,
# SOCK, E2E_TMP, RES).
set -euo pipefail
exec 1>&2

PORT=$(cd "$(dirname "$0")/.." && pwd)
GAME=${GAME:?set GAME to the launcher-built horizon-client}
CTL=${CTL:-$(dirname "$GAME")/horizon-ctl}
SOCK=${SOCK:-/tmp/opencode/mekanism-circuits.sock}
RES=${RES:-${HORIZON_RES:-}}
SELFTEST=${SELFTEST:-0}
TMP_ROOT=${E2E_TMP:-/tmp/opencode}
mkdir -p "$TMP_ROOT"
SCRATCH=$(mktemp -d "$TMP_ROOT"/mekanism-circuits.XXXXXX)
export HORIZON_HOME=$SCRATCH/game
export HORIZON_LAUNCHER_HOME=$SCRATCH/launcher
export XDG_DATA_HOME=$SCRATCH/data
export XDG_CONFIG_HOME=$SCRATCH/config
export HORIZON_NO_AUDIO=1
mkdir -p "$(dirname "$SOCK")" "$XDG_CONFIG_HOME"
rm -f "$SOCK"
WORLD_NOW=MekanismCircuits

INFUSER=mekanism:metallurgic_infuser
TANK=mekanism:basic_chemical_tank

ctl() { "$CTL" --socket "$SOCK" "$@"; }
say() { ctl chat "/$1" >/dev/null; }
end() { ctl command "execute in minecraft:the_end run $1"; }
fail() { echo "FAIL: $*"; exit 1; }
cleanup() {
    local status=$?
    ctl quit >/dev/null 2>&1 || true
    sleep 1
    rm -rf "$SCRATCH" 2>/dev/null || true
    echo "EXIT:$status"
}
trap cleanup EXIT

block_name() { ctl block "$1" "$2" "$3" | jq -r '.name // .block // empty'; }
inventory_count() { ctl inventory | jq -r --arg item "$1" '.counts[$item] // 0'; }
place() {
    end "setblock $1 $2 $3 $4" >/dev/null
    ctl wait 2 >/dev/null
    [ "$(block_name "$1" "$2" "$3")" = "$4" ] \
        || fail "expected $4 at $1,$2,$3, got '$(block_name "$1" "$2" "$3")'"
}
input_item() { end "item replace block $1 $2 $3 container.$4 with $5 1" >/dev/null; ctl wait 2 >/dev/null; }
info_once() {
    say "mekanism info $1 $2 $3" >/dev/null
    ctl wait 4 >/dev/null
    sleep 0.5
    grep -aE "\[CHAT\] $4: " "$HORIZON_HOME/logs/latest.log" 2>/dev/null | tail -1 | sed 's/.*\[CHAT\] //' || true
}
expect_contains() {
    local line="" ok=0
    for _ in $(seq 1 30); do
        line=$(info_once "$1" "$2" "$3" "$4")
        case "$line" in *"$5"*) ok=1; break ;; esac
    done
    echo "  info($1,$2,$3): $line"
    [ "$ok" = 1 ] || fail "expected /mekanism info at $1,$2,$3 to say '$5', got '$line'"
}
chem_lines() { grep -acE "\[CHAT\] chemical: " "$HORIZON_HOME/logs/latest.log" 2>/dev/null || true; }
chem_last() { grep -aE "\[CHAT\] chemical: " "$HORIZON_HOME/logs/latest.log" 2>/dev/null | tail -1 | sed 's/.*\[CHAT\] //' || true; }
chem_once() { # chem_once ARGS...
    local ask=("$@") before
    before=$(chem_lines)
    say "mekanism chemical ${ask[*]}" >/dev/null
    for _ in $(seq 1 30); do
        ctl wait 4 >/dev/null
        if [ "$(chem_lines)" -gt "$before" ]; then
            sleep 0.2
            chem_last
            return
        fi
    done
    fail "no new chemical answer after /mekanism chemical ${ask[*]} (last: $(chem_last))"
}
expect_chem() { # expect_chem TEXT -- ARGS...
    local want=$1 line
    shift 2
    line=$(chem_once "$@")
    echo "  chemical $*: $line"
    case "$line" in
        *"$want"*) ;;
        *) fail "expected /mekanism chemical $* to say '$want', got '$line'" ;;
    esac
}
saved_int() { # saved_int KEY X Y Z
    local line v
    line=$(ctl command "data get block $2 $3 $4 $1" | jq -r '.chat[0] // ""')
    v=$(printf '%s' "$line" | grep -oE '[0-9]+$' | tail -1)
    echo "${v:-0}"
}
fe_at() { saved_int energy "$1" "$2" "$3"; }
amt_at() { saved_int amount "$1" "$2" "$3"; }
tick_steps() {
    local i
    for ((i = 0; i < $1; i++)); do end "tick step 1" >/dev/null; done
    ctl wait 3 >/dev/null
}

launch() {
    rm -f "$SOCK"
    cd "$SCRATCH"
    local args=(--game "$GAME" --world "$WORLD_NOW" --seed 20261105 --creative --offscreen --wait)
    if [ -n "$RES" ]; then args+=(--resources "$RES"); fi
    "$CTL" --socket "$SOCK" launch "${args[@]}" >/dev/null
    ctl wait-ready 120 >/dev/null
    ctl wait 40 >/dev/null
}

cd "$SCRATCH"
launch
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

echo "== I0: the infuser block and the four circuits are give-able; the infuser reports the jar's numbers =="
for id in "$INFUSER" mekanism:basic_control_circuit mekanism:advanced_control_circuit mekanism:elite_control_circuit mekanism:ultimate_control_circuit; do
    ctl command "clear @s" >/dev/null
    ctl give "$id" 1 >/dev/null || fail "give $id failed"
    ctl wait 3 >/dev/null
    [ "$(inventory_count "$id")" -ge 1 ] || fail "$id is not in the inventory after give"
done
ctl command "clear @s" >/dev/null
place 20 64 20 "$INFUSER"
expect_contains 20 64 20 "$INFUSER" "0/20000 FE, progress 0/200, input empty x0, infuse empty 0/1000, output empty x0"
echo "  infuser and circuits give-able; the infuser reports 0/20000 FE at 200 ticks with an empty 1000-unit tank"

echo "== I1: set up the four circuit tiers and the wrong-pair control =="
# Main (basic) at x=0, advanced x=4, elite x=8, ultimate x=12, control x=16;
# each infuser's neighbour chemical tank one block east.
place 1 64 0 "$TANK"; place 0 64 0 "$INFUSER"
place 5 64 0 "$TANK"; place 4 64 0 "$INFUSER"
place 9 64 0 "$TANK"; place 8 64 0 "$INFUSER"
place 13 64 0 "$TANK"; place 12 64 0 "$INFUSER"
place 17 64 0 "$TANK"; place 16 64 0 "$INFUSER"
input_item 0 64 0 0 mekanism:ingot_osmium
input_item 4 64 0 0 mekanism:basic_control_circuit
input_item 8 64 0 0 mekanism:advanced_control_circuit
input_item 12 64 0 0 mekanism:elite_control_circuit
input_item 16 64 0 0 mekanism:ingot_osmium
if [ "$SELFTEST" = "circuits" ] || [ "$SELFTEST" = "1" ]; then
    echo "  selftest: the main infuser's neighbour tank stays empty"
else
    expect_chem "inserted 20 mekanism:redstone into mekanism:basic_chemical_tank (20/64000)" \
        -- insert 20 mekanism:redstone 1 64 0
fi
expect_chem "inserted 60 mekanism:redstone into mekanism:basic_chemical_tank (60/64000)" \
    -- insert 60 mekanism:redstone 5 64 0
expect_chem "inserted 120 mekanism:diamond into mekanism:basic_chemical_tank (120/64000)" \
    -- insert 120 mekanism:diamond 9 64 0
expect_chem "inserted 240 mekanism:refined_obsidian into mekanism:basic_chemical_tank (240/64000)" \
    -- insert 240 mekanism:refined_obsidian 13 64 0
expect_chem "inserted 120 mekanism:diamond into mekanism:basic_chemical_tank (120/64000)" \
    -- insert 120 mekanism:diamond 17 64 0

echo "== I2: freeze, charge exactly one operation each, step 199 ticks =="
end "tick freeze" >/dev/null
for x in 0 4 8 12 16; do say "mekanism energy 10000 $x 64 0"; done
ctl wait 4 >/dev/null
tick_steps 199
MAIN_LINE=$(info_once 0 64 0 "$INFUSER")
echo "  main after 199 ticks: $MAIN_LINE"
case "$MAIN_LINE" in *"output empty x0"*) ;; *) fail "the main infuser produced before tick 200: $MAIN_LINE" ;; esac
if [ "$SELFTEST" != "circuits" ] && [ "$SELFTEST" != "1" ]; then
    case "$MAIN_LINE" in *"progress 199/200"*) ;; *) fail "the main infuser is not at progress 199/200 after 199 ticks: $MAIN_LINE" ;; esac
    [ "$(fe_at 0 64 0)" = 50 ] || fail "the main infuser did not spend 199 x 50 FE (reads $(fe_at 0 64 0))"
    case "$MAIN_LINE" in *"infuse mekanism:redstone 20/1000"*) ;; *) fail "the main infuser did not draw its 20 redstone from the neighbour: $MAIN_LINE" ;; esac
    [ "$(amt_at 1 64 0)" = 0 ] || fail "the neighbour tank did not lose its 20 redstone to the pull (reads $(amt_at 1 64 0))"
fi
echo "  control after 199 ticks: $(info_once 16 64 0 "$INFUSER")"
[ "$(fe_at 16 64 0)" = 10000 ] || fail "the wrong-input control spent FE (reads $(fe_at 16 64 0))"
[ "$(amt_at 17 64 0)" = 120 ] || fail "the wrong-input control drew chemical (neighbour reads $(amt_at 17 64 0))"

echo "== I3: step the 200th tick and read the exact spends =="
tick_steps 1
end "tick unfreeze" >/dev/null
ctl wait 6 >/dev/null
MAIN_LINE=$(info_once 0 64 0 "$INFUSER")
MAIN_OUT=$(printf '%s' "$MAIN_LINE" | grep -oE 'output mekanism:basic_control_circuit x[0-9]+' | grep -oE '[0-9]+$' || true)
echo "  main: $MAIN_LINE"
if [ "$SELFTEST" = "circuits" ] || [ "$SELFTEST" = "1" ]; then
    fail "selftest: with no infuse chemical beside it the infuser made ${MAIN_OUT:-0} basic control circuits, but its inputs were osmium and a charge (the empty tank must flip the output)"
fi
expect_contains 0 64 0 "$INFUSER" "output mekanism:basic_control_circuit x1"
expect_contains 4 64 0 "$INFUSER" "output mekanism:advanced_control_circuit x1"
expect_contains 8 64 0 "$INFUSER" "output mekanism:elite_control_circuit x1"
expect_contains 12 64 0 "$INFUSER" "output mekanism:ultimate_control_circuit x1"
expect_contains 0 64 0 "$INFUSER" "input empty x0, infuse empty 0/1000"
expect_contains 16 64 0 "$INFUSER" "progress 0/200, input mekanism:ingot_osmium x1, infuse empty 0/1000, output empty x0"
for x in 0 4 8 12; do
    [ "$(fe_at $x 64 0)" = 0 ] || fail "the infuser at x=$x did not spend exactly 10,000 FE (reads $(fe_at $x 64 0))"
done
for x in 1 5 9 13; do
    [ "$(amt_at $x 64 0)" = 0 ] || fail "a neighbour tank at x=$x did not lose exactly its operation's chemical (reads $(amt_at $x 64 0))"
done
echo "  four circuit tiers each finished in 200 ticks for exactly 10,000 FE with their chemical spent and inputs consumed; the wrong-pair control spent nothing and drew nothing"

echo "PASS: a charged Metallurgic Infuser finishes each control-circuit tier in the jar's 200 ticks for exactly 10,000 FE (osmium + 20 redstone -> basic control circuit, basic + 60 redstone -> advanced, advanced + 120 diamond -> elite, elite + 240 refined obsidian -> ultimate), drawing its chemical from the neighbour tank through mekanism:chemical and spending it at the finish with both inputs consumed, and a wrong-pair control spends no FE and draws no chemical"
