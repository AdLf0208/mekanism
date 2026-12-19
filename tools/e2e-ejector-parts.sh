#!/usr/bin/env bash
# Bounded in-game leg for slice 60: the ejector route on the remaining Parts -
# the Chemical Crystallizer's item output and the Chemical Washer's output
# slurry tank (upstream IEjector on every configurable machine; the command is
# the fallback for upstream's GUI side config, the slice-43/54/55 precedent).
#
# Setup: machines facing north, so their back/eject face is south (z+1).
#
# C1 (crystallizer, eject on): a crystallizer holding one crystal_iron in its
# output slot (one 200-tick operation over 200 units of clean_iron), with
# `eject on` and a chest on its eject face, parses the crystal in the chest
# while its output slot is empty.
# C2 (control, eject off): crystallizer B keeps the crystal, its chest empty.
# C3 (control, no chest): crystallizer C with `eject on` and no inventory on
# its face keeps the crystal.
# W1 (washer, eject on): a washer that washed one dirty_iron into clean_iron
# in its output tank, with `eject on` and a Basic Chemical Tank on its eject
# face, parses the clean_iron in the tank while its output tank is empty.
# W2 (control, eject off): washer B keeps its clean_iron, its neighbour tank
# empty.
# W3 (control, no tank): washer C with `eject on` and no handler on its face
# keeps its clean_iron.
#
# SELFTEST=eject inverts C1 (expects the crystal to be KEPT): FAIL + EXIT:1
# naming what the chest took. SELFTEST=eject-washer inverts W1 the same way.
#
# Uses the env block the hosted workflow exports (GAME, CTL, SOCK, E2E_TMP,
# RES, SHOT_DIR) and ends with the `EXIT:<status>` line.
set -euo pipefail
exec 1>&2

GAME=${GAME:?set GAME to the launcher-built horizon-client}
CTL=${CTL:-$(dirname "$GAME")/horizon-ctl}
SOCK=${SOCK:-/tmp/opencode/mekanism-ejectorparts.sock}
RES=${RES:-${HORIZON_RES:-}}
SELFTEST=${SELFTEST:-0}
export SELFTEST
TMP_ROOT=${E2E_TMP:-/tmp/opencode}
mkdir -p "$TMP_ROOT"
SCRATCH=$(mktemp -d "$TMP_ROOT"/mekanism-ejectorparts.XXXXXX)
export HORIZON_HOME=$SCRATCH/game
export HORIZON_LAUNCHER_HOME=$SCRATCH/launcher
export XDG_DATA_HOME=$SCRATCH/data
export XDG_CONFIG_HOME=$SCRATCH/config
export HORIZON_NO_AUDIO=1
mkdir -p "$(dirname "$SOCK")" "$XDG_CONFIG_HOME"
rm -f "$SOCK"
WORLD_NOW=MekanismEjectorParts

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

# One answer line of a given chat prefix, sent once and waited on by log-line
# count (a moving command must never be retried).
answer_once() { # answer_once PREFIX -- FULL_COMMAND_AFTER_SLASH...
    local prefix=$1
    shift 2
    local before n line=""
    before=$(grep -acE "\[CHAT\] $prefix" "$HORIZON_HOME/logs/latest.log" 2>/dev/null || true)
    case "$before" in ''|*[!0-9]*) before=0 ;; esac
    say "$*" >/dev/null
    for _ in $(seq 1 200); do
        ctl wait 4 >/dev/null
        n=$(grep -acE "\[CHAT\] $prefix" "$HORIZON_HOME/logs/latest.log" 2>/dev/null || true)
        case "$n" in ''|*[!0-9]*) n=0 ;; esac
        if [ "$n" -gt "$before" ]; then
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
    line=$(answer_once "$prefix" -- "$@")
    echo "  $*: $line"
    case "$line" in
        *"$want"*) ;;
        *) fail "expected /$* to say '$want', got '$line'" ;;
    esac
}
eject_once() { answer_once 'eject: ' -- mekanism eject "$@"; }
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
chem_lines() { grep -acE '\[CHAT\] chemical: ' "$HORIZON_HOME/logs/latest.log" 2>/dev/null || true; }
chem_last() { grep -aE '\[CHAT\] chemical: ' "$HORIZON_HOME/logs/latest.log" 2>/dev/null | tail -1 | sed 's/.*\[CHAT\] //' || true; }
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
fluid_lines() { grep -acE '\[CHAT\] fluid: ' "$HORIZON_HOME/logs/latest.log" 2>/dev/null || true; }
fluid_last() { grep -aE '\[CHAT\] fluid: ' "$HORIZON_HOME/logs/latest.log" 2>/dev/null | tail -1 | sed 's/.*\[CHAT\] //' || true; }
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
CRYSTAL=mekanism:chemical_crystallizer
WASHER=mekanism:chemical_washer
TANK=mekanism:basic_chemical_tank

