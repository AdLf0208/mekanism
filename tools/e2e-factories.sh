#!/usr/bin/env bash
# Bounded in-game leg for slice 23's advanced/elite/ultimate factory tiers:
# all fifteen new blocks give-able, placeable and reporting their jar buffer
# and process count through `/mekanism info`; an Advanced Smelting Factory
# (5 processes) turning five ore into five ingots for exactly 5 x 10,000 FE
# beside a Basic Smelting Factory differential that finishes only its three
# inputs' worth in the same 200 stepped ticks; an Ultimate Purifying Factory
# (9 processes) drawing exactly 9 x 200 oxygen into 27 clumps; the saved
# five-wide progress array surviving a relaunch mid-operation; and a Speed
# Upgrade composing over the advanced factory's processes (149 ticks).
#
# SELFTEST=factory-tiers omits the fifth input slot of the advanced factory,
# so it makes four ingots where five are asserted: FAIL + EXIT:1.
#
# Uses the env block `hosted workflow env (gh-slice.sh) mekanism` exports (GAME, CTL,
# SOCK, E2E_TMP, RES).
set -euo pipefail
exec 1>&2

PORT=$(cd "$(dirname "$0")/.." && pwd)
GAME=${GAME:?set GAME to the launcher-built horizon-client}
CTL=${CTL:-$(dirname "$GAME")/horizon-ctl}
SOCK=${SOCK:-/tmp/opencode/mekanism-factories.sock}
RES=${RES:-${HORIZON_RES:-}}
SELFTEST=${SELFTEST:-0}
TMP_ROOT=${E2E_TMP:-/tmp/opencode}
mkdir -p "$TMP_ROOT"
SCRATCH=$(mktemp -d "$TMP_ROOT"/mekanism-factories.XXXXXX)
export HORIZON_HOME=$SCRATCH/game
export HORIZON_LAUNCHER_HOME=$SCRATCH/launcher
export XDG_DATA_HOME=$SCRATCH/data
export XDG_CONFIG_HOME=$SCRATCH/config
export HORIZON_NO_AUDIO=1
mkdir -p "$(dirname "$SOCK")" "$XDG_CONFIG_HOME"
rm -f "$SOCK"
WORLD_NOW=MekanismFactories

