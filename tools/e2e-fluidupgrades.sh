#!/usr/bin/env bash
# Bounded in-game leg for slice 40's fluid-machine upgrades: SPEED and
# ENERGY upgrades on the Chemical Crystallizer and Chemical Oxidizer
# (the two ProgressMachine fluid machines; the other five fluid
# machines stay blocked with precise per-tick symbols — see gate
# verdict slice40-gate-verdict.log).
#
# U1-U2: one Speed Upgrade installs from the hand into a crystallizer
# (A) and an oxidizer (D), one Energy Upgrade into crystallizers/
# oxidizers C/F; the energy legs read their raised denominators parsed
# (213363 and 106681 FE) with the upgrade segment, and A's info reads
# the upgraded 149-tick denominator.
# U3: neighbour tanks hold 1,000 clean_iron parsed; sulfur dust sits in
# D/E input slots.
# U4 (frozen, tick-stepped): with exactly one operation's FE set, A
# finishes its crystallizing operation at the jar's 149th tick
# (1 speed: 200*10^-1/8 ticks at ceil(400*10^2/8)=712 FE/tick,
# 106,088 FE in all) while the plain crystallizer beside it (B) is at
# progress 149/200 with 20,400 FE left; B finishes at its 200th tick
# having spent exactly 80,000 FE (200 x 400).
# U5: the same stepped measurement on the oxidizers: D finishes at
# tick 74 (100*10^-1/8 ticks at ceil(200*10^2/8)=356 FE/tick, 26,344
# FE in all) having made 100 SO2; plain E finishes at tick 100 having
# spent exactly 20,000 FE.
#
# SELFTEST=upgrades-fluid flips the tick-149 expectation (fails naming
# the observed progress/FE): FAIL + EXIT:1.
#
# Uses the env block `hosted workflow env (gh-slice.sh) mekanism` exports (GAME, CTL,
# SOCK, E2E_TMP, RES).
set -euo pipefail
exec 1>&2

PORT=$(cd "$(dirname "$0")/.." && pwd)
GAME=${GAME:?set GAME to the launcher-built horizon-client}
CTL=${CTL:-$(dirname "$GAME")/horizon-ctl}
SOCK=${SOCK:-/tmp/opencode/mekanism-fluidupgrades.sock}
RES=${RES:-${HORIZON_RES:-}}
SELFTEST=${SELFTEST:-0}
TMP_ROOT=${E2E_TMP:-/tmp/opencode}
mkdir -p "$TMP_ROOT"
SCRATCH=$(mktemp -d "$TMP_ROOT"/mekanism-fluidupgrades.XXXXXX)
export HORIZON_HOME=$SCRATCH/game
export HORIZON_LAUNCHER_HOME=$SCRATCH/launcher
export XDG_DATA_HOME=$SCRATCH/data
export XDG_CONFIG_HOME=$SCRATCH/config
export HORIZON_NO_AUDIO=1
mkdir -p "$(dirname "$SOCK")" "$XDG_CONFIG_HOME"
rm -f "$SOCK"
WORLD_NOW=MekanismFluidupgrades

