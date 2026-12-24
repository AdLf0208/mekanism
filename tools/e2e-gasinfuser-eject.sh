#!/usr/bin/env bash
# Bounded in-game leg for slice 68: the Chemical Infuser's eject route.
# Upstream `TileEntityChemicalInfuser` carries a `TileComponentEjector` on its
# centre output tank (the CHEMICAL transmission, `setCanTankEject` over the
# output tank only); this port's shared eject route already covers the washer's
# output slurry, so the infuser joins the same route - no new machine or screen.
#
# E1 (eject on): an infuser with a Basic Chemical Tank west holding oxygen and
# one south holding sulfur_dioxide, charged with energy, the eject face east
# configured as output and the switch on, beside an east Basic Chemical Tank:
# one infusing row puts 2 sulfur_trioxide in the centre tank and the eject
# moves it into the east tank (parsed), leaving the centre tank empty.
# E2 (control, eject off): infuser B makes the same 2 sulfur_trioxide and keeps
# it in its centre tank; its east tank stays empty.
# SELFTEST=eject inverts E1's east tank read (expects it empty): FAIL + EXIT:1.
#
# Uses the env block the hosted workflow exports (GAME, CTL, SOCK, E2E_TMP,
# RES, SHOT_DIR) and ends with the `EXIT:<status>` line.
set -euo pipefail
exec 1>&2

GAME=${GAME:?set GAME to the launcher-built horizon-client}
CTL=${CTL:-$(dirname "$GAME")/horizon-ctl}
SOCK=${SOCK:-/tmp/opencode/mekanism-gasinfusereject.sock}
RES=${RES:-${HORIZON_RES:-}}
SELFTEST=${SELFTEST:-0}
export SELFTEST
TMP_ROOT=${E2E_TMP:-/tmp/opencode}
mkdir -p "$TMP_ROOT"
SCRATCH=$(mktemp -d "$TMP_ROOT"/mekanism-gasinfusereject.XXXXXX)
export HORIZON_HOME=$SCRATCH/game
export HORIZON_LAUNCHER_HOME=$SCRATCH/launcher
export XDG_DATA_HOME=$SCRATCH/data
export XDG_CONFIG_HOME=$SCRATCH/config
export HORIZON_NO_AUDIO=1
mkdir -p "$(dirname "$SOCK")" "$XDG_CONFIG_HOME"
rm -f "$SOCK"
WORLD_NOW=MekanismGasinfuserEject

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
block_name() { ctl block "$1" "$2" "$3" | jq -r '.name // .block // empty'; }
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

INFUSER=mekanism:chemical_infuser
TANK=mekanism:basic_chemical_tank

# One infuser at X,64,0 with an oxygen tank west, a sulfur_dioxide tank south
# and an (empty) eject target tank east, charged with exactly one operation's
# 200 FE: after the operation the buffer is empty, so the machine cannot run
# its next draw and pull the ejected product back into an input tank (run
# 50922589902 saw 1 SO3 return to the left tank from the east tank on the acid
# row's pull while the machine still held energy).
setup_infuser() { # setup_infuser X
    local x=$1
    end "setblock $((x - 1)) 64 0 $TANK" >/dev/null
    end "setblock $x 64 1 $TANK" >/dev/null
    end "setblock $((x + 1)) 64 0 $TANK" >/dev/null
    end "setblock $x 64 0 $INFUSER" >/dev/null
    ctl wait 10 >/dev/null
    say "mekanism energy 200 $x 64 0" >/dev/null
    ctl wait 4 >/dev/null
    expect_chem "inserted 1 mekanism:oxygen into mekanism:basic_chemical_tank (1/64000)" -- insert 1 mekanism:oxygen "$((x - 1))" 64 0
    expect_chem "inserted 2 mekanism:sulfur_dioxide into mekanism:basic_chemical_tank (2/64000)" -- insert 2 mekanism:sulfur_dioxide "$x" 64 1
}

echo "== E1: infuser eject on - the centre sulfur_trioxide moves into the east tank =="
setup_infuser 0
expect_eject "eject: side east output" -- side east output 0 64 0
expect_eject "eject: on" -- on 0 64 0
expect_contains 0 64 0 "$INFUSER" "eject east"
wait_ticks 60
expect_chem "holds mekanism:sulfur_trioxide 2/64000" -- read 1 64 0
expect_contains 0 64 0 "$INFUSER" "output empty 0/10000"
expect_contains 0 64 0 "$INFUSER" "left empty 0/10000"
expect_saved 0 64 0 center_amount 0
shot gasinfuser-eject
if [ "$SELFTEST" = "eject" ]; then
    # Flipped on purpose: the eject must have emptied the machine, so this fails.
    east=$(chem_once read 1 64 0)
    echo "  selftest east read: $east"
    case "$east" in
        *sulfur_trioxide*) fail "selftest: expected the eject to leave the east tank empty, but it holds the sulfur_trioxide (the eject works)" ;;
    esac
fi
echo "  east tank parsed the sulfur_trioxide, infuser centre empty"

echo "== E2: control - eject off keeps the sulfur_trioxide in the centre tank, east tank empty =="
setup_infuser 4
wait_ticks 60
expect_contains 4 64 0 "$INFUSER" "output mekanism:sulfur_trioxide 2/10000"
expect_saved 4 64 0 center_amount 2
expect_chem "holds nothing 0/64000" -- read 5 64 0
echo "  machine kept the sulfur_trioxide, east tank empty"

echo "PASS: the Chemical Infuser's centre output tank runs the shared eject route (the east tank parsed mekanism:sulfur_trioxide while the centre tank emptied) with the eject-off control keeping its sulfur_trioxide and an empty east tank"