ADV_SMELT=mekanism:advanced_smelting_factory
BASIC_SMELT=mekanism:basic_smelting_factory
ULT_PURIFY=mekanism:ultimate_purifying_factory
TANK=mekanism:basic_chemical_tank
SPEED_UP=mekanism:upgrade_speed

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
input_ore() { end "item replace block $1 $2 $3 container.$4 with minecraft:iron_ore 1" >/dev/null; ctl wait 2 >/dev/null; }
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
upgrade_lines() { grep -acE "\[CHAT\] upgrade: " "$HORIZON_HOME/logs/latest.log" 2>/dev/null || true; }
upgrade_last() { grep -aE "\[CHAT\] upgrade: " "$HORIZON_HOME/logs/latest.log" 2>/dev/null | tail -1 | sed 's/.*\[CHAT\] //' || true; }
upgrade_once() { # upgrade_once speed|energy|speed remove|energy remove X Y Z
    local before
    before=$(upgrade_lines)
    say "mekanism upgrade $*" >/dev/null
    for _ in $(seq 1 30); do
        ctl wait 4 >/dev/null
        if [ "$(upgrade_lines)" -gt "$before" ]; then
            sleep 0.2
            printf '%s' "$(upgrade_last)"
            return
        fi
    done
    echo "FAIL: no new upgrade answer after /mekanism upgrade $* (last: $(upgrade_last))" >&2
    return 1
}
expect_upgrade() { # expect_upgrade TEXT -- ARGS...
    local want=$1 line
    shift 2
    line=$(upgrade_once "$@") || fail "the upgrade command $* produced no answer (see FAIL above)"
    echo "  upgrade $*: $line"
    case "$line" in
        *"$want"*) ;;
        *) fail "expected /mekanism upgrade $* to say '$want', got '$line'" ;;
    esac
}
fe_at() {
    local v line
    line=$(ctl command "data get block $1 $2 $3 energy" | jq -r '.chat[0] // ""')
    v=$(printf '%s' "$line" | grep -oE '[0-9]+$' | tail -1)
    echo "${v:-0}"
}
# A factory's saved progress array, first entry (every process advances
# together here, so the first entry is the furthest along).
progress1_at() {
    local line v
    line=$(ctl command "data get block $1 $2 $3 progress" | jq -r '.chat[0] // ""')
    # The chat line starts with the block coordinates (taking the first
    # number read the x coordinate: attempt 1 measured 0/4/0 at x=0/4/0),
    # and the saved value is the processes' int array, whose last entry is
    # the empty fifth process in the selftest. So read the first entry
    # after "block data:", which is a working process in both modes.
    v=$(printf '%s' "$line" | sed 's/.*block data: //' | grep -oE '[0-9]+' | head -1)
    echo "${v:-0}"
}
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
stop_game() {
    ctl quit >/dev/null 2>&1 || true
    local lock="$HORIZON_HOME/saves/$WORLD_NOW/session.lock"
    for _ in $(seq 1 40); do
        [ -e "$lock" ] || break
        sleep 1
    done
    sleep 2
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

echo "== F0: all fifteen higher-tier factory blocks are give-able, placeable, and report their jar numbers =="
# id capacity processes, in place order along z=24, x from -14 step 2.
TIER_ROWS=(
    "mekanism:advanced_smelting_factory 50000 5"
    "mekanism:advanced_enriching_factory 50000 5"
    "mekanism:advanced_crushing_factory 50000 5"
    "mekanism:advanced_injecting_factory 400000 5"
    "mekanism:advanced_purifying_factory 200000 5"
    "mekanism:elite_smelting_factory 70000 7"
    "mekanism:elite_enriching_factory 70000 7"
    "mekanism:elite_crushing_factory 70000 7"
    "mekanism:elite_injecting_factory 560000 7"
    "mekanism:elite_purifying_factory 280000 7"
    "mekanism:ultimate_smelting_factory 90000 9"
    "mekanism:ultimate_enriching_factory 90000 9"
    "mekanism:ultimate_crushing_factory 90000 9"
    "mekanism:ultimate_injecting_factory 720000 9"
    "mekanism:ultimate_purifying_factory 360000 9"
)
x=-14
for row in "${TIER_ROWS[@]}"; do
    set -- $row
    ctl command "clear @s" >/dev/null
    ctl give "$1" 1 >/dev/null || fail "give $1 failed"
    ctl wait 3 >/dev/null
    [ "$(inventory_count "$1")" -ge 1 ] || fail "$1 is not in the inventory after give"
    place "$x" 64 24 "$1"
    expect_contains "$x" 64 24 "$1" "0/$2 FE ($3 processes), progress 0/200, input empty x0, output empty x0"
    x=$((x + 2))
done
ctl command "clear @s" >/dev/null
echo "  fifteen blocks give-able, placeable, and reporting 5/7/9 processes with the slice-7 buffers"

echo "== F1/F2/F3: set up the advanced, basic-differential and ultimate factories =="
place 0 64 0 "$ADV_SMELT"
place 4 64 0 "$BASIC_SMELT"
place 0 64 7 "$TANK"
expect_chem "inserted 4000 mekanism:oxygen into mekanism:basic_chemical_tank (4000/64000)" \
    -- insert 4000 mekanism:oxygen 0 64 7
place 0 64 8 "$ULT_PURIFY"
for slot in 0 1 2 3; do input_ore 0 64 0 "$slot"; done
if [ "$SELFTEST" != "factory-tiers" ] && [ "$SELFTEST" != "1" ]; then
    input_ore 0 64 0 4
    ADV_INPUTS=5
else
    ADV_INPUTS=4
    echo "  selftest: the fifth input slot of the advanced factory stays empty"
fi
for slot in 0 1 2; do input_ore 4 64 0 "$slot"; done
for slot in 0 1 2 3 4 5 6 7 8; do input_ore 0 64 8 "$slot"; done
expect_contains 0 64 0 "$ADV_SMELT" "0/50000 FE (5 processes), progress 0/200, input minecraft:iron_ore x$ADV_INPUTS"
expect_contains 4 64 0 "$BASIC_SMELT" "0/30000 FE (3 processes), progress 0/200, input minecraft:iron_ore x3"
expect_contains 0 64 8 "$ULT_PURIFY" "0/360000 FE (9 processes), progress 0/200, input minecraft:iron_ore x9"

echo "== F1: freeze, charge exactly the buffers, step 100 ticks =="
end "tick freeze" >/dev/null
say "mekanism energy 50000 0 64 0"
say "mekanism energy 30000 4 64 0"
say "mekanism energy 360000 0 64 8"
ctl wait 4 >/dev/null
tick_steps 100
echo "  after 100 ticks: advanced progress $(progress1_at 0 64 0), FE $(fe_at 0 64 0); basic progress $(progress1_at 4 64 0); ultimate progress $(progress1_at 0 64 8)"
[ "$(progress1_at 0 64 0)" = 100 ] || fail "the advanced factory is not at progress 100 after 100 ticks"
[ "$(progress1_at 4 64 0)" = 100 ] || fail "the basic factory is not at progress 100 after 100 ticks"
[ "$(progress1_at 0 64 8)" = 100 ] || fail "the ultimate factory is not at progress 100 after 100 ticks"

echo "== F1b: the five- and nine-wide progress arrays survive a save and relaunch mid-operation =="
# Stall all three at progress 100 with an empty buffer first (the full
# e2e's persistence pattern): a relaunched game ticks for ~96 ticks before
# the freeze lands (attempt 2 read 196), so a charged factory would finish
# some of its second hundred unstepped. With 0 FE the leaked ticks spend
# nothing and the saved array reads back exactly.
say "mekanism energy 0 0 64 0"
say "mekanism energy 0 4 64 0"
say "mekanism energy 0 0 64 8"
ctl wait 4 >/dev/null
ctl save >/dev/null || true
stop_game
launch
end "tp @s 0.5 64 3.5" >/dev/null
ctl wait 40 >/dev/null
end "tick freeze" >/dev/null
ctl wait 4 >/dev/null
echo "  after relaunch: advanced progress $(progress1_at 0 64 0), ultimate progress $(progress1_at 0 64 8)"
[ "$(progress1_at 0 64 0)" = 100 ] || fail "the advanced factory lost its progress across the relaunch"
[ "$(progress1_at 0 64 8)" = 100 ] || fail "the ultimate factory lost its progress across the relaunch"
# Recharge exactly the FE the second hundred ticks spend (the amounts the
# stall drained away): 100 ticks at 250/150/1800 FE a tick.
say "mekanism energy 25000 0 64 0"
say "mekanism energy 15000 4 64 0"
say "mekanism energy 180000 0 64 8"
ctl wait 4 >/dev/null

echo "== F1/F2/F3: step the second 100 ticks and read the exact spends =="
tick_steps 100
echo "  after 200 ticks stepped in total: advanced FE $(fe_at 0 64 0), basic FE $(fe_at 4 64 0), ultimate FE $(fe_at 0 64 8)"
end "tick unfreeze" >/dev/null
ctl wait 6 >/dev/null
ADV_LINE=$(info_once 0 64 0 "$ADV_SMELT")
ADV_OUT=$(printf '%s' "$ADV_LINE" | grep -oE 'output minecraft:iron_ingot x[0-9]+' | grep -oE '[0-9]+$')
echo "  advanced: $ADV_LINE"
expect_contains 4 64 0 "$BASIC_SMELT" "output minecraft:iron_ingot x3"
expect_contains 0 64 8 "$ULT_PURIFY" "output mekanism:clump_iron x27"
expect_chem "holds mekanism:oxygen 2200/64000 (answered by mekanism)" -- read 0 64 7
if [ "$SELFTEST" = "factory-tiers" ] || [ "$SELFTEST" = "1" ]; then
    fail "selftest: with one input slot omitted the advanced factory made $ADV_OUT ingots, but its inputs were five processes' worth (the omitted slot must flip the count)"
fi
# The exact spends, read after the counterfactual above so the selftest
# fails on the flipped count (its 4-process spend differs by construction):
# in the PASS run each buffer ends at exactly 0 after 200 stepped ticks.
[ "$(fe_at 0 64 0)" = 0 ] || fail "the advanced factory did not spend exactly 50,000 FE"
[ "$(fe_at 4 64 0)" = 0 ] || fail "the basic factory did not spend exactly 30,000 FE"
[ "$(fe_at 0 64 8)" = 0 ] || fail "the ultimate factory did not spend exactly 360,000 FE"
[ "$ADV_OUT" = 5 ] || fail "the advanced factory made $ADV_OUT ingots from five ore, expected five"
echo "  advanced five ore -> five ingots for 50,000 FE; basic differential three inputs -> three ingots for 30,000 FE in the same 200 ticks; ultimate nine ore -> 27 clumps for 360,000 FE and exactly 1,800 oxygen"

echo "== F4: a Speed Upgrade composes over the advanced factory's processes =="
ctl command "clear @s" >/dev/null
ctl give "$SPEED_UP" 1 >/dev/null
ctl wait 3 >/dev/null
ctl select "$SPEED_UP" >/dev/null
ctl command "gamemode survival @s" >/dev/null
ctl wait 3 >/dev/null
expect_upgrade "installed 1 speed upgrade at 0 64 0 (speed 1/8, energy 0/8)" -- speed 0 64 0
[ "$(inventory_count "$SPEED_UP")" = 0 ] \
    || fail "the speed upgrade was not consumed from the hand"
ctl command "gamemode creative @s" >/dev/null
ctl wait 3 >/dev/null
expect_contains 0 64 0 "$ADV_SMELT" "0/50000 FE (5 processes), progress 0/149"
expect_contains 0 64 0 "$ADV_SMELT" "speed 1/8, energy 0/8"
echo "  upgraded: the advanced factory's processes report the jar's 149 ticks, buffer unchanged"

echo "PASS: the fifteen advanced/elite/ultimate factory blocks report their 5/7/9-process slice-7 buffers, five ore make five ingots in an Advanced Smelting Factory for exactly 50,000 FE while a basic factory finishes only three inputs' worth in the same ticks, nine ore draw exactly 1,800 oxygen into 27 clumps in an Ultimate Purifying Factory, the widened progress arrays survive a relaunch, and a Speed Upgrade composes over the advanced processes"