CRYSTAL=mekanism:chemical_crystallizer
OXIDIZER=mekanism:chemical_oxidizer
TANK=mekanism:basic_chemical_tank
SPEED_UP=mekanism:upgrade_speed
ENERGY_UP=mekanism:upgrade_energy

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
upgrade_lines() { grep -acE "\[CHAT\] upgrade: " "$HORIZON_HOME/logs/latest.log" 2>/dev/null || true; }
upgrade_last() { grep -aE "\[CHAT\] upgrade: " "$HORIZON_HOME/logs/latest.log" 2>/dev/null | tail -1 | sed 's/.*\[CHAT\] //' || true; }
upgrade_once() { # upgrade_once speed|energy X Y Z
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
chem_lines() { grep -acE "\[CHAT\] chemical: " "$HORIZON_HOME/logs/latest.log" 2>/dev/null || true; }
chem_last() { grep -aE "\[CHAT\] chemical: " "$HORIZON_HOME/logs/latest.log" 2>/dev/null | tail -1 | sed 's/.*\[CHAT\] //' || true; }
chem_once() { # chem_once ARGS...
    local ask=("$@") before
    before=$(chem_lines)
    say "mekanism chemical ${ask[*]}" >/dev/null
    for _ in $(seq 1 150); do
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
fe_at() {
    local v line
    line=$(ctl command "data get block $1 $2 $3 energy" | jq -r '.chat[0] // ""')
    v=$(printf '%s' "$line" | grep -oE '[0-9]+$' | tail -1)
    echo "${v:-0}"
}
progress_at() {
    local v line
    line=$(ctl command "data get block $1 $2 $3 progress" | jq -r '.chat[0] // ""')
    v=$(printf '%s' "$line" | grep -oE '[0-9]+$' | tail -1)
    echo "${v:-0}"
}
items_at() { ctl command "data get block $1 $2 $3 Items" | jq -r '.chat[0] // ""'; }
# Step $1 ticks one at a time: each single step is exact (slice 22 pattern).
tick_steps() {
    local i
    for ((i = 0; i < $1; i++)); do end "tick step 1" >/dev/null; done
    ctl wait 3 >/dev/null
}
install_from_hand() { # install_from_hand ITEM KIND X Y Z
    local item=$1 kind=$2 x=$3 y=$4 z=$5
    ctl command "clear @s" >/dev/null
    ctl give "$item" 1 >/dev/null
    ctl wait 3 >/dev/null
    ctl select "$item" >/dev/null
    ctl command "gamemode survival @s" >/dev/null
    ctl wait 3 >/dev/null
    expect_upgrade "installed 1 $kind upgrade at $x $y $z (speed $([ "$kind" = speed ] && echo 1 || echo 0)/8, energy $([ "$kind" = energy ] && echo 1 || echo 0)/8)" -- $kind $x $y $z
    [ "$(inventory_count "$item")" = 0 ] \
        || fail "the $kind upgrade was not consumed from the hand ($(inventory_count "$item") left)"
    ctl command "gamemode creative @s" >/dev/null
    ctl wait 3 >/dev/null
}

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

echo "== U0: both upgrade items are give-able =="
for item in "$SPEED_UP" "$ENERGY_UP"; do
    ctl command "clear @s" >/dev/null
    ctl give "$item" 1 >/dev/null || fail "give $item failed"
    ctl wait 3 >/dev/null
    [ "$(inventory_count "$item")" -ge 1 ] || fail "$item is not in the inventory after give"
done
ctl command "clear @s" >/dev/null
echo "  upgrade_speed and upgrade_energy are give-able"

# A (speed crystallizer) 0, its tank -1; B (plain) 4, its tank 3;
# C (energy crystallizer) 8; D (speed oxidizer) 12; E (plain) 16;
# F (energy oxidizer) 20.
place -1 64 0 "$TANK"
place 0 64 0 "$CRYSTAL"
place 3 64 0 "$TANK"
place 4 64 0 "$CRYSTAL"
place 8 64 0 "$CRYSTAL"
place 12 64 0 "$OXIDIZER"
place 16 64 0 "$OXIDIZER"
place 20 64 0 "$OXIDIZER"
ctl wait 10 >/dev/null

echo "== U1: upgrades install from the hand and are consumed =="
install_from_hand "$SPEED_UP" speed 0 64 0
install_from_hand "$SPEED_UP" speed 12 64 0
install_from_hand "$ENERGY_UP" energy 8 64 0
install_from_hand "$ENERGY_UP" energy 20 64 0
echo "  each installed upgrade was consumed from the hand"

echo "== U2: the upgraded denominators read back parsed =="
expect_contains 0 64 0 "$CRYSTAL" "0/160000 FE, progress 0/149"
expect_contains 0 64 0 "$CRYSTAL" "speed 1/8, energy 0/8"
expect_contains 8 64 0 "$CRYSTAL" "0/213363 FE, progress 0/200"
expect_contains 8 64 0 "$CRYSTAL" "speed 0/8, energy 1/8"
expect_contains 12 64 0 "$OXIDIZER" "0/80000 FE, progress 0/74"
expect_contains 20 64 0 "$OXIDIZER" "0/106681 FE, progress 0/100"
expect_contains 20 64 0 "$OXIDIZER" "speed 0/8, energy 1/8"
echo "  crystallizer speed denominator 149 and energy buffer 213363; oxidizer 74 and 106681 — all parsed"

echo "== U3: inputs in place, still unpowered =="
expect_chem "inserted 1000 mekanism:clean_iron into mekanism:basic_chemical_tank (1000/64000)" -- insert 1000 mekanism:clean_iron -1 64 0
expect_chem "inserted 1000 mekanism:clean_iron into mekanism:basic_chemical_tank (1000/64000)" -- insert 1000 mekanism:clean_iron 3 64 0
end "item replace block 12 64 0 container.0 with mekanism:dust_sulfur 1" >/dev/null
end "item replace block 16 64 0 container.0 with mekanism:dust_sulfur 1" >/dev/null
ctl wait 10 >/dev/null
echo "  neighbour tanks hold 1000 clean_iron parsed; sulfur dust in both oxidizer input slots"

echo "== U4: the jar ticks/FE stepped exactly (149 at 712 FE/t vs 200 at 400 FE/t) =="
end "tick freeze" >/dev/null
say "mekanism energy 106088 0 64 0"
say "mekanism energy 80000 4 64 0"
ctl wait 4 >/dev/null
tick_steps 148
echo "  after 148 ticks: A progress $(progress_at 0 64 0), FE $(fe_at 0 64 0); B progress $(progress_at 4 64 0), FE $(fe_at 4 64 0)"
[ "$(progress_at 0 64 0)" = 148 ] || fail "the speed-upgraded crystallizer is not at progress 148 after 148 ticks"
[ "$(fe_at 0 64 0)" = 712 ] || fail "the speed-upgraded crystallizer spent the wrong FE in 148 ticks (712 left of 106088 = 148 x 712 spent)"
[ "$(fe_at 4 64 0)" = 20800 ] || fail "the plain crystallizer spent the wrong FE in 148 ticks (20800 left of 80000 = 148 x 400 spent)"
tick_steps 1
A_ITEMS=$(items_at 0 64 0)
echo "  after 149 ticks: A items $A_ITEMS; A progress $(progress_at 0 64 0), FE $(fe_at 0 64 0); B progress $(progress_at 4 64 0), FE $(fe_at 4 64 0)"
case "$A_ITEMS" in
    *crystal_iron*) ;;
    *) fail "the speed-upgraded crystallizer did not produce at its 149th tick: $A_ITEMS" ;;
