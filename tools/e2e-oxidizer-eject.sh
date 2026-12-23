#!/usr/bin/env bash
# Bounded in-game leg for slice 71: the Chemical Oxidizer's eject route.
# Upstream `TileEntityChemicalOxidizer` carries a `TileComponentEjector` on its
# gas output tank (the CHEMICAL transmission, `setCanTankEject` over the output
# tank only); this port's shared eject route already covers the infuser's
# centre tank, so the oxidizer joins the same route - no new machine or screen.
#
# E1 (eject on): an oxidizer with one sulfur dust and exactly one operation's
# 20,000 FE, its east side saved as an output, the eject switch on and a Basic
# Chemical Tank east: the oxidation makes SO2 and the eject moves it into the
# east tank (parsed), leaving the oxidizer's output tank empty. The oxidizer's
# generic neighbour push skips the ejector's saved output side, so the east
# tank can only have been filled by the eject route.
# E2 (control, eject off): oxidizer B makes the same SO2 and keeps it in its
# output tank; its east tank stays empty.
# E3 (control, no tank): oxidizer C with eject on and no handler on its face
# keeps its SO2.
# SELFTEST=eject inverts E1's east tank read (expects it empty): FAIL + EXIT:1.
#
# Uses the env block the hosted workflow exports (GAME, CTL, SOCK, E2E_TMP,
# RES, SHOT_DIR) and ends with the `EXIT:<status>` line.
set -euo pipefail
exec 1>&2

GAME=${GAME:?set GAME to the launcher-built horizon-client}
CTL=${CTL:-$(dirname "$GAME")/horizon-ctl}
SOCK=${SOCK:-/tmp/opencode/mekanism-oxidizereject.sock}
RES=${RES:-${HORIZON_RES:-}}
SELFTEST=${SELFTEST:-0}
export SELFTEST
TMP_ROOT=${E2E_TMP:-/tmp/opencode}
mkdir -p "$TMP_ROOT"
SCRATCH=$(mktemp -d "$TMP_ROOT"/mekanism-oxidizereject.XXXXXX)
export HORIZON_HOME=$SCRATCH/game
export HORIZON_LAUNCHER_HOME=$SCRATCH/launcher
export XDG_DATA_HOME=$SCRATCH/data
export XDG_CONFIG_HOME=$SCRATCH/config
export HORIZON_NO_AUDIO=1
mkdir -p "$(dirname "$SOCK")" "$XDG_CONFIG_HOME"
rm -f "$SOCK"
WORLD_NOW=MekanismOxidizerEject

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
# Screenshots are part of this same leg (owner ruling): the hosted workflow
# exports SHOT_DIR and mirrors the frames for read-open.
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

OXIDIZE=mekanism:chemical_oxidizer
TANK=mekanism:basic_chemical_tank
SO2=mekanism:sulfur_dioxide
SULFUR=mekanism:dust_sulfur

# One oxidizer at X,64,0 with an (empty) eject target tank east, one sulfur
# dust and exactly one operation's 20,000 FE (the buffer is empty after it, so
# no second operation can start).
setup_oxidizer() { # setup_oxidizer X
    local x=$1
    end "setblock $x 64 0 $OXIDIZE" >/dev/null
    end "setblock $((x + 1)) 64 0 $TANK" >/dev/null
    ctl wait 10 >/dev/null
    say "mekanism energy 20000 $x 64 0" >/dev/null
    end "item replace block $x 64 0 container.0 with $SULFUR 1" >/dev/null
    ctl wait 5 >/dev/null
}

echo "== E1: oxidizer eject on - the output sulfur_dioxide moves into the east tank =="
setup_oxidizer 0
expect_eject "eject: side east output" -- side east output 0 64 0
expect_eject "eject: on" -- on 0 64 0
expect_contains 0 64 0 "$OXIDIZE" "eject east"
wait_ticks 160
expect_chem "holds $SO2 100/64000" -- read 1 64 0
expect_contains 0 64 0 "$OXIDIZE" "output empty 0/10000"
expect_saved 0 64 0 amount 0
shot oxidizer-eject
if [ "$SELFTEST" = "eject" ]; then
    # Flipped on purpose: the eject must have emptied the machine, so this fails.
    east=$(chem_once read 1 64 0)
    echo "  selftest east read: $east"
    case "$east" in
        *sulfur_dioxide*) fail "selftest: expected the eject to leave the east tank empty, but it holds the sulfur_dioxide (the eject works)" ;;
    esac
fi
echo "  east tank parsed the sulfur_dioxide, oxidizer output empty"

echo "== E2: control - eject off keeps the sulfur_dioxide in the oxidizer, east tank empty =="
setup_oxidizer 4
expect_eject "eject: side east output" -- side east output 4 64 0
expect_eject "eject: off" -- off 4 64 0
wait_ticks 160
expect_contains 4 64 0 "$OXIDIZE" "output $SO2 100/10000"
expect_saved 4 64 0 amount 100
expect_chem "holds nothing 0/64000" -- read 5 64 0
echo "  oxidizer kept the sulfur_dioxide, east tank empty"

echo "== E3: control - eject on with no tank on the face keeps the sulfur_dioxide =="
end "setblock 8 64 0 $OXIDIZE" >/dev/null
ctl wait 10 >/dev/null
say "mekanism energy 20000 8 64 0" >/dev/null
end "item replace block 8 64 0 container.0 with $SULFUR 1" >/dev/null
ctl wait 5 >/dev/null
expect_eject "eject: on" -- on 8 64 0
wait_ticks 160
expect_contains 8 64 0 "$OXIDIZE" "output $SO2 100/10000"
echo "  no target handler: the sulfur_dioxide stays in the oxidizer"

echo "PASS: the Chemical Oxidizer's output tank runs the shared eject route (the east tank parsed mekanism:sulfur_dioxide while the oxidizer's output emptied) with the eject-off control keeping its sulfur_dioxide, an empty east tank, and the no-tank control keeping its gas"