# A crystallizer at $1,$2,$3 facing north with 160,000 FE and 200 units of
# clean_iron in its tank: one 200-tick operation leaves one crystal_iron in
# its output slot (slot 0).
setup_crystallizer() {
    end "setblock $1 $2 $3 $CRYSTAL[facing=north]" >/dev/null
    ctl wait 10 >/dev/null
    expect_chat "Energy set to" "Energy set to 160000 FE." -- mekanism energy 160000 "$1" "$2" "$3"
    expect_chem "inserted 200 mekanism:clean_iron into mekanism:chemical_crystallizer (200/10000)" \
        -- insert 200 mekanism:clean_iron "$1" "$2" "$3"
    wait_ticks 240
    expect_contains "$1" "$2" "$3" "$CRYSTAL" "output mekanism:crystal_iron x1"
}

# A washer at $1,$2,$3 facing north with 80,000 FE, 10,000 mB water and a
# dirty_iron source tank to its west: one 200-tick operation leaves one
# clean_iron in its output tank.
setup_washer() {
    end "setblock $1 $2 $3 $WASHER[facing=north]" >/dev/null
    end "setblock $(( $1 - 1 )) $2 $3 $TANK" >/dev/null
    ctl wait 10 >/dev/null
    expect_chat "Energy set to" "Energy set to 80000 FE." -- mekanism energy 80000 "$1" "$2" "$3"
    expect_fluid "inserted 10000 minecraft:water into mekanism:chemical_washer (10000/10000)" \
        -- insert 10000 "$1" "$2" "$3"
    expect_chem "inserted 1000 mekanism:dirty_iron into mekanism:basic_chemical_tank (1000/64000)" \
        -- insert 1000 mekanism:dirty_iron "$(( $1 - 1 ))" "$2" "$3"
    wait_ticks 240
    expect_contains "$1" "$2" "$3" "$WASHER" "output mekanism:clean_iron x1"
}

echo "== C1: crystallizer eject on - the crystal moves into the chest on the eject face =="
setup_crystallizer 0 64 0
end "setblock 0 64 1 minecraft:chest" >/dev/null
expect_eject "eject: on" -- on 0 64 0
wait_ticks 40
out=$(slot_data 0 64 0 0)
echo "  data(0,64,0).Items[{Slot:0b}]: $out"
if [ "$SELFTEST" = "eject" ]; then
    case "$out" in
        *crystal_iron*) ;;
        *) fail "selftest: expected the eject to leave the crystal stack in the crystallizer, but the output slot is empty (the chest took it)" ;;
    esac
fi
case "$out" in
    *crystal_iron*) fail "the eject left the crystal in the crystallizer's output slot: '$out'" ;;
esac
expect_items 0 64 1 crystal_iron
echo "  chest parsed the crystal, machine output empty"
shot ejector-parts-crystal

echo "== C2: control - eject off keeps the crystal in the machine, the chest empty =="
setup_crystallizer 4 64 0
end "setblock 4 64 1 minecraft:chest" >/dev/null
expect_eject "eject: off" -- off 4 64 0
wait_ticks 40
expect_items 4 64 0 crystal_iron
refuse_items 4 64 1 crystal_iron
echo "  machine kept the crystal, chest empty"

echo "== C3: control - eject on with no chest on the face keeps the crystal =="
setup_crystallizer 8 64 0
expect_eject "eject: on" -- on 8 64 0
wait_ticks 40
expect_items 8 64 0 crystal_iron
echo "  no target inventory: the crystal stays in the machine"

echo "== W1: washer eject on - the clean slurry moves into the tank on the eject face =="
setup_washer 0 64 8
end "setblock 0 64 9 $TANK" >/dev/null
expect_eject "eject: on" -- on 0 64 8
wait_ticks 40
out=$(info_once 0 64 8 "$WASHER")
echo "  info(0,64,8): $out"
if [ "$SELFTEST" = "eject-washer" ]; then
    case "$out" in
        *"output mekanism:clean_iron"*) ;;
        *) fail "selftest: expected the eject to leave the clean slurry in the washer, but the output tank is empty (the neighbour tank took it)" ;;
    esac
fi
case "$out" in
    *"output empty x0"*) ;;
    *) fail "the washer kept its clean slurry: '$out'" ;;
esac
expect_chem "holds mekanism:clean_iron 1/64000 (answered by mekanism)" -- read 0 64 9
echo "  neighbour tank parsed the clean slurry, washer output empty"
shot ejector-parts-washer

echo "== W2: control - eject off keeps the slurry in the washer, the neighbour tank empty =="
setup_washer 4 64 8
end "setblock 4 64 9 $TANK" >/dev/null
expect_eject "eject: off" -- off 4 64 8
wait_ticks 40
expect_contains 4 64 8 "$WASHER" "output mekanism:clean_iron x1"
expect_chem "holds nothing 0/64000 (answered by mekanism)" -- read 4 64 9
echo "  washer kept the clean slurry, neighbour tank empty"

echo "== W3: control - eject on with no tank on the face keeps the slurry =="
setup_washer 8 64 8
expect_eject "eject: on" -- on 8 64 8
wait_ticks 40
expect_contains 8 64 8 "$WASHER" "output mekanism:clean_iron x1"
echo "  no target handler: the slurry stays in the washer"

echo "PASS: the eject route moves a machine's output into the handler on its eject face on the remaining Parts (crystallizer item output and washer slurry tank parsed at the neighbour, the machine's own output empty) while the eject-off and no-target controls keep theirs"