esac
if [ "$SELFTEST" = "upgrades-fluid" ]; then
    fail "selftest: the speed-upgraded crystallizer was expected to still be working at tick 149, but it finished there (observed progress $(progress_at 0 64 0), FE $(fe_at 0 64 0) left of 106088 = 149 ticks x 712 spent; the jar finishes in 149 ticks)"
fi
[ "$(fe_at 0 64 0)" = 0 ] || fail "the speed-upgraded crystallizer did not spend exactly 106088 FE (149 x 712)"
[ "$(progress_at 4 64 0)" = 149 ] || fail "the plain crystallizer finished early (progress $(progress_at 4 64 0) at tick 149)"
[ "$(fe_at 4 64 0)" = 20400 ] || fail "the plain crystallizer spent the wrong FE by tick 149 (20400 left of 80000 = 149 x 400 spent)"
case "$(items_at 4 64 0)" in
    *crystal_iron*) fail "the plain crystallizer produced before its 200th tick" ;;
    *) ;;
esac
expect_contains 0 64 0 "$CRYSTAL" "output mekanism:crystal_iron x1"
tick_steps 51
echo "  after 200 ticks: B items $(items_at 4 64 0); B FE $(fe_at 4 64 0)"
case "$(items_at 4 64 0)" in
    *crystal_iron*) ;;
    *) fail "the plain crystallizer did not produce at its 200th tick" ;;
esac
[ "$(fe_at 4 64 0)" = 0 ] || fail "the plain crystallizer did not spend exactly 80000 FE (200 x 400)"

echo "== U5: the oxidizers stepped exactly (74 at 356 FE/t vs 100 at 200 FE/t) =="
say "mekanism energy 26344 12 64 0"
say "mekanism energy 20000 16 64 0"
ctl wait 4 >/dev/null
tick_steps 73
echo "  after 73 more ticks: D progress $(progress_at 12 64 0), FE $(fe_at 12 64 0); E progress $(progress_at 16 64 0), FE $(fe_at 16 64 0)"
[ "$(progress_at 12 64 0)" = 73 ] || fail "the speed-upgraded oxidizer is not at progress 73 after 73 ticks"
[ "$(fe_at 12 64 0)" = 356 ] || fail "the speed-upgraded oxidizer spent the wrong FE in 73 ticks (356 left of 26344 = 73 x 356 spent)"
[ "$(progress_at 16 64 0)" = 73 ] || fail "the plain oxidizer is not at progress 73 after 73 ticks"
[ "$(fe_at 16 64 0)" = 5400 ] || fail "the plain oxidizer spent the wrong FE in 73 ticks (5400 left of 20000 = 73 x 200 spent)"
tick_steps 1
echo "  after 74: D progress $(progress_at 12 64 0), FE $(fe_at 12 64 0); E progress $(progress_at 16 64 0), FE $(fe_at 16 64 0)"
[ "$(fe_at 12 64 0)" = 0 ] || fail "the speed-upgraded oxidizer did not spend exactly 26344 FE (74 x 356)"
expect_contains 12 64 0 "$OXIDIZER" "output mekanism:sulfur_dioxide 100/10000"
[ "$(progress_at 16 64 0)" = 74 ] || fail "the plain oxidizer finished early (progress $(progress_at 16 64 0) at tick 74)"
[ "$(fe_at 16 64 0)" = 5200 ] || fail "the plain oxidizer spent the wrong FE by tick 74 (5200 left of 20000 = 74 x 200 spent)"
tick_steps 26
echo "  after 100: E progress $(progress_at 16 64 0), FE $(fe_at 16 64 0)"
[ "$(fe_at 16 64 0)" = 0 ] || fail "the plain oxidizer did not spend exactly 20000 FE (100 x 200)"
expect_contains 16 64 0 "$OXIDIZER" "output mekanism:sulfur_dioxide 100/10000"
end "tick unfreeze" >/dev/null

echo "PASS: one Speed Upgrade finishes a crystallizer operation in exactly 149 ticks at 712 FE/t (106088 FE) against the plain crystallizer's 200 ticks at 400 FE/t (80000 FE), and an oxidizer in exactly 74 ticks at 356 FE/t (26344 FE) against 100 at 200 FE/t (20000 FE) — all stepped and parsed in one frozen run; the Energy Upgrade reads its raised buffers parsed (crystallizer 213363, oxidizer 106681)"
