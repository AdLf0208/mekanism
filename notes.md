# Mekanism → Horizon, slices 1–14 (the ore-processing machines, the cable, the chemical chain, the factories, the washer, the crystallizer, the crystal → shard leg, the four extra metals' ore chain, the smelting sweep and their storage-block and nugget family)

> **0.2.0 (2026-11-18): migrated to the flat SDK package** (`api = "0.2"`, one
> `impl mod_api::Hooks`, `src/runtime.rs` byte-identical, content at the package
> root). The registry closed this port's former submission **#780** with the
> `.hnmod` purge, and this version supersedes it. Everything below describing
> `mixins/`, the plan, `tools/horizon.py` and the split content `.hmod` is the
> **0.1.0 history**; [`## Migration to the SDK format`](#migration-to-the-sdk-format-020-2026-11-18)
> at the end is the current shape, the helper→hook table and the new traps.

Ported from **Mekanism 10.7.19.85** (`mekanism/Mekanism`, **MIT**), the exact
ATM10 jar `Mekanism-1.21.1-10.7.19.85.jar` (Modrinth SHA-1
`b78945c40cfe7640408f3fd1e44da385a8c8b805`, byte-identical to the pack's
`modlist.json` entry; provenance and hashes in
`ports/_shared/carry-work/mekanism/SOURCE.md`). Upstream behaviour was read
from tag `v1.21.1-10.7.19.85` (commit
`a00109e4856fd38b9c5b3dd7f22ce4a59cd65a80`) — analysis only, no Java code was
translated. See `FINDINGS.md` for the files read and the numbers.

**LOCAL-ONLY** until the maintainer approves publishing (ARCHITECTURE.md §8).
MIT is licence rank 0 (permissive); the approval is still required.

Status: **slices 1–7 implemented and verified in-game** — an Energized Smelter
(50 FE/t × 200 t, 20,000 FE buffer), an Enrichment Chamber on the same machine
core (ore → two dust, raw ore 3 → 4, raw block 1 → 12, plus the jar's other
recipes over items the port registers), a Crusher on the same core (the jar's
145 `mekanism:crushing` rows this port can finish), a Chemical Injection Chamber
(400 FE/t × 200 t, 160,000 FE buffer, a 210-unit gas tank it fills from a
neighbour through `mekanism:chemical`, the jar's 79 `mekanism:injecting` rows this
port can finish, the seven crystal → shard rows included), a Basic Energy Cube
(4,000,000 FE), a Basic Universal Cable (8,000 FE/t), the chemical capability
(one 64,000-unit tank block and a chemical item) and its two consumers (the
Chemical Injection Chamber and the Purification Chamber), and the **five basic
factories** — smelting, enriching, crushing, injecting and purifying — each
running three processes of the same recipe side by side over one buffer and, for
the two gas factories, one tank. **Slice 8** added the Chemical Washer (the port's
first fluid machine) and **slice 9** the Chemical Crystallizer; their sections
are below, and **slice 10** the four crystals that complete the crystallizer's seven slurries, and
**slice 11** the crystal → shard leg that carries every one of those crystals on into the injecting
chamber's shards, **slice 12** the rest of the ore chain for the four metals those crystals are
made of (clump → dirty dust → dust → ingot), with the port's first **enriching sweep** proving all
136 enriching rows in a real machine, and **slice 13** the smelting sweep (all 163 vanilla rows and
the jar's seven dust → ingot rows) plus the jar's four ingot → dust crushing rows, and **slice 14** the
four metals' storage-block and nugget family (four blocks, four nuggets and all sixteen of the jar's
recipes between them, each crafted in game). Everything else in Mekanism is a planned gap (below).

## Class + tier, approach, licence

- **Class `content`, tier `deep`** (`ports/ledger.csv`, from
  `ports/_shared/source-map/atm10-sources.csv`), licence **MIT → rank 0**.
- The **slice shape is machines** (BE, energy, recipes, menus), not the mod's
  whole deep tier: entities, renderers, dimensions and holographic multiblocks
  are deferred (`horizon/docs/modpacks.md`: a machines feature needs a block
  entity, its state in NBT, a container/menu, and the energy balance in its
  own tick).
- Queue position: the #2 core base by dependency weight (9 pending ATM10 mods
  require it); at licence rank 0, core, mechanics-first, it is a legitimate
  first Mekanism slice. Slice 2 continues the **ore-processing chain** in
  dependency order: every later ore machine (crusher, purification, injection,
  factories) is the same `ItemStackToItemStackRecipe` machine shape, so the
  chamber is the smallest next step that makes the chain produce dust and the
  smelter able to finish it.

## The pin, and a correction to ARCHITECTURE.md §3

Campaign pin **Horizon `1d63e0a5a37a7a708eb0b32b49bf0dfeb28ed8a9`**, mixins
**`5a64af938ec86b00d53d16a408aabc0038fb3e57`** (schema 6);
`compatibility.json` and `mixins/mekanism/horizon-mixin.toml` carry it, with
the `game.rs` hash `64813cf4…f80f`.

`ARCHITECTURE.md` §3 says "there is no FE hook yet". At this pin that is **no
longer true**: API **142** adds `native_block_entity_energy` (declare a block
entity's energy buffer — capacity, per-call insert/extract limits and the faces
each reaches; the amount is the int **`energy`** in the entity's saved
compound) plus the helpers `native_energy`, `native_energy_insert`,
`native_energy_extract` and `native_move_energy` (`docs/native-mods.md:1194`,
`crates/horizon-client/src/game/machines/native_energy.rs`). Both machines use
it, and so do the cube and the cable; the energy lives in each block entity's
NBT and the cable balances it on its own tick.

## Behaviour (slice 1)

| Machine | Upstream | This port |
|---|---|---|
| **Energized Smelter** | 50 FE/t, `BASE_TICKS_REQUIRED` 200 (10,000 FE per operation), buffer 20,000 FE, consumes one input item when the operation finishes, result is a stack | same constants (`SMELTER_OPERATION`, `SMELTER_CAPACITY`, `runtime::process_tick`); the input is consumed at the finish, not the start |
| progress rules | no energy → **held**; no/wrong input → **reset**; output full → held, no energy spent | same, as `IdleReason::{NoEnergy, NoInput, NoRecipe, NotEnoughInput, NoOutputSpace}` (unit-tested) |
| recipes | `mekanism:smelting`, and `MekanismRecipeType` adds **every `minecraft:smelting` recipe** to it | the port carries the 26.3 vanilla smelting table (73 recipe files expanded over item tags → 163 input→output rows), generated by `tools/gen_smelting.py` into `runtime.rs`, **plus** the jar's own three dust → ingot `minecraft:smelting` recipes (`MEKANISM_ROWS`) |
| slots / menu | input, output, energy slot (a battery item); Mekanism's own GUI | three slots at `0/1/2` (input 0, unused 1, output 2) shown as the vanilla **furnace menu**: its flame bar draws the stored energy fraction and its arrow the operation progress (`data = [energy·200/capacity, 200, progress, 200]`) |
| **Basic Energy Cube** | 4,000,000 FE, 4,000 FE/t (`EnergyCubeTier.BASIC`), no tick | same, through `native_block_entity_energy`; one call moves at most 4,000 FE (the tier rate; upstream's external automation is unlimited — a recorded deviation) |
| **Basic Universal Cable** | a buffered transmitter: an 8,000 FE buffer (`CableTier.BASIC`) that pulls from PULL sides and emits to acceptors each tick; cables share one network buffer | one 8,000 FE buffer per cable; on its own tick it pulls from every adjacent provider and pushes into every adjacent acceptor (`runtime::cable_plan`, unit-tested for the caps and conservation). A line relays hop by hop instead of as one shared buffer — a recorded deviation |

## Behaviour (slice 2): Enrichment Chamber

| | Upstream | This port |
|---|---|---|
| machine | `TileEntityEnrichmentChamber` on `TileEntityElectricMachine`/`TileEntityProgressMachine`/`TileEntityRecipeMachine` | the same shared core as the smelter (`runtime::process_tick`), differing only in the operation and the recipe table |
| energy | `UsageConfig.enrichmentChamber` **50 FE/t**, `StorageConfig.enrichmentChamber` **20,000 FE**, insert-only capability | `CHAMBER_USAGE`/`CHAMBER_CAPACITY`, same `native_block_entity_energy` buffer (all faces insert, none extract) |
| speed | `BASE_TICKS_REQUIRED` **200** ticks, so **10,000 FE per operation** | `CHAMBER_OPERATION = { ticks: 200, usage: 50 }` |
| recipe type | `mekanism:enriching` (`ItemStackToItemStackRecipe`); unlike `SMELTING`, no vanilla recipes are added | `runtime::enriching` table, generated by `tools/gen_enriching.py` from the jar's 322 `mekanism:enriching` recipes, kept where both sides exist in this port: **129 rows** |
| input count | `InputHelper.use` shrinks by the ingredient's count × operations; too few items is `NOT_ENOUGH_INPUT`, which **resets** the progress | `Recipe::input` (1, or 3 for raw ore); `IdleReason::NotEnoughInput` resets, unit-tested |
| ore → dust | `#c:ores/<material>` ×1 → **2** dust (processed/iron, gold, copper among the registered items) | `minecraft:iron_ore`/`deepslate_iron_ore` → 2 × `mekanism:dust_iron`, same for gold and copper |
| raw forms | `#c:raw_materials/<material>` ×**3** → **4** dust; `#c:storage_blocks/raw_<material>` ×1 → **12** dust | same three rows per material |
| other vanilla-item recipes | `#c:ores/coal` → 2 coal, diamond/emerald → 2, lapis/redstone → 12, quartz → 2, ancient debris → 2 scrap, `#c:gravels` → flint, `#c:sands` → gravel, `#c:gunpowders` → flint, and the jar's stone/tuff/deepslate/dye conversions | all carried (they are real enriching recipes whose items the port has) |
| dropped | recipes whose tag members or outputs the port does not register (`mekanism:dust_osmium`, `enriched_*`, `salt`, dyes from modded flowers, AE2/BoP/BWG compat) | skipped by the generator, which prints them; recorded as a gap |
| slots / menu | input/output/energy slots, Mekanism's own GUI | the same three-slot vanilla furnace menu as the smelter |
| block | `BlockFactoryMachine`, hardness 3.5 / resistance 16, `facing` × `active` states, the `mekanism:block/machine` model with the chamber's textures | barrel template (hardness 3.5 / resistance 16, stone sounds, requires a tool), the same `machine` model and the chamber's front/side/back/top/bottom textures; `open` replaces `active` and is never set, so the idle front shows — the smelter's recorded deviation |

### Hooks

| Hook (API) | Helper | What it does |
|---|---|---|
| `block_entity` (15/129) | `block_entity.rs` | Gives the four blocks a block entity. |
| `block_entity_ticks` (15) | `ticks.rs` | Both machines and the cable tick; the cube is storage only. |
| `block_entity_container` (16/17) | `container.rs` | Both machines' 3 slots (`minecraft:furnace`), hoppers fill slot 0 and take slot 2. |
| `block_entity_energy` (142) | `energy.rs` | The four buffers (`energy` in the saved compound). |
| `block_entity_tick` (17) | `tick.rs` | One machine tick (smelt or enrich) / move energy one tick. |
| `register_commands` (8) | `register.rs` | `/mekanism info\|energy\|progress`. |
| `perform_command` (8) | `perform.rs` | The command bodies. |

Harness addition (recorded, like `/enderstorage info`):
`/mekanism info <x> <y> <z>` prints a machine's FE, progress and slots;
`/mekanism energy <amount> <x> <y> <z>` (op 2) sets its FE;
`/mekanism progress <x> <y> <z>` prints a machine's progress. They are the
controls the in-game check uses; the machines work without them.

## Persistence: the reported slice-1 loss does not reproduce

Slice 1 recorded "one save + relaunch run lost the BE compound (energy/progress
reset)" and removed its persistence phase rather than leave a false claim. This
slice investigated it first (`systematic-debugging`) and **could not reproduce
it**; the phase is back, and it now passes.

Evidence (`tools/persist-repro.sh`, shipped so it can be re-run): a cube and a
smelter in The End, `/mekanism energy` values set, `data get block` read live,
save, quit (waiting for `session.lock` to go), relaunch the same world, read
again. Five runs, one variable each:

| Run | Save path | Cube FE | Smelter |
|---|---|---|---|
| 1 | `save` | 6666 → 6666 | progress 0, 2 ore + 2 ingots → same |
| 2 | `save-all` | 6666 → 6666 | same |
| 3 | none (quit's closing save) | 6666 → 6666 | same |
| 4 | `save` | 6666 → 6666 | same |
| 5 | `save`, after teleporting 3,000 blocks away and back (chunk unload + reload) | 6666 → 6666 | same |

(`data get block` also shows the live compound: `{..., energy: 6666}` and
`{..., energy: 0, progress: 0, Items: [...]}`, identical before and after.)

The code cannot lose it on any mutating path, which is why there is no fix to
make:

- every machine tick writes `energy`/`progress`/slots into the entity it is
  handed, and `put_back_mod_block_entity` marks the chunk modified
  (`native-hooks` at the pin: `crates/horizon-client/src/game/native_hooks.rs:11976-11989`);
- `/mekanism energy` writes through `native_with_mod_block_entity`, which
  marks the chunk modified (`native_hooks.rs:10668-10688`);
- a cable's cross-block moves write through `native_energy_store`, which marks
  it (`game/machines/native_energy.rs:81-90`);
- the port's own `support.rs` `mark_modified` (line 99) covers both machines'
  and the cable's ticks, and its only excluded outcomes (`NoEnergy`,
  `NoOutputSpace`) change nothing;
- saving encodes the compound with the entity (`save.rs:645-654`) and loading
  decodes it (`save.rs:923-933`); `save_level` writes every modified chunk that
  is loaded (`game.rs:16678-16684`) and the closing save does the same per
  stage (`game/saving.rs:148-171`).

So the earlier observation was either a harness mistake (a read at another
machine's position, or a relaunch racing the old process' save) or a
different port version; it is not reproducible here and no code path in the
port can drop the compound. The e2e now asserts it, so a regression would be
caught: after the whole scenario a smelter is left at **0 FE / progress
60/200 / 1 ore** (3,000 FE = exactly 60 ticks at 50 FE/t), a chamber at
**4,321 FE** and an uncabled cube at **6,666 FE**; `save`, quit, relaunch reads
all three back unchanged.

## Content (`.hmod`)

Carried from the jar: the two machines' plain model chain
(`mekanism:block/machine` + one model each), the smelter's six textures, the
chamber's seven plus its `front_active` texture (carried, unused: the idle
front shows, as the smelter does), the cube's and the cable's textures, the
three dusts' item models and textures, the upstream lang keys for the four
blocks and three items, and the four crafting recipes as they are (their
Mekanism ingredients do not exist yet, so they are not craftable — a
documented gap; the e2e gives the items).

Patched where the carry cannot work: upstream's cube and cable use **custom
model loaders** (`mekanism:energy_cube`, `mekanism:transmitter` with an OBJ),
which Horizon cannot load. The cube is a plain `block/cube_all` over
`mekanism:block/models/energy_cube`; the cable is a plain central post
(`[6,0,6]..[10,16,10]`) over its own texture, with matching `shapes` and
`collision_shapes`. Both machines' blockstates cover the barrel template's
`facing`×`open` (12 variants, one model), and the block declarations use the
upstream numbers (smelter and chamber 3.5/16, cube 2/2.4, cable 1/6; all
`requires_tool`, stone sounds). Loot tables are the 26.3 self-drop shape;
`data/minecraft/tags/block/mineable/pickaxe.json` lists the four.

The three dusts are plain items on the `minecraft:gunpowder` template (stack
64) with the jar's `item/generated` models and textures.

## Gaps / deviations

1. **The rest of Mekanism.** Ore processing beyond smelting, enriching,
   crushing and injection (Purification and the Ore Washer — both need a second
   gas/fluid input — plus factories and the rest of the chain from the shards
   onward: the shards → clumps → dirty dust → dust steps need the purification
   chamber and the crusher on this port's items), factories, the
   advanced/elite/ultimate tiers, the creative cube, upgrades, side
   configuration, redstone control, ejectors, the Configurator, the gas system,
   the Metallurgic Infuser, thermal distillation, the Digital Miner, the
   Teleporter, jetpacks/armour and the multiblocks are **not ported**.
   `FINDINGS.md` lists the next slices in dependency order.
2. **The enrichment table is the jar's recipes over the items this port
   registers**: 129 of 322 rows. Osmium/tin/lead/uranium dusts and their ores,
   the `enriched_*` items, `salt`, `hdpe_sheet`, dye-from-flower recipes and
   the AE2/Biomes O' Plenty/Biomes We've Gone compat recipes are dropped
   because one side does not exist yet (`tools/gen_enriching.py` prints every
   skipped file). Adding a modded ore later means adding its tag members to
   the generator's `TAGS`.
3. **No pipes or hoppers in the check**: the chamber's two dust are read out of
   its menu and given to the smelter's input with `item replace`, standing in
   for the transport a later slice (or a hopper — the containers already
   declare their input/output faces) would provide.
4. **The machines' GUIs** are the vanilla furnace menu (3 slots, flame and
   arrow bars); Mekanism's own machine screen, its energy gauge and its
   side-config buttons are not drawn.
5. **The cube and the cable models** are plain replacements for upstream's
   custom model loaders; the cable does not draw connecting arms and the cube
   does not draw its port panels/LEDs.
6. **Recipes are not craftable**: the carried recipes need
   `mekanism:steel_casing`, `mekanism:alloys/basic`, `c:circuits/basic`,
   `c:ingots/steel`, `mekanism:energy_tablet`, `c:dusts/redstone` and
   `c:ingots/iron`, which the port does not register. The machines are given
   by command in the check.
7. **One cable call moves at most 4,000 FE per side for the cube** (the tier
   rate), while upstream's external automation is unlimited; the cable itself
   is capped at its 8,000 FE buffer. A cable line relays hop by hop instead of
   through one shared network buffer.
8. **No energy item**: the machines' energy slot is unused and there is no
   energy tablet (`native_item_energy_buffer`, API 307, would be the hook).
9. **Breaking a machine** drops the block item only; upstream copies the
   machine's energy and contents into the item (`mekanism:energy`, `:items`
   components), which the port does not.
10. **No `active` block state** on either machine (upstream swaps the front
    texture), so both always show the idle front.
11. **No config file**: the upstream usage/storage values are the compiled
    defaults (50 FE/t and 20,000 FE for each machine; 4,000,000/4,000 for the
    cube; 8,000 for the cable).

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

## Verification

Pin **`1d63e0a5a37a7a708eb0b32b49bf0dfeb28ed8a9`**, mixins
**`5a64af938ec86b00d53d16a408aabc0038fb3e57`** (schema 6). Every build, test
and e2e ran through `ports/tools/build-slot.sh` (never a bare `cargo`,
`CARGO_INCREMENTAL=0`, no `--target-dir`), with
`--horizon ports/_shared/pins/horizon-1d63e0a`; the e2e used the pin-matched
shared `horizon-ctl` (`ports/_shared/bin/horizon-1d63e0a5/`). The RED run
(`unit-red.log`) is the new tests before the feature existed (47 errors).

### Ladder

| Step | Command (through the slot runner) | Result |
|---|---|---|
| runtime tests (RED) | `cargo test --offline` before the chamber existed | **47 errors**, the new tests' API missing (`unit-red.log`) |
| runtime tests | `cargo test --offline` in the port | **33 passed**, 0 failed |
| runtime lints | `cargo clippy --all-targets --offline -- -D warnings` | exit 0, **0 warnings** |
| format | `cargo fmt --check` | clean |
| recipe tables | `tools/gen_smelting.py --check`, `tools/gen_enriching.py --check` | 163 smelting rows; **129 enriching rows** from 322 jar recipes (202 skipped) |
| stage | `tools/horizon.py stage` | exit 0, 7 injections, 2 modules |
| check | `tools/horizon.py check` | `cargo_exit: 0`, **0 warnings** (`target/horizon-check.log`) |
| embedded test | `tools/horizon.py test` | `test result: ok. **33 passed**; 0 failed; 1240 filtered out`, `cargo_exit: 0` |
| fast build | `tools/horizon.py build` | `cargo_exit: 0` (game binary in the slot) |
| e2e | `build-slot.sh e2e -- … -- tools/e2e.sh` | **PASS, `EXIT:0`** |
| differential | `NOCABLE=1 tools/e2e.sh` | **PASS, `EXIT:0`** (no energy reaches either machine) |
| fail-capable run | `SELFTEST=1 tools/e2e.sh` | **FAIL as required** (non-zero) |

All of the above (the three e2e variants, the staged check and test on the final
tree, the content build and the native package) also ran in a single slot lease
through `tools/final-evidence.sh`; every line below comes from that final run.

### The in-game check (evidence `ports/_shared/evidence/mekanism/e2e-default.log`)

The End arena, y=64: smelter `0,64,0` + cable `1,64,0` + cube `2,64,0`; chamber
`0,64,12` + cable `1,64,12` + cube `2,64,12`; a smelter with no energy input
(`0,64,4`), a cube-and-smelter pair with no cable (`0/2,64,8`), a chamber with
no cable (`0,64,16` + cube `2,64,16`) and a chamber with an unenrichable input
(`0,64,20`). Quoted verbatim:

```
== the machines place and their block entities answer ==
  info(0,64,0): mekanism:energized_smelter: 0/20000 FE, progress 0/200, input empty x0, output empty x0
  info(2,64,0): mekanism:basic_energy_cube: 0/4000000 FE, progress 0/0, input empty x0, output empty x0
  info(0,64,12): mekanism:enrichment_chamber: 0/20000 FE, progress 0/200, input empty x0, output empty x0
  info(1,64,0): mekanism:basic_universal_cable: 0/8000 FE, progress 0/0, input empty x0, output empty x0
  info(1,64,12): mekanism:basic_universal_cable: 0/8000 FE, progress 0/0, input empty x0, output empty x0
== control 1: no energy, so an ore does not smelt ==
  info(0,64,0): mekanism:energized_smelter: 0/20000 FE, progress 0/200, input minecraft:iron_ore x1, output empty x0
== the cube charges, and the cable moves the energy to the smelter ==
  energy(0,64,0): 7700
  energy(2,64,0): 0
== two ore smelt into two iron ingots over two operations ==
  info(0,64,0): mekanism:energized_smelter: 5450/20000 FE, progress 91/200, input minecraft:iron_ore x2, output empty x0
  info(0,64,0): mekanism:energized_smelter: 5350/20000 FE, progress 0/200, input empty x0, output minecraft:iron_ingot x2
== control 2: an unsmeltable input makes no progress and burns nothing ==
  info(0,64,4): mekanism:energized_smelter: 10000/20000 FE, progress 0/200, input minecraft:diamond x1, output empty x0
  energy(0,64,4): 10000
== control 3: a cube beside a smelter with no cable transfers nothing, and one operation costs 10,000 FE ==
  info(0,64,8): mekanism:energized_smelter: 10000/20000 FE, progress 0/200, input empty x0, output minecraft:iron_ingot x1
  energy(0,64,8): 10000
  energy(2,64,8): 10000
== the chamber enriches one ore into two iron dust, fed by the cable ==
  info(0,64,12): mekanism:enrichment_chamber: 0/20000 FE, progress 0/200, input minecraft:iron_ore x1, output empty x0
  info(0,64,12): mekanism:enrichment_chamber: 10000/20000 FE, progress 0/200, input empty x0, output mekanism:dust_iron x2
  energy(0,64,12): 10000
== the chamber opens its three-slot menu, holding the two dust ==
== the chain: the chamber's two dust smelt into two more iron ingots ==
  info(0,64,0): mekanism:energized_smelter: 0/20000 FE, progress 0/200, input mekanism:dust_iron x2, output minecraft:iron_ingot x2
  info(0,64,0): mekanism:energized_smelter: 0/20000 FE, progress 0/200, input empty x0, output minecraft:iron_ingot x4
  energy(0,64,0): 0
== control 4: an input the chamber has no recipe for burns nothing ==
  info(0,64,20): mekanism:enrichment_chamber: 10000/20000 FE, progress 0/200, input minecraft:diamond x1, output empty x0
  energy(0,64,20): 10000
== control 5: a charged cube with no cable to the chamber transfers nothing ==
  energy(0,64,16): 0
  energy(2,64,16): 10000
== persistence: save, quit and relaunch read the block entities back ==
  before save, smelter: mekanism:energized_smelter: 0/20000 FE, progress 60/200, input minecraft:iron_ore x1, output minecraft:iron_ingot x4
  before save, chamber: mekanism:enrichment_chamber: 4321/20000 FE, progress 0/200, input empty x0, output empty x0
  before save, cube:    mekanism:basic_energy_cube: 6666/4000000 FE, progress 0/0, input empty x0, output empty x0
  after relaunch, smelter: mekanism:energized_smelter: 0/20000 FE, progress 60/200, input minecraft:iron_ore x1, output minecraft:iron_ingot x4
  info(0,64,16): mekanism:enrichment_chamber: 4321/20000 FE, progress 0/200, input empty x0, output empty x0
  info(2,64,16): mekanism:basic_energy_cube: 6666/4000000 FE, progress 0/0, input empty x0, output empty x0
  (the saved compound survives: FE, progress and slots read back)
PASS: the smelter, cube, cable and enrichment chamber work end to end - the cube's FE reaches the chamber through the cable and turns one ore into two dust, that dust smelts into two ingots, an unsmeltable input and an uncabled neighbour do nothing, both three-slot menus open, and the machines' FE, progress and slots survive a save and relaunch
EXIT:0
```

What the numbers prove:

- the cable moved all 10,000 FE from the cube into the smelter, which spent
  46 ticks × 50 FE before the reading: **7,700 = 10,000 − 2,300**, so the
  transfer **conserves energy** (the cube reads 0 and the cable keeps nothing);
- two ore became **two iron ingots** over two operations, leaving 5,350 FE;
- an unsmeltable input left the progress at 0 and the 10,000 FE untouched;
- a cube beside a smelter with **no cable** kept all 10,000 FE while that
  smelter smelted exactly one ore for exactly 10,000 FE — the differential
  shows the cable is what moves the energy, and pins the per-operation cost;
- the chamber's cube delivered its whole 20,000 FE through the second cable;
  one enriching operation cost 10,000 and left **10,000**, and the output slot
  held **`mekanism:dust_iron` ×2** — the ore → 2 dust behaviour, over the
  cable, with both menus opening;
- the two dust then smelted into **two more ingots** (the output slot goes from
  2 to 4), which is the completed chain ore → dust → ingot, and the smelter
  read 0 FE afterwards: exactly two operations of 10,000 FE each;
- a diamond in the chamber made no progress and burned nothing, and a charged
  cube with no cable to its chamber transferred nothing;
- after `save`, quit and relaunch the smelter still read `0/20000 FE, progress
  60/200, input minecraft:iron_ore x1, output minecraft:iron_ingot x4`, the
  chamber `4321/20000 FE` and the cube `6666/4000000 FE` — energy, progress and
  slots all survived the round trip (the section above explains why the
  slice-1 loss did not reproduce).

### The differential without the cable (evidence `e2e-nocable.log`)

`NOCABLE=1` runs the same scenario with no cable in either row: the charged
cubes keep all **10,000 / 20,000 FE**, the smelter stays at **0 FE** and its two
ore never smelt, and the chamber stays at **0 FE** with its ore untouched
(`progress 0/200, input minecraft:iron_ore x1, output empty x0`). The
persistence phase still passes (the smelter at progress 60, the chamber 4,321,
the cube 6,666). `PASS`, `EXIT:0`.

### Fail-capable check (evidence `e2e-selftest.log`)

`SELFTEST=1` flips the smelting assertion (the output must stay empty). The
same scenario then **fails** as required:

```
FAIL: expected /mekanism info at 0,64,0 to say 'output empty x0', got
'mekanism:energized_smelter: 5350/20000 FE, progress 0/200, input empty x0,
output minecraft:iron_ingot x2'
```

Two earlier attempts also failed on real mismatches while the phases were
being made deterministic (`e2e-attempt-short-output.log`: the smelter already
held two ingots, so the chain ends at four; `e2e-attempt-residual-energy.log`:
a machine still holding energy had already started the operation when its
value was set), so the assertions bite.

### Content package

`content/` built with the pin's `cargo-horizon-mod`:
`mekanism.hmod` **24,322 B**, SHA-256
`bd59bc76fe53984536780f365119bc80a35fc9958de7fa42ab9166a86fe1017e`, **56
entries** (four blocks, three dust items, the models/textures/blockstates/lang,
the four carried recipes, four loot tables, the pickaxe tag and the creative
tab); `horizon-mod check --json` reports content only, API 0.2,
`"capabilities":["registries"]`, no code.

Load check (`tools/hmod-load.sh`, evidence `hmod-load.log`): the shared
unmodded `1d63e0a5` game with `--dev-mod mekanism.hmod` registers the four
blocks (`mekanism:energized_smelter`, `basic_energy_cube`,
`basic_universal_cable`, `enrichment_chamber`) and gives the smelter and
`mekanism:dust_iron` items; the **same world without `--dev-mod`** answers
`Unknown block type` for the smelter and the chamber, so the check cannot pass
vacuously.

### Native package

`tools/package.py`: `mekanism-0.1.0.hnmod` **19,911 B**, SHA-256
`79315d9cd0c10942db65a1576ab7461009904f0d978a0bbee169eafc0f3e6e03`, 11
entries; `horizon-native.json` pins `horizon` = the campaign pin and `mixins` =
`5a64af93…`, game 26.3, schema 1.

## Embedded content (AE2 pattern) — the port is one `.hnmod`

The registry stores **one file per project** (`AGENT_PLAYBOOK.md` §1.0): an
`.hnmod` is code-only and an `.hmod` is content, so the split port above could
not be listed faithfully. It now ships its content **inside** the bundle, the
pattern `charginggadgets` proved in game (PR #526) and `ARCHITECTURE.md` §8
records as accepted by the gate:

- **`mixins/mekanism/data/mekanism-content.hmod`** — the built
  `content/mekanism.hmod`, byte for byte (`tools/package.sh` builds and syncs
  it; `tools/package.py` refuses a copy that differs).
- **`mixins/mekanism/embedded_content.rs`** with the one `embedded-content`
  injection (HEAD, cancellable, `target = "horizon_client::game::mods::content_root"`,
  bindings `root`/`enabled`/`dev`): `native_data!` compiles the `.hmod` into the
  game, the helper writes it to `.horizon-cache/mekanism-embedded-content.hmod`
  when the copy on disk differs, appends it to the dev list and breaks out of
  `content_root` with the extended list. An installed copy of the mod still
  wins (it is found first and the id dedupes).
- **`tools/package.py`** packs `mixins/<id>/data/` into the archive
  (`docs/native-mods.md`, "Data files") and **`tools/package.sh`** rebuilds the
  `.hmod`, syncs it, writes the `.hnmod` into the port root (never `target/`)
  and runs `cargo horizon-mod check <file> --kind native-mod`.
- **`tools/ladder-embed.sh`** is the ladder (the content build must run
  **before** `stage`: the injected module's `native_data!` reads the staged
  `native-data/mekanism/`), and **`tools/e2e-embed.sh`** runs both game legs in
  one lease.

Artifacts and evidence (this pin, 2026-11-10):

| Item | Evidence | Result |
|---|---|---|
| `.hnmod` (content embedded) | `ports/mekanism/mekanism.hnmod` | **36,422 B**, SHA-256 `66ae69763229c005bf7db6643bbecce273869e8f2eca988f6de3ee57edcac0b4`, **13 entries** incl. `mixins/mekanism/data/mekanism-content.hmod` (24,322 B, `bd59bc76…1017e`) |
| native check | `package.log` (`target/ladder/check-native.log`) | `mekanism 0.1.0 (native-mod, format native-1/1d63e0a5…/5a64af93…, for 26.3)` — passes |
| ladder | `fmt.log`, `clippy.log`, `test-green.log`, `stage.log`, `check.log`, `test.log`, `build.log` | fmt clean, clippy `-D warnings` clean, 33 pure tests, stage/check **exit 0**, embedded test **33 passed**, fast build |
| e2e, one file only (`EMBEDDED=1`, no `--dev-mod`) | `e2e-embedded.log` | **PASS**, `EXIT:0`: control leg first (same binary, `.horizon-cache` unusable → `minecraft:air` at both probe positions, `Unknown block type`, while `/mekanism info` still answers `No block entity there.`), then the whole smelter/cube/cable/chamber scenario and the save+relaunch |
| embed fail-capability | `e2e-embedded-selftest.log` | `EMBEDDED=1 SELFTEST=1` → the flipped enrichment assertion fails, `EXIT:1` |

Harness facts this slice added:

- **Beware the runner's lease fd (2026-11-10).** Between ~13:00 and 14:35 every
  `python3 tools/horizon.py build` failed `cargo_exit: 101` with `could not
  parse/generate dep info at …/deps/<crate>-<hash>.d: No such file or
  directory` on five attempts, locally and on the second machine. The cause was
  campaign-wide, not this port: a closed `flock` fd made the lease a no-op, so
  jobs shared a slot and deleted each other's `stage/modded`
  (`AGENTS.md`, "Never close the lease fd in the parent shell"). After the fix
  the selftest leg was re-run and the superseded `e2e-selftest.log` (2026-11-08,
  pre-embedding) was replaced with a proper `FAIL: expected /mekanism info at
  0,64,0 to say 'output empty x0'` + `EXIT:1` verdict.
- **`native_data!` resolves against the staged `native-data/<mod>/`**, so the
  ladder must build the content and copy it into `mixins/<id>/data/` before
  `stage`; packaging after `build` alone fails `check` with
  `couldn't read …/native-data/mekanism/mekanism-content.hmod`.
- **The End's exit portal sits at 0,64,0** (bedrock) — a control that expects
  `minecraft:air` there fails for the wrong reason. The control now probes
  (8,64,8) and (10,64,8), inside the arena's cleared volume.
- **A control leg needs its own scratch home and working directory.** Sharing
  `HORIZON_HOME` and the game folder with the main run mixed the two sessions'
  `latest.log` (the main run's `/mekanism info` replies went missing) and left a
  world-lock race; the control now runs in `$SCRATCH/control` with its own
  `HORIZON_HOME`/`XDG_*`, and the closed subshell propagates its failure.
- `latest.log` is still the primary read for `/mekanism` replies, but
  `info_once` now falls back to `ctl messages` for the line, which removed the
  remaining empty-reply flake.

### Known pin/harness findings

- **Persistence**: five save/relaunch runs at this pin keep a mod block
  entity's compound (`energy`, `progress`, `Items`), including across a chunk
  unload; the slice-1 note that one run lost it did not reproduce (see the
  section above, which lists the code paths that make it impossible to lose).
- `ctl messages` reads the window client's chat, whose sync trails the server;
  the e2e reads the game's `latest.log` for `/mekanism` replies instead.
- A leftover `horizon-client` from another port's load check held a slot lock
  for 3½ hours (a leaked inherited lock fd); it was killed to free the queue.

## Reviewer repairs (2026-11-11) — PR review items and what changed


Each item below is quoted from `ports/_shared/horizon-mods/reviews/pr-*-mekanism.md` (the review is the specification), with what this repair did about it.

- **Reviewer:** [P1] the four machines cannot be crafted: recipes need unregistered items/tags, and the cube used the unimplemented `mekanism:mek_data` type
  **Repair:** Fixed in content: the four block recipes are now `minecraft:crafting_shaped` with the mod's own patterns and vanilla stand-ins (iron/redstone/glass/copper, iron block for the casing, redstone block for the tablet), so this slice can craft its own blocks without the absent steel/alloy/circuit content. Recorded in the description as a deviation.
- **Reviewer:** [P2] the cube's menu and side configuration are advertised but not implemented
  **Repair:** Corrected in the entry: the description now says the cube has **no menu and no side configuration** and that all six faces are inputs and outputs.
- **Reviewer:** licence notice
  **Repair:** `LICENSE` + `LICENSE-NOTICE.md` in the `.hnmod`, `data/mekanism/license/` in the carried `.hmod`.
- **Reviewer:** registry artifact delivery
  **Repair:** **Staging (orchestrator, not ours)**: the artifact is not in registry release/staging as `<sha256>.<ext>`; the orchestrator answers it with `horizon-mods#686` (no write access to the registry's releases). Every repackaged artifact below has a fresh sha256 for that re-push, and the author release must be re-uploaded from the port repository.

Skills: superpowers/using-superpowers,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

## Migration to the SDK format (0.2.0, 2026-11-18)

Horizon's mod-API merge (#16941, launcher ≥ 0.2.70; PR #17992 removes the old files) retired
`.hnmod`: on 2026-11-18 the registry closed **#780** (`mekanism` 0.1.0) with that single reason, and
an `.hnmod` no longer loads. **0.2.0** is the same behaviour republished as one flat SDK `.hmod`.
Pins: SDK nightly **`0b14f8acfd97fa2c750e42795249dcc981178ca4`** (`package_format` 6,
`content_api` "0.2", rust 1.99.1), mixins
**`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`**, launcher 0.2.78, `cargo-horizon-mod` from
`horizon-rust/horizon@main`. The pinned SDK is cached in-tree at `../_shared/sdk/0b14f8a/` and
fetched into `.horizon/sdk/` (gitignored) by the build.

**Order done, in the brief's order:** the retired paths were moved into
`../_shared/evidence/mekanism/retired-hnmod-0.1.0/` **before** the first `cargo horizon-mod build`
(the tool refuses a root holding retired package paths); `src/runtime.rs` was copied with `cp` and
proved with `cmp` + `sha256sum` (`dc2dc959…b6e90`); `cargo test` ran green on the new crate
**before any glue existed** (33 runtime tests); the glue's tests were written first and ran **red on
`todo!()`** (`7 failed … not yet implemented`); then the glue was implemented and the whole crate went
green (41 tests).

### File map (0.1.0 → 0.2.0)

| 0.1.0 path | Now | Evidence |
|---|---|---|
| `mixins/mekanism/runtime.rs` | `src/runtime.rs`, **byte-identical** (`cp`, `cmp`, and the packaged entry's sha256) | `retired-hnmod-0.1.0/mixins/mekanism/runtime.rs` |
| `mixins/mekanism/support.rs` (480 lines, `mekanism_state`) | `src/support.rs` (the declarations, the two Parts, the command bodies) + `src/lib.rs` (the one `Hooks`) | `retired-hnmod-0.1.0/mixins/mekanism/support.rs` |
| `mixins/mekanism/horizon-mixin.toml` (`[[module]]` ×2, `[[injection]]` ×8) | no plan: `Registrar` declarations and typed `Hooks`/Part methods | `retired-hnmod-0.1.0/mixins/` |
| `mixins/mekanism/data/mekanism-content.hmod` + `embedded_content.rs` (AE2 pattern) | **gone**: the package carries `assets/` and `data/` itself | `retired-hnmod-0.1.0/mixins/` |
| `content/` (`horizon-mod.toml`, `assets/`, `data/`, `mekanism.hmod`) | the package root: `horizon-mod.toml`, `assets/`, `data/` | `retired-hnmod-0.1.0/content/`, `…/mekanism-0.1.0-content.hmod` |
| `mekanism.hnmod` (39,122 B, embedded content) | `mekanism.hmod` (57,808 B: code **and** content) | `retired-hnmod-0.1.0/mekanism.hnmod` |
| the reviewed content rebuild (25,796 B, with `data/mekanism/license/`) | re-carried: the same 57 files, licence copies included | `retired-hnmod-0.1.0/mekanism.hmod` |
| `compatibility.json`, `rust-toolchain.toml`, `horizon-native.json` | `[native]` in `horizon-mod.toml`; the pinned commit decides the toolchain | `retired-hnmod-0.1.0/` |
| `tools/horizon.py`, `package.py`, `package.sh`, `test_stage.py`, `test_template.py`, `stamp_license.py`, `hmod-load.sh`, `check-native.sh`, `ladder-embed.sh`, `e2e-embed.sh`, `selftest-embed.sh`, `final-evidence.sh`, `tools/audit/`, `.github/workflows/ci.yml`, the port `AGENTS.md` | deleted: staging, `.hnmod` packaging, the plugin-injection audit and the embedded-content drivers belong to the retired format | `retired-hnmod-0.1.0/tools/`, `…/.github/`, `…/AGENTS.md` |
| `Cargo.lock` | not kept: it is packed and changes the artifact (trap 12) | not kept |

**Kept and updated:** `tools/e2e.sh` (a launcher-built game: `GAME=`, optional `CONTROL_GAME=`,
`SELFTEST=1` kept), `tools/persist-repro.sh` (same launch shape), `tools/gen_smelting.py` and
`tools/gen_enriching.py` (now writing and checking `src/runtime.rs`), `notes.md`, `FINDINGS.md`,
`VALIDATION.md`, `README.md`, `LICENSE`, `LICENSE-NOTICE.md`.

**Content carry, diffed:** the 55 carried files under `assets/` (38) and `data/` (17) were compared
byte for byte against the retired content artifact — **0 differing**. Two files are **added**:
`data/mekanism/license/{license,notice}.txt`, byte-identical to `LICENSE` and `LICENSE-NOTICE.md`,
which is what the reviewed 0.1.0 content rebuild shipped (the reviewer's licence item). The new
package carries 57 content files, 3 `src/` files, 4 root documents, 2 manifests and `uses.json`:
66 entries.

### Helper → hook table (every former `[[injection]]` and `[[module]]`)

| 0.1.0 injection (hook, API) / module | 0.2.0 | Mapping notes |
|---|---|---|
| `[[module]] runtime` (`mekanism`) | `pub mod runtime;` in `src/lib.rs` | an ordinary module now; `pub` so its items are not `dead_code` |
| `[[module]] state` (`mekanism_state`) | `mod support;` | the glue, no `//!`-free constraint any more (that was the old planner) |
| `embedded-content` (`content_root` HEAD, cancellable) | **none** | one `.hmod` carries the content and the code; the helper existed only to smuggle a separate `.hmod` in |
| `block-entity` (`block_entity`, 15/129) | **declarations**: `registrar.block_entity_type("energized_smelter"/"enrichment_chamber"/"basic_energy_cube"/"basic_universal_cable").blocks(&[..]).build()` | the old hook answered `Compound::new()` for the four blocks; a declared type already starts with an empty compound, so no `BlockEntityPart::block_entity` is needed |
| `block-entity-ticks` (`block_entity_ticks`, 15) | `BlockEntityPart::block_entity_ticks` → `event.ticks = true` on `MachinePart` (smelter, chamber) and `CablePart` | the cube is storage only and carries no Part, so it never ticks (as 0.1.0) |
| `block-entity-container` (`block_entity_container`, 16/17) | `registrar.block_container(&block, support::container())` for the smelter and the chamber | 3 slots, every face reaches all three, inputs `[0]`, outputs `[2]`, `minecraft:furnace` — unchanged |
| `block-entity-energy` (`block_entity_energy`, 142) | `registrar.block_energy(&block, …)` ×4: `machine_battery(20_000)`, `cube_battery()`, `cable_battery()` | the amount stays the int `energy` in the saved compound; the limits and faces are unchanged |
| `block-entity-tick` (`block_entity_tick`, 17) | `BlockEntityPart::block_entity_tick` → `MachinePart` / `CablePart` | `event.pos`, `event.entity.{nbt,items,data}`, `event.reply` replace the old bindings; the machines' and the cable's own id tests are gone (a Part only hears its own type) |
| `register-commands` (`register_commands`, 8) | `Hooks::register_commands` (`event.commands`) | same three usages: `mekanism info <pos:block_pos>`, `mekanism energy <amount:integer> <pos:block_pos>` (op 2), `mekanism progress <pos:block_pos>` |
| `perform-command` (`perform_command`, 8, string words) | `Hooks::run_mod_command` (`CommandInvocation`) | typed `BlockPos`/`Integer`; `Flow::Cancel` = handled; the answer text is byte-identical to 0.1.0 |

The engine calls inside the glue moved too, and each has one successor:

| 0.1.0 call | 0.2.0 |
|---|---|
| `game.native_max_stack_size(&item)` | `host.max_stack_size(item_key)` |
| `game.native_energy(&dim, at, side)` | `level.capability(host, &ENERGY, at, Some(side))` + `EnergyHandler::{amount, capacity}` |
| `game.native_energy_extract` / `native_energy_insert` | `EnergyHandler::extract` / `::insert` inside `host.transaction(…)` |
| `game.native_with_mod_block_entity(pos, f)` | `host.block_entity(level, pos)` → `BlockEntityRef::{data, item_slot, merge_data}` |
| `game.world.modified.insert((chunk))` | the tick reply: `Changed` by default, `Unchanged` for an idle machine (no energy / no output room) |
| `entity.data[0..4]` (menu bars) | the tick payload's `data` slots, the documented field of a mod block entity |
| `NativeCommand::new` / `::op` | `Command::new` / `Command::op` |
| `game.native_feedback(Text::literal(..))` | `host.commands().feedback(Text::literal(..))` |
| `/mekanism` at a foreign block entity | `None` → "No block entity there." (0.1.0 never saw one: `native_with_mod_block_entity` filters to this mod's own entities) |

### The ladder (one build slot, `CARGO_INCREMENTAL=0`, no `--target-dir`)

`build-slot.sh` still speaks the retired `tools/horizon.py`, so it is used as the **slot guard**
(`BUILD_LOCAL=1`), with the SDK ladder run directly in the port: there is no staging step and no
staged tree.

| Step | Command | Result |
|---|---|---|
| runtime tests before any glue | `cargo test --offline` | **33 passed**, 0 failed |
| glue red | `cargo test --offline` with the glue's tests written and its bodies `todo!()` | **7 failed** (`not yet implemented`), 33 passed — `../_shared/evidence/mekanism/sdk-unit-red.log` |
| tests | `cargo test --offline` | **42 passed**, 0 failed (33 `runtime::`, 9 `support::`) — `sdk-test.log` |
| lints | `cargo clippy --all-targets -- -D warnings` | exit 0, 0 warnings — `sdk-clippy.log` |
| format | `cargo fmt --check` (**not** `--all`) | clean — `sdk-fmt.log` |
| recipe tables | `gen_smelting.py --check`, `gen_enriching.py --check` | 163 smelting rows; 129 enriching rows (202 skipped) |
| package | `rm -f Cargo.lock && cargo horizon-mod build` | `Built ./target/horizon-mod/mekanism.hmod` — `sdk-build.log` |
| second build | the same again | **identical bytes** — `sdk-reproducible.txt` |
| registry check | `cargo horizon-mod check mekanism.hmod` | `mekanism 0.2.0 (native-mod, format native-1/0b14f8a…/e59da90…, for 26.3)` / `57566 bytes, SHA-256 86c2d94a…bda8, unsigned`, **exit 0** — `sdk-check.log`, `sdk-check-json.log` |
| fits | `cargo horizon-mod fits mekanism.hmod --build nightly` | `0b14f8a  made for`, exit 0 — `sdk-fits.log` |
| runtime untouched | `unzip -p mekanism.hmod src/runtime.rs \| sha256sum` | `dc2dc959…b6e90` = the retired file — `sdk-runtime-sha256.txt` |
| entries | `unzip -l mekanism.hmod` | **66 files**, **no `Cargo.lock`** — `sdk-entries.txt` |
| surface | `unzip -p mekanism.hmod uses.json` | **286 entries** — `sdk-uses.json`, `sdk-uses-summary.txt` |

`uses.json` in one line: 8 hooks (`block_entity`, `block_entity_ticks`, `block_entity_tick`,
`register_commands`, `run_mod_command` and the macro's block/item/command subscriptions), 29 methods
(including `DefaultCapabilitiesRegistrar::block_container`/`block_energy`,
`EnergyHandler::{amount,capacity,insert,extract}`, `HostTransaction::transaction`,
`BlockEntityPart::block_entity_tick`, `Commands::feedback`), the `horizon:energy` capability, 63
handles, 144 types and both macros.

### Gaps after the migration

Everything in *Gaps / deviations* above still stands (the rest of Mekanism, the 129-of-322 enriching
table, no pipes, the vanilla furnace GUI, plain cube/cable models, recipes, the 4,000 FE cable call,
no energy item, no `active` state, no config). Added by this format:

1. **No 0.2.0 in-game run.** A native `.hmod` is compiled by the launcher
   (`horizon-launcher native-build . --trust-native-code`), and `horizon-launcher` is not installed
   here, so there is no `0b14f8a` client for `tools/e2e.sh`. The 0.1.0 runs (the scenario, the
   no-cable differential and the selftest) remain the behaviour's evidence for a `runtime.rs` that
   is byte-identical; what changed is the transport, not the rules.
2. **The cable measures its moves instead of planning them** (below), so `runtime::cable_plan`,
   `Endpoint`, `Move` and `Plan` are tested but no longer called by the glue. The arithmetic that
   decides each move (`energy_after_extract`, `energy_after_insert`, `clamp_energy`) is still the
   runtime's.
3. **No `/mekanism` usage text.** Brigadier parses `<pos:block_pos>` and `<amount:integer>` before the
   hook runs, so a malformed command never reaches it; the three "Usage: …" answers of 0.1.0 are
   unreachable and gone. No e2e assertion used them.
4. **No log lines.** The SDK exports no logger and a native mod may not add a crate; the retired
   bundled `log::warn!` lived in the embedded-content helper, which has no successor.
5. **The chunk is dirtied by the tick reply**, not by `game.world.modified.insert`: an idle machine
   (no energy or no output room) answers `Unchanged`, and the engine leaves the chunk and the
   containers alone. Observable only as fewer chunk saves, not as different behaviour.
6. **The two tick bodies are not unit-tested.** What they *declare* and the state they write are
   (`support::tests`), and the arithmetic under them is (`runtime::tests`), but the per-face cable
   loop and the tick's slot/menu writes need a `ServerHost`: the SDK offers a fake one only through
   `mod_api::testing`, gated on a `testing` feature this package's manifest must not add (it would
   change the artifact's Cargo.toml). Their proof is the in-game leg — which is gap 1. A future
   slice can either take that feature deliberately or drive the loop through a command.

### `## Upstream defects fixed`

None found in this migration. The 0.1.0 slice recorded deviations (the 4,000 FE cable call, the
vanilla furnace menu, the plain models), not defects.

### Behaviour that changed with the format (deliberate, and why)

- **The cable's moves are measured, not planned.** 0.1.0 asked `native_energy` for each neighbour's
  `can_insert`/`can_extract` and planned every face before executing (`cable_plan`). The SDK's energy
  capability exposes a side's amount and capacity but **not** its per-call insert/extract limits or
  whether it can extract at all, so a plan would have to assume both ways are open. That throttles a
  line: the smelter beside the cable is insert-only, and after one operation it *holds* energy, so a
  plan would put its residual charge in the pull set, take nothing, and leave the cable short of room
  it never used. Each face's pull and push is therefore executed and **measured** in one
  transaction, capped by the runtime's own arithmetic and the cable's real room or contents. Energy is
  conserved exactly as the plan proved it was; a line no longer loses throughput to a machine's
  residual charge.
- **The machines' slots are sized from the container** rather than resized defensively on every tick:
  the doc says a mod block entity's `items` holds as many slots as its container declares. The resize
  stays as a guard for an entity created before the declaration, and answering `Changed` in that tick
  is what persists it.
- **`/mekanism` filters by block id.** The old read was this mod's entities only; the new one asks the
  block first, so a chest at the position answers "No block entity there." instead of a machine at
  0 FE. Nothing in 0.1.0 could reach that path.

### Traps this migration hit (the next port must know)

1. **The retired paths must be gone before the first build.** `unexpected package path:
   mixins/mekanism/runtime.rs` — the root may hold package paths only. `mixins/`, the `.hnmod` and
   the old content `.hmod` all moved to evidence first. `tools/audit/` is refused too: it is a second
   crate (`[workspace] members`), unlike `tools/*.py`.
2. **Two artifacts shared the name `mekanism.hmod`.** The port root held the 0.1.0 content build and
   `content/` held a reviewed rebuild; the new package is the same name, so both had to move before
   the build or the deliverable would have been overwritten. Check for that before `cp`.
3. **`cargo test` builds the SDK path dependency.** `--offline` works once `.horizon/sdk/` is copied
   in (`cp -a ../framedblocks/.horizon/sdk .horizon/sdk`), otherwise the first `cargo horizon-mod`
   command fetches 21 MB.
4. **An `Infallible` transaction closure makes `let Ok(..) else` irrefutable** — clippy's
   `irrefutable_let_patterns` under `-D warnings`. Return `Result<i32, ()>` from
   `host.transaction(…)` and keep the `else`.
5. **A five-field registration tuple trips `clippy::type_complexity`.** A `MachineDecl` struct is the
   fix; the loop then reads as the table it is.
6. **`cargo fmt` would rewrite `src/runtime.rs`.** `cargo fmt --check` is the gate, and when the new
   files need formatting run `rustfmt --edition 2024 src/lib.rs src/support.rs` only, then `cmp`
   `runtime.rs` against the retired copy.
7. **A declared block entity type starts with an empty compound,** so the old `block_entity` hook
   (which returned exactly that) has no successor method: the four types are declarations, and only
   the three ticked ones carry a Part.
8. **`block_entity_ticks` dispatches by block, `block_entity_tick` by block entity kind.** One Part
   attached to the declared type answers both, which is why one Part per block is enough and why the
   old `match entity.id`/block-id tests disappear.
9. **A ticked block entity is out of the world during its own tick** — but only *itself*. The cable
   reads and writes its **neighbours** through `level.capability(…)`, which answers for them; no
   `level_tick_post` queue is needed because the cable never needs its own buffer through the
   capability (it reads `energy` from its payload) and never enumerates entities.
10. **Do not `mem::take` the tick payload.** `Tag::Compound(event.entity.nbt.clone())` and write it
    back at the end: an early return (no level, no neighbours) must not drop the machine's saved
    state.
11. **`Unchanged` discards this Part's payload edits,** so an idle tick must not rely on having
    written anything to the entity; the host's writes to neighbours keep their effects either way.
12. **A packed `Cargo.lock` changes the artifact** and pins versions newer than the SDK's own lock:
    `rm -f Cargo.lock` right before the build, `/Cargo.lock` in `.gitignore`.
13. **`gen_smelting.py`/`gen_enriching.py` wrote `mixins/mekanism/runtime.rs`.** Repointed to
    `src/runtime.rs`; their `--check` runs (163 and 129 rows) are what proves the generated table
    region still matches the jar and the 26.3 recipes — and it is also what proves the
    byte-identical move did not disturb the tables.

### Changelog (0.2.0) — supersedes #780

> **0.2.0 — republished as an SDK `.hmod`.** Horizon's mod-API merge (launcher ≥ 0.2.70) retired
> `.hnmod` and closed **#780** (`mekanism` 0.1.0) on 2026-11-18; this version supersedes it. One flat
> `mekanism.hmod` now carries the code *and* the content (the Energized Smelter, the Enrichment
> Chamber, the Basic Energy Cube, the Basic Universal Cable, the three dusts, their models, textures,
> blockstates, recipes, loot, tag and lang): `src/lib.rs` is the one `impl mod_api::Hooks`,
> `src/support.rs` the glue, and `src/runtime.rs` is byte-identical to 0.1.0, so the machines, the
> recipes, the energy arithmetic and the cable behave exactly as before. Built against SDK
> `0b14f8acfd97fa2c750e42795249dcc981178ca4` / mixins `e59da9094f0c2fdda6c627fe9eff22dec6a906f0`
> for 26.3. The `.hnmod`, the mixin plan, the eight per-hook helpers and the embedded-content
> injection are gone; the four blocks' containers and buffers are `Registrar` declarations, the
> machines' and the cable's ticks are Parts, and `/mekanism` is a typed `run_mod_command`. The cable
> now measures each neighbour's move instead of planning it, because the SDK's energy capability
> does not expose a side's insert/extract limits; energy is conserved as before. Package: **66
> entries, 57,808 B**, sha256
> `162e40e77430c4ec8a3692976ba50fffe039b49a8a6fa7ced400a74a0d663cba`; `check` and `fits` exit 0.
> **No 0.2.0 in-game run**: the launcher is not installed here (gap 1).

### Migration verification

| Check | Command | Result |
|---|---|---|
| Runtime tests in the new crate, before the glue | `cargo test --offline` | **33 passed**, 0 failed |
| Glue red on `todo!()` | `cargo test --offline` | **7 failed**, the glue's API missing (`not yet implemented`) |
| Whole crate | `cargo test --offline` | **42 passed**, 0 failed (`sdk-test.log`) |
| Lints | `cargo clippy --all-targets -- -D warnings` | exit 0, 0 warnings (`sdk-clippy.log`) |
| Formatting | `cargo fmt --check` | clean (`sdk-fmt.log`) |
| Package | `cargo horizon-mod build` | 57,808 B, exit 0 (`sdk-build.log`) |
| Same package twice | `cargo horizon-mod build` again | identical bytes (`sdk-reproducible.txt`) |
| Registry check | `cargo horizon-mod check mekanism.hmod` | exit 0, sha256 `162e40e7…3cba` (`sdk-check.log`) |
| Fits the pinned build | `cargo horizon-mod fits … --build nightly` | `0b14f8a made for`, exit 0 (`sdk-fits.log`) |
| `runtime.rs` untouched | `unzip -p mekanism.hmod src/runtime.rs \| sha256sum` | `dc2dc959…b6e90` = the retired file (`sdk-runtime-sha256.txt`) |
| Content carry unchanged | byte-compared the 55 carried files against the retired content artifact | 0 differing; 2 licence copies added |
| Archive shape | `unzip -l mekanism.hmod` | 66 entries, no `Cargo.lock`, both licence files in (`sdk-entries.txt`) |
| Skills line | `python3 ports/tools/check-skills.py --notes ports/mekanism --strict` | PASS |

Skills: superpowers/using-superpowers,brainstorming,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices,rust-port

## Review fixes (2026-11-18)

`var/review-all/1231-mekanism.md`, the one finding fixed; version **0.2.1** (58,950 B, sha256
`2cf935e4b568d876535fafec9f0eb7c7aaf8c851ff30f424e1931b993ec76c5a`).

- **Info disclosure (src/support.rs:502, src/lib.rs:47).** `/mekanism info` read a loaded
  machine's input/output item ids and counts at player-selected coordinates, bypassing reach and
  the GUI. It now needs an operator (permission ≥ 2) or a player in the same level within 8
  blocks; any other caller gets a generic refusal. Rule: `runtime::may_inspect`, pinned by
  `a_readout_needs_an_operator_reach_or_the_same_level`.

### In-game harness corrections (documented)

- The control leg probed 0,64,0, which is the End exit portal's bedrock in this world; an unknown
  block id leaves bedrock in place, so it now probes 4,64,4 and 6,64,4.
- Under `--headless` a mod container screen opens but `ctl screen`/`close`/`quit` never answer
  while it is open (no screen tick). The menu step now reads `.screen` from the `ctl interact`
  reply, runs last, and `cleanup` ends the captured game pid; the three slots stay pinned by the
  container unit test, and item movement is exercised in-game through the same slots by `item
  replace`.
- The canonical leg was re-run through `launcher-game.sh run mekanism` after the scenario fixes
  and passes (`PASS` + `EXIT:0`); an earlier attempt stopped in `e2e-guard.sh` with
  `p: unbound variable` after the chamber section (a guard bug, not the port).
- `runtime.rs` gained the reach rule and its test (43 tests); it is no longer byte-identical to the
  retired bundle.

Ladder: `cargo test` 43 passed; `cargo clippy --all-targets -- -D warnings` exit 0;
`cargo fmt --check` clean; `cargo horizon-mod build` twice byte-identical; `check` and `fits`
exit 0. In-game: `PASS` + `EXIT:0` (`ports/_shared/evidence/mekanism-e2e/e2e-launcher.log`);
`GAME=$CONTROL_GAME CONTROL=0` → `FAIL` (`Unknown block type`) + `EXIT:1`.

## Slice 3 — the Crusher (0.2.2, 2026-11-21)

### The scope authority, quoted

The port's own gap list said (verbatim, `FINDINGS.md`, "Next slices (planned gap list)" item 1):

> **Ore processing chain (the rest of the tier)**: the **Enrichment
> Chamber** is done (slice 2); next are the Crusher (`mekanism:crushing`,
> the same `ItemStackToItemStackRecipe` machine shape), Purification Chamber
> (needs oxygen, a gas system), Ore Washer (needs water) and Chemical
> Injection Chamber (gases). The first fits the shared machine core directly;
> the gas-based ones need a gas capability that does not exist at the pin.

and `notes.md`'s own gap 1 lists "Crusher" first among the machines that are not ported.

**Chosen: the Crusher.** It is the next machine in the jar's processing chain and the only one of the
four that needs no new capability: purification, washing and injection all need a **gas** (oxygen,
water as a gas, chemical injection), which the pin has no capability for, while crushing is the same
`ItemStackToItemStackRecipe` machine the smelter and chamber already run. It fits the tier as a
**machines-shaped feature inside the `deep` row**: one block entity, its saved state, a container and
menu, and its energy balance in its own tick — no entity, renderer, dimension or custom vanilla hook,
so the slice does not grow past the tier.

### What the jar says (upstream truth, read from `v1.21.1-10.7.19.85`)

| value | source | port |
|---|---|---|
| usage 50 FE/t | `UsageConfig.java:54` (`crusher`, default `50L`) | `CRUSHER_USAGE = 50` |
| storage 20,000 FE | `StorageConfig.java:57` (`crusher`, `20_000L, 1`) | `CRUSHER_CAPACITY = 20_000` |
| 200 ticks per operation | `TileEntityCrusher` → `TileEntityElectricMachine(BASE_TICKS_REQUIRED)` | `CRUSHER_TICKS = 200` (10,000 FE per operation) |
| recipe type `mekanism:crushing` | `TileEntityCrusher.getRecipeType()` → `MekanismRecipeType.CRUSHING` | `runtime::crushing` |
| the same progress rules | `TileEntityRecipeMachine`/`CachedRecipe` (shared with the other two) | `runtime::process_tick`, unchanged |
| block 3.5 / 16, `facing`×`active` | `BlockFactoryMachine`, `blockstates/crusher.json` | barrel template (3.5/16, `facing`×`open`), the same recorded deviation as the other two machines |

### The recipe table: 145 of the jar's 313 crushing recipes

`tools/gen_crushing.py` reads every `"type": "mekanism:crushing"` file in the jar and keeps a row where
both sides exist in this port:

- **tags expanded to their 26.3 members** (`c:cobblestones/normal`, `c:gravels`,
  `c:sandstone/{uncolored,red}_blocks`, `minecraft:wool` ×16, `c:rods/{blaze,breeze}`,
  `c:ingots/{iron,gold,copper}`, `c:obsidians/normal`), and `neoforge:compound` unions
  (`polished_or_smooth_basalt_to_basalt`);
- **312 recipes with `neoforge:conditions`** (AE2, Biomes O' Plenty, Biomes We've Gone) are another
  mod's items and are not carried; **190 rows are skipped in total**, each printed by the generator:
  the bio-fuel family (`mekanism:bio_fuel`/`block_bio_fuel` are not registered), clumps
  (`c:clumps/*` — purification, which needs oxygen, is not ported), the gem/coal/charcoal/obsidian
  dusts (`mekanism:dust_{diamond,emerald,lapis_lazuli,quartz,coal,charcoal,obsidian,netherite}` are
  not registered), and bronze/steel/lead/tin/uranium (no items).

Families carried: cobblestone→gravel→sand, the stone/deepslate/tuff/blackstone/quartz/prismarine
building-block conversions, the dewax family (40 waxed→plain copper rows), wool→string ×4,
bone→bone meal ×6, bone block→×9, blaze rod→4 powder, breeze rod→6 wind charge, prismarine→shards,
dripstone block→4 pointed dripstone, honeycomb block→4 honeycomb, music disc 5→9 fragments,
flint→gunpowder, and the three ingots→dusts (iron, gold, copper).

### The two defects this slice found and fixed

**1. Every carried shaped recipe was in the 1.21.1 dialect and could never craft.** The four recipes
0.2.0/0.2.1 shipped (and the new crusher's) wrote a key ingredient as `{"item": "minecraft:iron_ingot"}`,
which is the NeoForge 1.21.1 shape. 26.3's shaped-recipe parser takes a **bare item id**
(`data/minecraft/recipe/iron_block.json`: `"#": "minecraft:iron_ingot"`), and rejects the object —
the server log at the recipe phase said it plainly:

```
[Server thread/ERROR]: recipes: invalid ingredient (unresolved tag or malformed input): {"item":"minecraft:iron_ingot"}
[Server thread/ERROR]: recipes: invalid ingredient (unresolved tag or malformed input): {"item":"minecraft:copper_ingot"}
```

The grid was filled correctly and the result slot stayed empty, so the recipes were dead data — a
defect `check`, `fits` and the unit tests all pass, which is exactly the class the parity rule was
written for. **Fixed:** all five carried recipes use bare item ids. Proven in game by
`tools/craft_check.py` (each recipe crafts its declared id and count, the grid empties, the
distinctive ingredient is consumed, and two wrong-ingredient controls leave the result empty).

**2. The port's own `Stack`/`Recipe` shadowed the SDK's types and made `fits` claim a break.**
`cargo horizon-mod` records a package's struct literals against the SDK type of the same name, so
`uses.json` claimed `type:Recipe` (with the SDK's nine fields) and `type:Stack` for the pure core's
`Recipe { input, output }` and `Stack { item, count }` — types the package does not use. `fits
--build 0b14f8a` then failed with *"the type `Recipe` can no longer be built with a literal"*, a
dependency the port never had (`HANDOVER.md:782` records the same class of false positive on other
ports' `Item`/`Config`). **Fixed:** the pure-core types are `MachineRecipe` and `ItemAmount`;
`uses.json` no longer lists either, and `fits` against `0b14f8a` prints `fits`.

### Red → green

The tests were written first and ran red on the untouched tree
(`../_shared/evidence/mekanism/slice3-unit-red.log`):

```
error[E0425]: cannot find value `CRUSHER` in this scope
   --> src/support.rs:622:37
622 |         assert_eq!(machine_capacity(CRUSHER), Some(CRUSHER_CAPACITY));
    |                                     ^^^^^^^ not found in this scope
...
error[E0433]: cannot find module or crate `crushing` in this scope
    --> src/runtime.rs:1930:20
1930|         assert_eq!(crushing::lookup("minecraft:dirt"), None);
error: could not compile `mekanism` (lib test) due to 31 previous errors
```

Then the table generator, the constants, the module and the third `MachineDecl` made them green:
**52 tests** (was 43).

### Coverage — every family this slice ships

| family | status | proof |
|---|---|---|
| the Crusher block, its block entity, 20,000 FE buffer, three slots, furnace menu | **tested** | `C` line `mekanism:crusher: 0/20000 FE, ...`, the menu opens (`ctl interact` → `screen: container`) |
| one crushing operation: 10,000 FE, 200 ticks, input consumed, output in slot 2 | **tested** | `C`: cobblestone → gravel and `energy(0,64,22): 0` after one operation |
| no energy → nothing happens (progress held) | **tested** | `C`: the uncharged crusher at 2,64,22 stays `progress 0/200, input minecraft:cobblestone x1` |
| an input with no recipe → nothing, no energy spent | **tested** | `D` control: dirt still in slot 0 after 225 ticks, slot 2 empty |
| **all 145 carried crushing recipes** (input count, output id and count, input consumed) | **tested** | `D`: `rows crushed: 145 of 145` (`tools/crush_sweep.py`, ten crushers per batch) |
| the five carried shaped recipes | **tested** | `B1` (`tools/craft_check.py`): five crafts + two wrong-ingredient controls |
| the five blocks' loot tables | **tested** | `B2`: each block drops its own item (`ctl break` → `.drops`) |
| the five blocks and three dusts give/place/read back; an unknown id refused | **tested** | `A1`/`A2` |
| clumps → dirty dust (the crusher's ore-processing role) | **not ported** | needs the Purification Chamber (oxygen, a gas capability) |
| gem/coal/charcoal/obsidian/netherite dusts from crushing | **not ported** | those `mekanism:dust_*` items are not registered; the rows are dropped and printed by the generator |
| bio fuel | **not ported** | `mekanism:bio_fuel`/`block_bio_fuel` are not registered |
| the `active` front texture and the `crusher_active` model | **not ported** | carried in `assets/`, unused: the block template's `open` state stands in for `active` (the smelter's/chamber's recorded deviation) |

### The ladder (one lease per step, `CARGO_INCREMENTAL=0`, no `--target-dir`)

| Step | Command | Result |
|---|---|---|
| runtime + glue tests (RED) | `cargo test --offline` on the untouched tree | **31 errors** (`slice3-unit-red.log`) |
| tests | `cargo test --offline` | **52 passed**, 0 failed (`sdk-test.log`) |
| lints | `cargo clippy --all-targets --offline -- -D warnings` | exit 0, 0 warnings (`sdk-clippy.log`) |
| format | `cargo fmt --check` | clean (`sdk-fmt.log`) |
| recipe tables | `gen_smelting.py --check`, `gen_enriching.py --check`, `gen_crushing.py --check` | 163 / 129 / **145** rows (`sdk-recipe-tables.log`) |
| package | `rm -f Cargo.lock && cargo horizon-mod build` | `Built ./target/horizon-mod/mekanism.hmod` (`sdk-build.log`) |
| same package twice | the same again | **`cmp` identical** (`sdk-build-second.log`, `sdk-reproducible.txt`) |
| registry check | `cargo horizon-mod check mekanism.hmod` | `mekanism 0.2.2 (native-mod, format native-1/0a875da…/e59da90…, for 26.3)`, **68,652 B, SHA-256 `d52219f7…7d38f6`**, exit 0 (`sdk-check.log`) |
| fits, the pin | `cargo horizon-mod fits mekanism.hmod --build 0a875da` | `0a875da  made for`, `EXIT:0` (`sdk-fits.log`) |
| fits, **a different build** | `cargo horizon-mod fits mekanism.hmod --build 0b14f8a` | `0b14f8a  fits`, `EXIT:0` (`sdk-fits.log`) — the run that proves something |
| package gate | `python3 ports/tools/verify-sdk-package.py mekanism` | **1/1** (`82 entries`, no packed `Cargo.lock`) |
| archive shape | `unzip -l mekanism.hmod` | 82 files, no `Cargo.lock` (`sdk-entries.txt`) |

### In-game evidence (`--offscreen`, the launcher build)

`ports/tools/launcher-game.sh run mekanism` → `PASS` + `EXIT:0`
(`../_shared/evidence/mekanism-e2e/e2e-package.log`), quoted from the new phases:

```
== A1: every carried block and item is give-able ==
  5 blocks and 3 items are give-able
== A2: every block stands where it is put, and an unknown id is refused ==
  5 blocks place and read back; an unknown id is refused
== B1: the five carried shaped recipes in a real crafting table ==
  energized smelter: 4 iron + 2 redstone + 2 glass + iron block -> {"count": 1, "item": "mekanism:energized_smelter"}
  enrichment chamber: 4 iron + 2 redstone + 2 gold + iron block -> {"count": 1, "item": "mekanism:enrichment_chamber"}
  crusher: 4 redstone + 2 copper + 2 magma + iron block -> {"count": 1, "item": "mekanism:crusher"}
  basic energy cube: 4 iron + 2 redstone blocks + 2 copper + iron block -> {"count": 1, "item": "mekanism:basic_energy_cube"}
  basic universal cable: 2 iron + redstone, eight at a time -> {"count": 8, "item": "mekanism:basic_universal_cable"}
  smelter with a stick where the glass goes -> null
  crusher with a stick where the magma goes -> null
recipe PASS: all five carried shaped recipes craft with their declared id and count, their ingredients are consumed, and both wrong-ingredient controls leave the result empty
== B2: every block's loot table drops the block ==
  5 blocks each dropped their own item
== C: the crusher crushes for exactly 10,000 FE, and not without energy ==
  info(0,64,22): mekanism:crusher: 0/20000 FE, progress 0/200, input minecraft:cobblestone x1, output empty x0
  info(0,64,22): mekanism:crusher: 0/20000 FE, progress 0/200, input empty x0, output minecraft:gravel x1
  energy(0,64,22): 0
  info(2,64,22): mekanism:crusher: 0/20000 FE, progress 0/200, input minecraft:cobblestone x1, output empty x0
  energy(2,64,22): 0
  the crusher opens its three-slot menu
== D: every carried crushing recipe in a real crusher ==
  rows from the jar's mekanism:crushing data: 145
  minecraft:cobblestone x1 -> {"count": 1, "item": "minecraft:gravel"}
  minecraft:iron_ingot x1 -> {"count": 1, "item": "mekanism:dust_iron"}
  minecraft:waxed_copper_block x1 -> {"count": 1, "item": "minecraft:copper_block"}
  minecraft:white_wool x1 -> {"count": 4, "item": "minecraft:string"}
  ...
rows crushed: 145 of 145
sweep PASS: all 145 carried crushing recipes ran in a real crusher with their declared input count and output stack, and the input was consumed
== control: a crusher with no recipe for its input crushes nothing ==
  crushed dirt: [{"count": 1, "item": "minecraft:dirt"}, null, null]
  control PASS: the dirt is still in the input and nothing was made
```

What the numbers prove: 20,000 FE was set and **10,000 left after one operation**, so the cost is
exactly 200 ticks × 50 FE/t; the crusher beside it, never charged, kept its cobblestone and made
nothing (the energy is what crushes); the dirt stayed put after the same 225 ticks (no recipe, no
spend); and all 145 rows produced exactly the jar's output stack with the input consumed.

The rest of the leg (slices 1–2) is unchanged and still passes: the cube→cable→chamber→smelter chain,
the five controls, the three-slot menus and the save/relaunch round trip.

| leg | result | evidence |
|---|---|---|
| package (default) | **`PASS` + `EXIT:0`** | `e2e-package.log` |
| unmodded game (`GAME=$CONTROL_GAME`) | **`FAIL: give mekanism:energized_smelter failed` + `EXIT:1`** | `e2e-control.log` |
| fail-capable (`SELFTEST=1`) | **`FAIL: expected /mekanism info at 0,64,22 to say 'output empty x0', got 'mekanism:crusher: 0/20000 FE, progress 0/200, input empty x0, output minecraft:gravel x1'` + `EXIT:1`** | `e2e-selftest.log` |
| differential (`NOCABLE=1`) | **`PASS` + `EXIT:0`** (no energy reaches the smelter or chamber) | `e2e-nocable.log` |
| log gate | `python3 ports/tools/check-e2e-logs.py mekanism-e2e --strict` | `logs=6 ok=6 missing-exit=0 bad-exit=0` |

### Pin

Slice 3 is built and run at the campaign pin **Horizon `0a875da91dbb0fdcb7ba8c42c11341aa229af51a`**
(Nightly 2026-11-20, `package_format` 6, `content_api` 0.2, toolchain 1.99.1) + mixins
**`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`** (unchanged). The `[native]` block carries it,
`.horizon/sdk` is the SDK release's `api-source.tar.xz` (SHA-256 verified against its `SHA256SUMS`),
and `fits` is green against both this pin and the previous one (`0b14f8a`).

### Gaps after slice 3

Everything in *Gaps / deviations* and *Gaps after the migration* above still stands. Changed by this
slice: the crusher is ported (the ore-processing chain is now smelter, chamber, crusher); the five
block recipes are craftable in-game now that their dialect is fixed, which closes most of gap 6 (the
machines' other ingredients — steel casing, alloys, circuits — are still represented by vanilla
stand-ins, a recorded deviation); the dusts a crusher would make (`diamond`, `emerald`, `lapis`,
`quartz`, `coal`, `charcoal`, `obsidian`, `netherite`) are not registered, so those rows are dropped.

Skills: superpowers/using-superpowers,brainstorming,writing-plans,test-driven-development,verification-before-completion; BeautifulRust/rust-best-practices

### Changelog (0.2.2) — supersedes 0.2.1

> **0.2.2 — the Crusher, and the carried recipes actually craft.** One new machine on the shared
> recipe-machine core: 50 FE/t, 200 ticks per operation (10,000 FE), a 20,000 FE insert-only buffer,
> the same three slots and vanilla furnace menu, running the jar's `mekanism:crushing` table over the
> items this port has — **145 rows** (cobblestone→gravel→sand, the stone/deepslate/tuff/blackstone/
> quartz/prismarine conversions, the 40 waxed→plain copper rows, wool→4 string, bone→6 bone meal,
> blaze rod→4 powder, breeze rod→6 wind charge, prismarine shards, and iron/gold/copper ingots → their
> dusts). Two defects fixed: every carried shaped recipe used the 1.21.1 `{"item": …}` ingredient
> shape, which 26.3 rejects (`recipes: invalid ingredient`), leaving all five uncraftable — they now
> use bare item ids and craft in game; and the pure core's `Stack`/`Recipe` shadowed the SDK's types
> in `uses.json`, making `fits` report a break the package did not have — they are `ItemAmount` and
> `MachineRecipe` now. Pin moved to SDK **`0a875da9…`** (mixins unchanged). Package: **82 entries,
> 68,652 B**, sha256 `d52219f7f369bded568a031d8a8e31d8e0a8a2cb8b0fc19bafe43112187d38f6`;
> `check` exit 0; `fits` `made for` at the pin and `fits` at `0b14f8a`; 52 tests, clippy
> `-D warnings` clean; in game `PASS` + `EXIT:0` with all 145 crushing rows and the five recipes
> proven, the unmodded game `EXIT:1`, `SELFTEST=1` `EXIT:1`, `NOCABLE=1` `PASS` + `EXIT:0`.

## Slice 4 — the chemical capability (0.2.3, 2026-11-21)

### The scope authority, quoted

The gap line this slice comes from is the port's own (`notes.md` "Gaps / deviations" item 1 and
`FINDINGS.md` "Next slices" 1 and 6), and the slice-3 note names the missing surface twice:

> Ore processing beyond smelting, enriching and crushing (Purification, Ore Washer, Chemical
> Injection — all three need a gas), factories, … **the gas system**, …

> **Machines that need new capabilities**: Metallurgic Infuser, Thermal Distillation, Electrolytic
> Separator, Digital Miner (requires a gas capability and a mod-defined resource type).

The campaign's evidence adds the demand side: at the pin the game publishes **11** capabilities and
none is chemical (`surface.json`: energy, fluids, items, item_energy, item_fluids, item_items,
entity_automation, entity_energy, entity_fluids, entity_items, storage), and two ports stopped on
exactly that — `refinedstorage_mekanism_integration` (`blocked(mekanism:chemical_handler)`) and
`mekanisticrouters` (`blocked(no-parent-module-api,no-chemical-capability)`).

**Chosen: the chemical capability**, as the smallest honest provider of it: one resource (a chemical
id + amount), **one** `CapabilityKey` published by the shipped crate, one block entity holding one
buffer, and one item that carries a chemical through the item side of the same capability. Not the
gas system, not the factories, not osmium/alloys, not a multiblock — half a chemical system is only
a chemical system if one round trip through the key works, so the slice is that round trip and
nothing else.

It fits the **`deep` tier** as a machines-shaped feature: a block entity with its own saved state,
its capability provider and its item, no entity, renderer, dimension or custom vanilla hook.

### How the SDK's capability mechanism works (read before designing the key)

`ports/_shared/sdk/0a875da/crates/horizon-mod-api/src/parts/capabilities.rs`:

- `PartRegistrar::capability(table, shares_names, name, target, before_game, (provider, handler))` keys
  providers by **`name`** and refuses one name answered with **two handler types** (it compares the
  handler's `type_name`), because a lookup of a mod's own capability downcasts to the trait object the
  asker names (`OwnProvider` holds `Arc<dyn Any>`; only a mod linked with the defining crate knows its
  handler type).
- `CapabilityKey<T> { name, default, handler }`: `CapabilityKey::new("mymod:chemicals")` is a **mod's
  own** capability, answered only by its Parts (`LevelRef::capability` → the table's providers, then
  the game's `default`). The game's own keys (`ITEMS`, `ENERGY`, `FLUIDS`) fill in `default`.
- The fixture the brief points at (`#[cfg(any(test, feature = "testing"))] pub mod tests`) is exactly
  this shape: `Chemical(pub String)`, `CHEMICALS = CapabilityKey::new("test:chemical")`, and a
  `ChemTank` keeping `chemical` + `amount` in a block entity's saved data. It is a **test** fixture,
  so the key here is the same shape in a shipped module (`src/chemical.rs`), not a copy of it.
- Item capabilities are a separate table with their own key type (`ItemCapabilityKey`), as fluids are
  (`FLUIDS` / `ITEM_FLUIDS`), which is why the item side is `mekanism:item_chemical`.

### What the jar says (upstream truth, read from `v1.21.1-10.7.19.85`)

| value | source | port |
|---|---|---|
| 64 buckets of one chemical, 1,000 out per tick | `ChemicalTankTier.java:12` (`BASIC(BaseTier.BASIC, 64 * BUCKET_VOLUME, BUCKET_VOLUME)`) | `TANK_CAPACITY = 64_000` |
| the tank's one tank, drain and fill slots, side IO | `TileEntityChemicalTank.java:117-133` (`getInitialChemicalTanks`, `getInitialInventory`) | one tank; **no slots** (recorded deviation) |
| the chemical registry's 32 named chemicals | `MekanismChemicals.java:19-58` | `runtime::CHEMICALS` (ids only, sorted) |
| a chemical stack serialises as `{id, amount}` | `ChemicalStack.java:80-83` (`MAP_CODEC`, `SerializationConstants.ID`/`AMOUNT`) | the item component `mekanism:chemical` |
| the gauge dropper holds 16,000, moves 250 a call | `GearConfig.java:159-163` (`gaugeDropperCapacity` 16 × 1,000, `gaugeDroppedTransferRate` 250) | `DROPPER_CAPACITY`, `DROPPER_TRANSFER` |
| it is a chemical container: `Capabilities.CHEMICAL.getCapability(stack)` | `ItemGaugeDropper.java:78-96` (`use`, shift-clears its tanks) | `ITEM_CHEMICAL` provider over the stack's component |
| the tank block: machine properties 3.5/16, no `active`, no `facing` | `MekanismBlockTypes.java:836`, `createMachine(...)` at 928-935 | barrel-free block template (`minecraft:iron_block`) with 3.5/16 |
| the tank's shape is inset (`BlockShapes.CHEMICAL_TANK`) | `MekanismBlockTypes.java:930` | full cube (recorded deviation) |

### The slice, in the port's three layers

- **`src/chemical.rs`** — the published surface: `Chemical` (a namespaced id), `CHEMICAL` (the block
  key, `mekanism:chemical`), `ITEM_CHEMICAL` (the item key, `mekanism:item_chemical`) and
  `ITEM_COMPONENT` (`mekanism:chemical`, the component an item's chemical lives in). `Chemical::new`
  checks the *shape*; whether an id is a chemical Mekanism registers is `runtime::known_chemical`, so a
  compound written by a later version still reads back instead of being dropped.
- **`src/runtime.rs`** — the rules: `CHEMICALS` (32 ids), `known_chemical`, `Tank` (`chemical` +
  `amount`, `amount == 0` is empty whatever the id), `insert_chemical` (unknown id → `Refusal::
  UnknownChemical(<the id>)`; a different chemical than the held one → 0; capped by the room left),
  `extract_chemical`, `dropper_move` (at most 250 a call), and the three capacities.
- **`src/support.rs`** — the glue: `ChemicalTank(BlockSide)` answering `CHEMICAL` for the
  `basic_chemical_tank` block entity type (reads and writes `chemical` + `amount` through
  `BlockEntityRef::{data, merge_data}`, so the chunk is marked changed and a transaction can roll it
  back), `ItemChemicalTank(ItemPlace)` answering `ITEM_CHEMICAL` for `mekanism:gauge_dropper` (the
  `{id, amount}` component rewritten through `ItemComponentHandler::write`, i.e. an exchange of one),
  `read_tank`/`write_tank` for the saved shape, and the `/mekanism chemical …` readouts.

The one structural choice worth naming: the tank **does not tick**. Nothing here moves on its own, so
a capability call is the only writer — which is why the slice sidesteps the `level_tick_post`
write-back trap entirely (a ticked block entity's writes are overwritten by its own write-back unless
queued to `level_tick_post`).

### Commands (harness, recorded like `/mekanism info`)

| command | what it does |
|---|---|
| `/mekanism chemical list` | the id table's size and a member, plus `block_capability_names(host)` — the game's published capability names, where `mekanism:chemical` now appears |
| `/mekanism chemical read <pos>` | asks `mekanism:chemical` at `pos` through `LevelRef::capability` and prints what the **handler** answers — and `(answered by <mod>)`, which is the table's word, not this port's |
| `/mekanism chemical insert <amount> <id> <pos>` (op 2) | inserts through the key, exactly as another mod's crate would; an id outside the table is refused **by name** |
| `/mekanism chemical drain <amount> <pos>` (op 2) | extracts through the block key and inserts into the gauge dropper in the caller's main hand through the item key, at the dropper's 250-per-call rate; what the dropper refuses goes back into the tank |
| `/mekanism chemical dropper` | what the held dropper carries, read through the item key |

`/mekanism info` at a chemical tank now answers the tank line instead of "No block entity there." (the
tank has no FE buffer, so the machine line would have been a lie).

### Red → green

The runtime rules were written as tests first and ran red on `todo!()` bodies
(`../_shared/evidence/mekanism/slice4-unit-red.log`):

```
---- runtime::chemical_tests::an_unknown_chemical_is_refused_by_name stdout ----
thread 'runtime::chemical_tests::an_unknown_chemical_is_refused_by_name' panicked at src/runtime.rs:1939:5:
not yet implemented: a tank takes a chemical
...
test result: FAILED. 0 passed; 6 failed; 0 ignored; 0 measured; 52 filtered out
```

The glue's saved-shape test ran red the same way (`slice4-glue-red.log`:
`support::tests::the_saved_chemical_and_amount_read_back … not yet implemented: the tank's saved
shape`, `1 failed`). Then the implementations made the whole crate green: **63 tests** (was 52) —
6 new `runtime::chemical_tests`, 3 `chemical::tests`, 2 `support::tests`.

### Coverage — every family this slice ships

| family | status | proof |
|---|---|---|
| the capability is published by name, answerable from another crate's lookup | **tested** | `F1`: `published capabilities horizon:items, horizon:energy, horizon:fluids, horizon:storage, mekanism:chemical`; `F2`/`F3` ask it through `LevelRef::capability` (the consumer path) and get `(answered by mekanism)` |
| the 32-id chemical table; an unknown id refused **by name** | **tested** | `F1` (`32 chemicals, mekanism:hydrogen among them`), `F4` (`unknown chemical mekanism:unobtainium`, tank unchanged at 3,750), unit tests `the_chemical_table_is_mekanism_s_named_chemicals`, `an_unknown_chemical_is_refused_by_name` |
| the Basic Chemical Tank: block, block entity, 64,000-unit tank, `chemical` + `amount` saved data | **tested** | `A1`/`A2` (give/place/read back), `B2` (loot), `F2` (`data get block … chemical: "mekanism:hydrogen"`, `amount: 4000`), `F2` `/mekanism info` answers the tank line |
| a chemical inserted through the block key | **tested** | `F2`: `inserted 4000 mekanism:hydrogen into mekanism:basic_chemical_tank (4000/64000)` |
| a partial extract through the block key into the item | **tested** | `F3`: `drained 250 … (tank 3750/64000, dropper 250/16000)`; `data get block … amount: 3750`; the stack's `components: {"mekanism:chemical": {amount: 250, id: "mekanism:hydrogen"}}` |
| the Gauge Dropper: item, 16,000 units, 250 a call, its `mekanism:chemical` component | **tested** | `A1` (give), `B1` (crafts), `F3` (the component and the 250 cap), `F3` `chemical dropper: … holds mekanism:hydrogen 250/16000`, unit tests `the_gauge_dropper_moves_at_most_its_transfer_rate` |
| a block entity that answers no chemical moves nothing (counterfactual) | **tested** | `F5`: `no chemical handler at 18 64 26`, and `data get block 18 64 26 chemical` → `Found no elements matching chemical` |
| the tank's drain/fill slots and side IO | **not ported** | `TileEntityChemicalTank`'s two `ChemicalInventorySlot`s are a convenience over the same tank; the capability is the interface this slice ships |
| the tank's inset shape and its own GUI | **not ported** | a full cube over the tank texture (the cube's and cable's recorded deviation); no screen |
| chemical *items* (gases as items), slurries, pigments, infuse types | **not ported** | the id table names them; no item, no registry entry, no recipe produces one |
| the chemical-block machine family (washer, injection, separator) | **not ported** | they need this capability *and* their own machines; this slice is the capability they were blocked on |

### The ladder (one lease per step, `CARGO_INCREMENTAL=0`, no `--target-dir`)

| Step | Command | Result |
|---|---|---|
| runtime rules (RED) | `cargo test --offline chemical_tests` on `todo!()` bodies | **6 failed**, `not yet implemented` (`slice4-unit-red.log`) |
| glue saved shape (RED) | `cargo test --offline the_saved_chemical` on `todo!()` bodies | **1 failed**, `not yet implemented` (`slice4-glue-red.log`) |
| tests | `cargo test --offline` | **63 passed**, 0 failed (`sdk-test.log`) |
| lints | `cargo clippy --all-targets --offline -- -D warnings` | exit 0, 0 warnings (`sdk-clippy.log`) |
| format | `cargo fmt --check` | clean (`sdk-fmt.log`) |
| package | `rm -f Cargo.lock && cargo horizon-mod build` | `Built ./target/horizon-mod/mekanism.hmod` (`sdk-build.log`) |
| same package twice | the same again | **`cmp` identical** (`sdk-build-second.log`, `sdk-reproducible.txt`) |
| registry check | `cargo horizon-mod check mekanism.hmod` | `mekanism 0.2.3 (native-mod, format native-1/0a875da…/e59da90…, for 26.3)`, **84,180 B, SHA-256 `5e304608…8fd989`**, exit 0 (`sdk-check.log`) |
| fits, the pin | `cargo horizon-mod fits mekanism.hmod --build 0a875da` | `0a875da  made for`, `EXIT:0` (`sdk-fits.log`, sha printed first) |
| fits, **a different build** | `cargo horizon-mod fits mekanism.hmod --build 0b14f8a` | `0b14f8a  fits`, `EXIT:0` (`sdk-fits.log`) |
| package gate | `python3 ports/tools/verify-sdk-package.py mekanism` | **1/1** (94 entries, no packed `Cargo.lock`) |
| archive shape | `unzip -l mekanism.hmod` | 94 files, no `Cargo.lock` |

The launcher build (`launcher-game.sh build mekanism`, in a slot) printed `Compiling mekanism (1 of
1)`, which is the trap's check that the binary under test carries this package.

### In-game evidence (`--offscreen`, the launcher build)

`ports/_shared/evidence/mekanism-e2e/e2e-package.log` → `PASS` + `EXIT:0`, quoted from phase F:

```
== F1: the chemical capability is published by name, with Mekanism's ids ==
  chemical list: chemical: 32 chemicals, mekanism:hydrogen among them; published capabilities horizon:items, horizon:energy, horizon:fluids, horizon:storage, mekanism:chemical
== F2: an insert through the capability lands in the tank's saved data ==
  chemical insert 4000 mekanism:hydrogen 16 64 26: chemical: inserted 4000 mekanism:hydrogen into mekanism:basic_chemical_tank (4000/64000)
  data get block 16 64 26 chemical: 16, 64, 26 has the following block data: "mekanism:hydrogen"
  data get block 16 64 26 amount: 16, 64, 26 has the following block data: 4000
  chemical read 16 64 26: chemical: mekanism:basic_chemical_tank holds mekanism:hydrogen 4000/64000 (answered by mekanism)
  mekanism info 16 64 26: chemical: mekanism:basic_chemical_tank holds mekanism:hydrogen 4000/64000 (answered by mekanism)
== F3: part of it drains into the gauge dropper through the item capability ==
  chemical drain 1000 16 64 26: chemical: drained 250 mekanism:hydrogen into the gauge dropper (tank 3750/64000, dropper 250/16000)
  data get block 16 64 26 amount: 16, 64, 26 has the following block data: 3750
  data get entity @s SelectedItem: Player… has the following entity data: {components: {"mekanism:chemical": {amount: 250, id: "mekanism:hydrogen"}}, count: 1, id: "mekanism:gauge_dropper"}
  chemical dropper: chemical: the gauge dropper holds mekanism:hydrogen 250/16000
== F4: an unknown chemical id is refused by name and moves nothing ==
  chemical insert 500 mekanism:unobtainium 16 64 26: chemical: unknown chemical mekanism:unobtainium
  data get block 16 64 26 amount: 16, 64, 26 has the following block data: 3750
== F5: the counterfactual: a block entity that answers no chemical moves nothing ==
  chemical insert 1000 mekanism:hydrogen 18 64 26: chemical: no chemical handler at 18 64 26
  data get block 18 64 26 chemical: Found no elements matching chemical
  the same insert moved nothing into a block that answers no chemical
```

What the numbers prove:

- **the key is real and published**: `mekanism:chemical` is in the game's own
  `block_capability_names` list beside `horizon:energy`/`horizon:fluids`/`horizon:items`, and every
  read answers `(answered by mekanism)` — the lookup went through the table by name, not through this
  port's block ids;
- **the insert round trip**: 4,000 of `mekanism:hydrogen` went in through the capability and the block
  entity's **saved data** says `chemical: "mekanism:hydrogen"`, `amount: 4000` — the two `/data get
  block` reads are the "read the buffer back by its saved data, assert id and amount exactly" leg;
- **the partial extract**: asking for 1,000 moved **250**, because the dropper's own transfer rate is
  250; the tank reads **3,750** (4,000 − 250) and the dropper's stack carries
  `{amount: 250, id: "mekanism:hydrogen"}` in its `mekanism:chemical` component — the buffer delta and
  the item's payload asserted independently, and the item read through its own capability says
  `250/16000`;
- **the unknown id** is refused **by name** (`unknown chemical mekanism:unobtainium`) and the tank is
  untouched at 3,750;
- **the counterfactual**: the same `insert 1000 mekanism:hydrogen` against a **crusher** — a real mod
  block entity with a container and an energy buffer, which answers `horizon:items` and
  `horizon:energy` but not this key — answers `no chemical handler at 18 64 26` and its saved data has
  no chemical at all. Paired with F2 (the same insert into the tank moves 4,000), it is a
  two-sided differential, not a one-sided absence.

| leg | result | evidence |
|---|---|---|
| package (default) | **`PASS` + `EXIT:0`** | `e2e-package.log` |
| unmodded game (`GAME=$CONTROL_GAME`) | **`FAIL: give mekanism:energized_smelter failed` + `EXIT:1`** | `e2e-control.log` |
| fail-capable (`SELFTEST=1`) | **`FAIL: expected /mekanism chemical insert 4000 mekanism:hydrogen 16 64 26 to say 'inserted 0 mekanism:hydrogen', got '…inserted 4000…'` + `EXIT:1`** | `e2e-selftest.log` |
| differential (`NOCABLE=1`) | **`PASS` + `EXIT:0`** (phase F passes with no cable too) | `e2e-nocable.log` |
| log gate | `python3 ports/tools/check-e2e-logs.py mekanism-e2e --strict` | `logs=6 ok=6 missing-exit=0 bad-exit=0` |

The `SELFTEST=1` flip moved to **this** slice's assertion (it used to flip the crusher's output): the
newest family is the one that has to prove it can fail, and it fails on the insert assertion, which
runs before the smelting phases.

### What the harness taught this slice

1. **A creative player's hand gives without losing the stack** (`ItemPlace::exchange` →
   `extract` + `insert`, and a creative hand's extract is vanilla's give-without-taking). The drain
   probe first showed **two** droppers: the plain one still in the hand and the filled one in the next
   inventory slot (plus 750 units gone after three retries). The phase now switches to survival for the
   exchange (as a bucket behaves) and back to creative after it. This is the same class as the
   `NoAI`/item-entity harness quirks: record it, do not "fix" the game.
2. **A command that moves something must never be retried by an assertion loop.** F3's first version
   used the `info_once`-style "ask again until the answer matches" and drained 250 **three** times. The
   helper now counts the `chemical: ` lines in the log, sends the command **once**, and waits for a
   *new* line; the assertion is applied to that line only.
3. **Chat feedback can trail the command** by a second or two under load, so the wait is on the log
   line count, not on a fixed sleep.

### Gaps after slice 4

Everything in *Gaps / deviations* and *Gaps after the migration* and *Gaps after slice 3* still stands.
Changed: the port now **publishes** the capability the pack's integrations were blocked on, so
`refinedstorage_mekanism_integration` and `mekanisticrouters` can ask `mekanism:chemical` and get an
answer; the id table (32 names) is the registry the gas-based machines will validate against. Still
missing for those machines: the chemicals as *items*/registry entries, the slurries and pigments, the
tank's slots and GUI, and the machines themselves.

### `## Upstream defects fixed`

None found in this slice. The 250-per-call gauge-dropper rate and the 64,000-unit tank are upstream's
own numbers, carried as they are; the deviations (plain cube, no slots, no GUI, no chemical items) are
scope, not defects.

### Deviations this slice records

- **The tank block is a full cube** over `mekanism:block/models/chemical_tank`; upstream's authored
  model is an inset 10/16 tank with a valve, and its `BlockShapes.CHEMICAL_TANK` is not carried.
- **No drain/fill slots and no side IO**: the same tank, reached through the capability instead.
- **The tank does not tick** (upstream ticks to move its slots and its dumping mode); nothing here
  moves on its own.
- **The saved compound names `chemical` + `amount`** (the SDK's `test:chemical` fixture shape) while
  the item's component uses `{id, amount}` (upstream's `ChemicalStack` codec): a block entity's saved
  state is the port's own, a component is a serialised stack.
- **The chemicals exist as ids only**: `runtime::CHEMICALS` validates and names them, but no item, no
  registry entry and no texture ships for any of them.

Skills: superpowers/using-superpowers,brainstorming,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices,rust-port

### Changelog (0.2.3) — supersedes 0.2.2

> **0.2.3 — the chemical capability.** This pack's integrations ask for a chemical handler and no
> Horizon build publishes one (11 capabilities, none chemical), so this version ships the smallest
> honest provider: **`mekanism:chemical`** (a `CapabilityKey` published by the package, plus
> `mekanism:item_chemical` for the item side, with the `Chemical` resource type), answered by a new
> **Basic Chemical Tank** — one tank of 64,000 units of one chemical, kept as `chemical` + `amount` in
> its block entity's saved data — and carried by a new **Gauge Dropper** item that holds 16,000 units
> in its `mekanism:chemical` component and moves 250 a call. The id table is Mekanism's own 32 named
> chemicals, and an id outside it is refused by name. Proven in game through the capability itself: an
> insert lands in the saved data, part of it drains into the dropper through the item key, an unknown
> id is refused and moves nothing, and the same insert against a crusher (a block entity that answers
> no chemical) moves nothing. `/mekanism chemical list|read|insert|drain|dropper` are the harness
> readouts. Package: **94 entries, 84,180 B**, sha256
> `5e304608de3b1094a2b9ce62b5fe9245299cc0587e4bacc44201b303cf8fd989`; `check` exit 0; `fits` `made
> for` at the pin and `fits` at `0b14f8a`; 63 tests, clippy `-D warnings` clean; in game `PASS` +
> `EXIT:0`, the unmodded game `EXIT:1`, `SELFTEST=1` `EXIT:1`, `NOCABLE=1` `PASS` + `EXIT:0`.

## Slice 5 — the Chemical Injection Chamber (0.2.4, 2026-11-21)

### The scope authority, quoted

The slice-4 report named the consumer as the next slice, and the port's own gap list says the same
(`notes.md` "Gaps / deviations" item 1 and `FINDINGS.md` "Next slices" 1):

> Ore processing beyond smelting, enriching and crushing (Purification, Ore Washer, Chemical
> Injection — all three need a gas), …

and `FINDINGS.md`'s refinement after slice 4:

> the **gas capability they were blocked on now exists** (`mekanism:chemical`), so the Purification
> Chamber, Ore Washer and Chemical Injection Chamber are unblocked on the capability and blocked
> only on their own machines and on the chemicals as items.

**Chosen: the Chemical Injection Chamber** (`mekanism:injecting`), the **consumer** half of the
capability slice 4 published: a machine that holds its own gas tank *and* pulls a chemical from a
neighbour's tank **through `mekanism:chemical`** on its tick. It reuses the shared machine core the
Smelter, Enrichment Chamber and Crusher run (block entity, energy buffer, 200 ticks, three slots,
furnace menu) with one extra input: a gas amount per operation. It fits the **`deep` tier** as a
machines-shaped feature — one block entity with its own saved state, a container, an energy balance
and a capability consumer; no entity, renderer, dimension or custom vanilla hook.

### What the jar says (upstream truth, read from `v1.21.1-10.7.19.85`)

| value | source | port |
|---|---|---|
| usage **400 FE/t** | `UsageConfig.java:64` (`chemicalInjectionChamber`, default `400L`) | `INJECTION_USAGE = 400` |
| storage **160,000 FE** | `StorageConfig.java:76-77` (`chemicalInjectionChamber`, `160_000L, 1`) | `INJECTION_CAPACITY = 160_000` |
| 200 ticks per operation, so **80,000 FE** | `TileEntityChemicalInjectionChamber` → `TileEntityAdvancedElectricMachine(BASE_TICKS_REQUIRED)` | `INJECTION_OPERATION = { 200, 400 }` |
| the machine's **own gas tank is 210 units** | `TileEntityAdvancedElectricMachine.java:66` (`MAX_GAS = 210`) | `INJECTION_TANK = 210` |
| insert-only for automation | `getInitialChemicalTanks` → `ConstantPredicates.notExternal()` when `randomizedConsumption` (the default, `true`) makes `allowExtractingChemical()` false | the chamber answers `mekanism:chemical` with `insert_chemical` capped at 210 and its own `extract` taking nothing from a foreign asker |
| **the gas is spent per tick, `chemical_input.amount` each** | `chemicalInputHandler = InputHelper.getConstantInputHandler`; `ItemStackConstantChemicalToObjectCachedRecipe.useResources` → `use(recipeChemical, operations × multiplier)` with `ChemicalUsageMultiplier.constantUse(BASE_TICKS_REQUIRED, …)` = 1 per tick | `per_tick` per operating tick, so a whole operation takes `per_tick × 200` |
| no gas (or a gas the recipe does not take) **holds** the progress | the constant-usage handler overrides `resetProgress` to `tracker.updateOperations(0)` | `IdleReason::NoChemical` (held, no energy spent) |
| recipe type `mekanism:injecting` | `TileEntityChemicalInjectionChamber.getRecipeType()` | `runtime::injecting` |
| block 3.5 / 16, `facing`×`active` | `MekanismBlockTypes.chemicalInjectionChamber` (`createMachine`), `blockstates/chemical_injection_chamber.json` | barrel template (3.5/16, `facing`×`open`), the same recorded deviation as the other machines |

The per-tick reading matters and is easy to get wrong: the jar writes `per_tick_usage: true` on all
91 injecting recipes, `baseTotalUsage` is the machine's **tick count** (200) and the multiplier is
**1 per tick**, which is then multiplied by the recipe's `chemical_input.amount`. So water vapour at
`amount: 1` costs 200 units an operation and a coral block at `amount: 5` costs 1,000 — not 1 and 5.

### The recipe table: 72 of the jar's 91 injecting recipes

`tools/gen_injecting.py` reads every `"type": "mekanism:injecting"` file in the jar and keeps a row
where both sides exist in this port:

- **item tags expanded to their 26.3 members** (`c:ores/{iron,gold,copper}`, `c:raw_materials/*`,
  `c:storage_blocks/raw_*`), each expansion its own row;
- **the chemical side is a list**: the jar writes either one id (`mekanism:oxygen`,
  `mekanism:hydrogen_chloride`) or a chemical **tag** — `mekanism:water_vapor` holds
  `mekanism:water_vapor` and `mekanism:steam`, and `recipe.test` accepts either, so one row names
  both and the machine runs on a tank of either;
- **22 skipped, each printed**: `c:bricks/normal`, `c:gunpowders` (output `mekanism:dust_sulfur`),
  `c:crystals/*` (no crystal item), the lead/osmium/tin/uranium ore and raw tags (no item), the
  plutonium pellet, and `from_crystal` rows — all items or outputs this port does not register.

Families carried: **copper oxidising** (27 rows: block, chiseled, bulb, door, grate, trapdoor, cut
copper and its slab/stairs, all three stages), **concrete solidifying** (16 coloured powders →
concrete), **coral reviving** (15 dead corals, blocks and fans), **dirt → mud**, **terracotta → clay**,
and the **shards** — `c:ores/{iron,gold,copper}` → 4 shards, `c:raw_materials/*` ×3 → 8, raw blocks
×1 (+2 gas) → 24, for the three materials, with the three `mekanism:shard_*` items carried.

### The consumer, in the port's three layers

- **`src/runtime.rs`** — `InjectionRecipe { input, chemical: &'static [&'static str], per_tick,
  output }`, `injecting::{recipe_for, lookup, ROW_COUNT}`, `process_injection_tick` (the shared
  machine rules plus the gas gates) and `injection_pull(recipe, tank) -> Option<(&'static str, u32)>`
  — **one tick's gas**, the chemical to ask for and how much. `Tank::spend` and `room_for` are the
  two helpers it shares with the older machines (`room_for` is the refactor of `process_tick`'s slot
  arithmetic, so both machines use one copy).
- **`src/support.rs`** — `InjectionPart`: `top_up_tank` (asks a neighbour through `CHEMICAL`, only
  when this tick could work) and `pull_chemical` (each move measured, each neighbour asked only when
  it holds the wanted chemical, the whole draw inside one `host.transaction`), then
  `process_injection_tick`, then `write_state` + `write_tank` into the payload. The chamber also
  **answers** `mekanism:chemical` with `ChemicalTank { capacity: 210 }` — the same handler the tank
  block uses, with the machine's capacity — so another mod can fill the machine directly, and its
  own `/mekanism chemical read` shows `0/210`.
- **Content** — `mekanism:chemical_injection_chamber` (barrel template 3.5/16, the upstream
  blockstate's `facing`×`open`, the upstream model, `_active` model and all 11 textures), the three
  `mekanism:shard_{iron,gold,copper}` items (the jar's `item/generated` models and textures), loot,
  the shaped recipe (vanilla stand-ins: 4 gold + 3 iron + iron block + copper block, the upstream
  pattern over ingredients this port has), the pickaxe tag, the creative tab and the lang keys.

The one structural choice worth naming, because it is a **deviation**: upstream's machine does not
pull. Its tank is filled by automation *pushing* into the chemical capability, and the machine only
runs when its tank already holds ≥ one operation's `per_tick` amount. This port's machine **pulls**
the gas it needs, one tick at a time, because that is the behaviour the slice is about (a consumer of
the capability) and because it makes the conservation provable: a whole operation draws exactly
`200 × per_tick` units from the neighbour and leaves the machine's own tank empty. Upstream's
buffer-plus-push model is reachable through the same capability (the chamber answers inserts), so no
behaviour is lost — only the automation direction differs.

### Red → green

The runtime rules and the glue's shape were written as tests first and ran red on the untouched tree
(`../_shared/evidence/mekanism/slice5-unit-red.log`):

```
error[E0432]: unresolved imports `crate::runtime::INJECTION_CAPACITY`, `crate::runtime::INJECTION_OPERATION`, `crate::runtime::INJECTION_TANK`, `crate::runtime::INJECTION_TICKS`, `crate::runtime::injecting`, `crate::runtime::injection_pull`, `crate::runtime::process_injection_tick`, `crate::runtime::room_for`
  --> src/support.rs:19:21
   |
19 |     EMPTY_CHEMICAL, INJECTION_CAPACITY, INJECTION_OPERATION, INJECTION_TANK, INJECTION_TICKS,
   |                     ^^^^^^^^^^^^^^^^^^  ^^^^^^^^^^^^^^^^^^^  ^^^^^^^^^^^^^^  ^^^^^^^^^^^^^^^ no `INJECTION_TICKS` in `runtime`
```

then the constants, the generator's table, the two runtime functions and the Part made the crate
green: **72 tests** (was 63) — 8 new `runtime::injection_tests`, 2 `support::tests`. One test-only
mistake was caught by the red run itself (the mid-operation "gas ran out" assertion fired on the
tick that emptied the tank, not the next one) and fixed in the test, not the rule.

### Coverage — every family this slice ships

| family | status | proof |
|---|---|---|
| the Chemical Injection Chamber block, block entity, 160,000 FE buffer, three slots, furnace menu | **tested** | `A1`/`A2` (give/place/read back), `B2` (loot), `B1` (crafts), `G1` (`0/160000 FE, …` and the machine's own line) |
| one injection operation: 80,000 FE, 200 ticks, the input consumed, the jar's output stack | **tested** | `G1`: `raw_iron x3` → `mekanism:shard_iron x8`, `energy … eq 80000` |
| the gas is pulled **through the capability** from a neighbour, one tick's worth per tick | **tested** | `G1`: tank `3,800/64,000` after `4,000`, machine's own tank `0`, `holds nothing 0/210 (answered by mekanism)` |
| no tank beside it → no progress, no FE spent | **tested** | `G2` (4,66,12): `progress 0/200, input minecraft:raw_iron x3`, `eq 160000` |
| a gas the recipe does not take → no progress, no FE, nothing drawn | **tested** | `G2` (7/8,66,12): oxygen tank, same idle line, tank still `4000/64000`; sweep control: a hydrogen tank at a raw-iron chamber, `5000/64000` unchanged |
| **all 72 carried injecting recipes** (input count, output id and count, input consumed, the tank short exactly `200 × per_tick`) | **tested** | `H`: `rows injected: 72 of 72` (`tools/inject_sweep.py`, six pairs per batch) |
| the iron/gold/copper shards: items, models, textures, give-able | **tested** | `A1` (give-able, 3 items) |
| the eight carried shaped recipes (the chamber's added) | **tested** | `B1` (`tools/craft_check.py`): eight crafts + five wrong-ingredient controls |
| the seven blocks' loot tables | **tested** | `B2`: each block drops its own item |
| `c:crystals/*` shard recipes, lead/osmium/tin/uranium shards, gunpowder → sulfur, plutonium pellets | **not ported** | those items are not registered; the generator prints each skipped file |
| the `active` front texture and the `_active` model | **not ported** | carried in `assets/`, unused: the block template's `open` state stands in for `active` (the other machines' recorded deviation) |
| factories (injecting factory), speed/energy/chemical upgrades, side configuration, the machine's own GUI | **not ported** | out of this slice (the same gaps as the other machines) |

### The ladder (one lease per step, `CARGO_INCREMENTAL=0`, no `--target-dir`)

| Step | Command | Result |
|---|---|---|
| runtime + glue tests (RED) | `cargo test --offline` on the untouched tree | **`error[E0432]`**, the new API missing (`slice5-unit-red.log`) |
| tests | `cargo test --offline` | **72 passed**, 0 failed (`sdk-test.log`) |
| lints | `cargo clippy --all-targets --offline -- -D warnings` | exit 0, 0 warnings (`sdk-clippy.log`) |
| format | `cargo fmt --check` | clean (`sdk-fmt.log`) |
| recipe tables | `gen_smelting.py --check`, `gen_enriching.py --check`, `gen_crushing.py --check`, `gen_injecting.py --check` | 163 / 129 / 145 / **72** rows (`sdk-recipe-tables.log`) |
| package | `rm -f Cargo.lock && cargo horizon-mod build` | `Built ./target/horizon-mod/mekanism.hmod` (`sdk-build.log`) |
| same package twice | the same again | **`cmp` identical** (`sdk-build-second.log`, `sdk-reproducible.txt`) |
| registry check | `cargo horizon-mod check mekanism.hmod` | `mekanism 0.2.4 (native-mod, format native-1/0a875da…/e59da90…, for 26.3)`, **105,226 B, SHA-256 `dc37efbc…9dac6c`**, exit 0 (`sdk-check.log`) |
| fits, the pin | `cargo horizon-mod fits mekanism.hmod --build 0a875da` | `0a875da  made for`, `FIT-PIN-EXIT:0` (`sdk-fits.log`, sha printed first) |
| fits, **a different build** | `cargo horizon-mod fits mekanism.hmod --build 0b14f8a` | `0b14f8a  fits`, `FIT-OTHER-EXIT:0` (`sdk-fits.log`) — the run that proves something |
| package gate | `python3 ports/tools/verify-sdk-package.py mekanism` | **1/1** (122 entries, no packed `Cargo.lock`) |
| archive shape | `unzip -l mekanism.hmod` | 122 files, no `Cargo.lock` (`sdk-entries.txt`) |

The launcher build (`launcher-game.sh build mekanism`, in a lease) printed `Compiling mekanism (1 of
1)` and produced `native-0a875da-8480d1934f65`, which is the trap's check that the binary under test
carries this package.

### In-game evidence (`--offscreen`, the launcher build)

`../_shared/evidence/mekanism-e2e/e2e-package.log` → `PASS` + `EXIT:0`, quoted from phase G:

```
== G1: a neighbour tank's gas reaches the chamber through the capability, and one operation takes exactly 200 of it ==
  chemical insert 4000 mekanism:hydrogen_chloride 0 66 12: chemical: inserted 4000 mekanism:hydrogen_chloride into mekanism:basic_chemical_tank (4000/64000)
  info(1,66,12): mekanism:chemical_injection_chamber: 0/160000 FE, progress 0/200, input minecraft:raw_iron x3, output empty x0
  energy(1,66,12): 157200
  info(1,66,12): mekanism:chemical_injection_chamber: 80000/160000 FE, progress 0/200, input empty x0, output mekanism:shard_iron x8
  energy(1,66,12): 80000
  chemical read 0 66 12: chemical: mekanism:basic_chemical_tank holds mekanism:hydrogen_chloride 3800/64000 (answered by mekanism)
  data get block 0 66 12 amount: 0, 66, 12 has the following block data: 3800
  data get block 1 66 12 amount: 1, 66, 12 has the following block data: 0
  chemical read 1 66 12: chemical: mekanism:chemical_injection_chamber holds nothing 0/210 (answered by mekanism)
== G2: without a tank beside it the chamber makes no progress and spends no FE ==
  chemical insert 4000 mekanism:oxygen 7 66 12: chemical: inserted 4000 mekanism:oxygen into mekanism:basic_chemical_tank (4000/64000)
  info(4,66,12): mekanism:chemical_injection_chamber: 160000/160000 FE, progress 0/200, input minecraft:raw_iron x3, output empty x0
  energy(4,66,12): 160000
  info(8,66,12): mekanism:chemical_injection_chamber: 160000/160000 FE, progress 0/200, input minecraft:raw_iron x3, output empty x0
  energy(8,66,12): 160000
  chemical read 7 66 12: chemical: mekanism:basic_chemical_tank holds mekanism:oxygen 4000/64000 (answered by mekanism)
```

and from phase H, the sweep (`tools/inject_sweep.py`) and its control:

```
== H: every carried injecting recipe in a real Chemical Injection Chamber ==
  rows from the jar's mekanism:injecting data: 72
  minecraft:black_concrete_powder x1 + mekanism:water_vapor x1/t -> {"count": 1, "item": "minecraft:black_concrete"} (chemical: mekanism:basic_chemical_tank holds mekanism:water_vapor 4800/64000 (answered by mekanism))
  ...
  minecraft:copper_block x1 + mekanism:oxygen x1/t -> {"count": 1, "item": "minecraft:exposed_copper"} (chemical: … holds mekanism:oxygen 4800/64000 …)
  minecraft:deepslate_iron_ore x1 + mekanism:hydrogen_chloride x1/t -> {"count": 4, "item": "mekanism:shard_iron"} (chemical: … holds mekanism:hydrogen_chloride 4800/64000 …)
  minecraft:dirt x1 + mekanism:water_vapor x1/t -> {"count": 1, "item": "minecraft:mud"} (chemical: … holds mekanism:water_vapor 4800/64000 …)
  ...
  minecraft:raw_copper_block x1 + mekanism:hydrogen_chloride x2/t -> {"count": 24, "item": "mekanism:shard_copper"} (chemical: … holds mekanism:hydrogen_chloride 4600/64000 …)
  minecraft:raw_iron x3 + mekanism:hydrogen_chloride x1/t -> {"count": 8, "item": "mekanism:shard_iron"} (chemical: … holds mekanism:hydrogen_chloride 4800/64000 …)
  minecraft:raw_iron_block x1 + mekanism:hydrogen_chloride x2/t -> {"count": 24, "item": "mekanism:shard_iron"} (chemical: … holds mekanism:hydrogen_chloride 4600/64000 …)
  ...
rows injected: 72 of 72
sweep PASS: all 72 carried injecting recipes ran in a real chamber with their declared input count and output stack, the input was consumed, and the neighbour tank lost exactly the gas the operation spent
== control: a tank of a chemical the recipe does not take moves nothing ==
  gas: chemical: mekanism:basic_chemical_tank holds mekanism:hydrogen 5000/64000 (answered by mekanism)
  machine: [{"count": 3, "item": "minecraft:raw_iron"}], 160000 FE
  control PASS: the raw iron is still there, nothing was made and no gas was drawn
```

What the numbers prove:

- **the gas came through the capability, not from the chamber**: the tank beside the chamber read
  `4,000` before the operation and `3,800` after, through `/mekanism chemical read` (the key, not the
  block id), and the two `/data get block` reads are the same fact from the saved data on **both**
  sides — the neighbour's `amount: 3800` and the machine's `amount: 0`. A machine that had made its
  own gas, or over-drawn a buffer, could not produce that pair;
- **the operation is exactly one operation**: 200 ticks × 400 FE = 80,000 FE, half of the 160,000
  buffer, and the input went from three raw iron to none while slot 2 gained the jar's **eight**
  `mekanism:shard_iron` (the `per_tick_usage` recipe `raw_ore ×3 + 1 hydrogen chloride → 8 shards`);
- **the gas cost is the recipe's, per tick**: every one of the 72 rows left its tank at exactly
  `5,000 − 200 × per_tick` — 4,800 for a one-unit row, 4,600 for the two-unit raw-block row, and
  4,000/3,500 for the three- and five-unit coral rows — so the table's `per_tick` column is what the
  machine spent, not a guess;
- **the controls are two-sided**: with no tank the machine held its progress at 0 and its 160,000 FE
  intact; with a tank of **oxygen** beside a raw-iron operation nothing moved either; and in the
  sweep's control a tank of **hydrogen** (a chemical the port knows, and the one the slice-4 report
  happened to name) was not drawn from at all, because the jar's raw-iron recipe takes
  `hydrogen_chloride`. The same phase with the tank present turns three raw iron into eight shards,
  so the absence is the machine's rule, not a broken harness.

| leg | result | evidence |
|---|---|---|
| package (default) | **`PASS` + `EXIT:0`** | `e2e-package.log` |
| unmodded game (`GAME=$CONTROL_GAME CONTROL=0`) | **`FAIL: give mekanism:energized_smelter failed` + `EXIT:1`** | `e2e-control.log` |
| fail-capable (`SELFTEST=1`) | **`FAIL: expected /mekanism info at 1,66,12 to say 'output empty x0', got 'mekanism:chemical_injection_chamber: 80000/160000 FE, progress 0/200, input empty x0, output mekanism:shard_iron x8'` + `EXIT:1`** | `e2e-selftest.log` |
| differential (`NOCABLE=1`) | **`PASS` + `EXIT:0`** (phase G passes with no cable too) | `e2e-nocable.log` |
| log gate | `python3 ports/tools/check-e2e-logs.py mekanism-e2e --strict` | `logs=6 ok=6 missing-exit=0 bad-exit=0` |

The `SELFTEST=1` flip moved to **this** slice's assertion (it was the chemical insert in slice 4):
the newest family is the one that has to prove it can fail, and it fails on the chamber's output
assertion, which runs before the crafting and machine phases.

### What the harness taught this slice

1. **A new member of the `BLOCKS` array moves every hard-coded probe.** Adding the chamber shifted
   the A2 "unknown block id is refused" probe onto the Basic Chemical Tank's slot, and the phase
   failed on a *correct* block. The probe now stands at `8,64,26`, past the array. The same class as
   the End portal's bedrock: a harness constant that a content change invalidates.
2. **A charged machine has already started.** `expect_contains … "160000/160000 FE, progress 0/200"`
   after `mekanism energy` is a race the machine wins: by the next `/mekanism info` it had run 64
   ticks. The charged state is asserted as `gt 0`, and the exact 80,000 after the operation.
3. **`ctl container` may elide empty trailing slots** (a machine holding only its input answered one
   slot, not three), so every slot assertion indexes defensively (`held[2] if len(held) > 2 else
   None`) instead of assuming a length.
4. `E2E_TMP` is now honoured: the scratch home goes under the launcher's `~/.cache/horizon-e2e/scratch`
   when the leg exports it, instead of a 7.5 GB `/tmp` tmpfs that has been 100 % full.

### Gaps after slice 5

Everything in *Gaps / deviations*, *Gaps after the migration*, *Gaps after slice 3* and *Gaps after
slice 4* still stands. Changed: the **injection chamber is ported**, so the ore-processing chain is
now smelter · enrichment · crusher · injection, and the port ships the three shards as items. Still
missing for the rest of the chain: the Purification Chamber (oxygen, still unported) and the
Ore Washer (water), the clumps/crystals/slurries, the factories, and the chemicals as items.

### `## Upstream defects fixed`

None found in this slice. Two upstream numbers were **misread first and then read correctly from the
source**, which is worth recording because a port that guessed would have shipped them wrong:

- `UsageConfig.chemicalInjectionChamber` is **400 FE/t** (not the 50 of the three simpler machines),
  so an operation costs 80,000 FE and the buffer is 160,000;
- the per-tick gas usage is `recipe.amount × 1/tick` for 200 ticks (`constantUse`), not the
  `chemical_input.amount` as a flat per-operation cost — which is why a coral block's `amount: 5`
  row costs 1,000 units.

### Deviations this slice records

- **The machine pulls its gas; upstream is pushed into.** Upstream's tank is a 210-unit buffer that
  automation fills through the chemical capability; the machine runs only when the tank already holds
  a tick's worth. This port keeps the buffer (210, insert-only, answered through
  `mekanism:chemical`) *and* lets the machine pull one tick's gas from an adjacent handler through
  the same key, because the slice is the capability's consumer. A whole operation therefore draws
  exactly `200 × per_tick` from the neighbour and leaves the machine's tank empty. A push-driven
  setup still works: the tank accepts inserts up to 210.
- **`randomizedConsumption` is not modelled.** Upstream's default (`true`) makes the gas usage
  statistical (a Poisson mean around one unit per tick); the port has no config, so it spends the
  deterministic `constantUse` amount — the same expected cost, exactly reproducible.
- **The chamber's own tank is not shown in `/mekanism info`** (the line stays the six-field machine
  line the other machines answer); it is read through `mekanism:chemical`
  (`/mekanism chemical read <pos>` → `0/210`) and through its saved `chemical`/`amount`.
- **The block is the barrel template** (`facing`×`open`, the idle front), not upstream's
  `facing`×`active` blockstate; the `_active` model and textures are carried, unused.
- **No upgrades, no factory, no ejector, no side configuration** — the same recorded gaps as the
  other machines.
- **The pull resolves because the provider is this same crate.** A capability lookup downcasts by the
  handler's **Rust type**, so `LevelRef::capability(host, &CHEMICAL, …)` answers only when the
  provider is this crate's `ChemicalTank` behind this crate's `Chemical` type — the limit
  `HANDOVER.md` §9k measured with `mekanisticrouters` (a second crate's same-named key and its own
  `Chemical` type is passed over). That is exactly the case here, so the consumer half works; a
  *third-party* consumer would need the shared `ChemicalResource` §9k asks `horizon-mod-vocab` for,
  and this slice deliberately does not try to solve it.

Skills: superpowers/using-superpowers,brainstorming,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

### Changelog (0.2.4) — supersedes 0.2.3

> **0.2.4 — the Chemical Injection Chamber, the chemical capability's first consumer.** A new machine
> on the shared recipe-machine core with a gas input: **400 FE/t × 200 ticks (80,000 FE an
> operation)**, a **160,000 FE** insert-only buffer, a **210-unit gas tank of its own** (insert-only,
> answered through `mekanism:chemical`), the same three slots and vanilla furnace menu, and the jar's
> `mekanism:injecting` table over the items this port has — **72 rows**: copper oxidising, concrete
> solidifying, coral reviving, dirt → mud, terracotta → clay, and ore/raw ore/raw block →
> **shards** for iron, gold and copper, with the three `mekanism:shard_*` items carried (models,
> textures, tab, lang). The machine **pulls one tick's gas at a time from a neighbour's tank through
> `mekanism:chemical`** and spends exactly `200 × per_tick` units an operation, leaving its own tank
> empty — the capability's consumer half, proven in game with the operation's FE, the product and the
> neighbour tank's delta all asserted, with no-tank and wrong-gas controls. Package: **122 entries,
> 105,226 B**, sha256 `dc37efbcea33fc5e7c0feb26fa2a126f947b107aa566dd90dc9cd91df49dac6c`; `check`
> exit 0; `fits` `made for` at the pin and `fits` at `0b14f8a`; 72 tests, clippy `-D warnings` clean;
> in game `PASS` + `EXIT:0` with all 72 injecting rows, the unmodded game `EXIT:1`, `SELFTEST=1`
> `EXIT:1`, `NOCABLE=1` `PASS` + `EXIT:0`.

## Slice 6 — the Purification Chamber (0.2.5, 2026-11-21)

### The scope authority, quoted

The slice comes from the port's own gap list. `notes.md` "Gaps / deviations" item 1 and
`FINDINGS.md` "Next slices" 1 both name it:

> Ore processing beyond smelting, enriching, crushing and injection (**Purification** and the Ore
> Washer — both need a second gas/fluid input — plus factories and the rest of the chain from the
> shards onward: the shards → clumps → dirty dust → dust steps need the purification chamber and the
> crusher on this port's items), …

> … next are the **Purification Chamber** (needs oxygen) and the Ore Washer (needs water as a gas).
> Both are `ItemStackChemicalToItemStack` machines of the same shape, so each is a slice like this
> one — with its own recipe table and a second gas id the table already validates against.

**Chosen: the Purification Chamber** (`mekanism:purifying`) — the same gas machine the injection
chamber is, on **oxygen**, with the jar's clump table. It fits the **`deep` tier** as a
machines-shaped feature (one block entity with its own saved state, a container, an energy balance
and a capability consumer), same as slice 5.

### One brief/artefact disagreement, and what the jar says

The brief for this slice asked to prove "the dirty dust back into this chamber gives a dust". The
jar does not: `data/mekanism/recipe/processing/<material>/dust/from_dirty_dust.json` is
`"type": "mekanism:enriching"`, and `mekanism:purifying` has **28** recipes, every one of them a
`processing/<material>/clump/from_*.json`. So the port follows the artefact: the chain is proven as
**clump → crusher → dirty dust → enrichment chamber → dust**, and phase I3 also puts a dirty dust
into a purification chamber as a counterfactual (no progress, no FE spent) so the table's rule is
two-sided. The alternative — inventing a purifying row — would have been a defect, not fidelity.

### What the jar says (upstream truth, read from `v1.21.1-10.7.19.85`)

| value | source | port |
|---|---|---|
| usage **200 FE/t** | `UsageConfig.java:56` (`purificationChamber`, default `200L`) | `PURIFY_USAGE = 200` |
| storage **80,000 FE** | `StorageConfig.java:57-61` (`purificationChamber`, `80_000L, 1`) | `PURIFY_CAPACITY = 80_000` |
| 200 ticks per operation, so **40,000 FE** | `TileEntityPurificationChamber` → `TileEntityAdvancedElectricMachine(BASE_TICKS_REQUIRED)` | `PURIFY_OPERATION = { 200, 200 }` |
| the machine's own gas tank is **210** units | `TileEntityAdvancedElectricMachine.java:66` (`MAX_GAS = 210`) | `PURIFY_TANK = 210` |
| insert-only for automation | `useStatisticalMechanics()` is the config default `true` → `allowExtractingChemical()` false → `ConstantPredicates.notExternal()` | answered through `mekanism:chemical`, inserts up to 210, foreign extract takes nothing |
| the gas is spent per tick | `chemical_input.amount` under `per_tick_usage: true`, through `ChemicalUsageMultiplier.constantUse` (1 unit/tick) | `per_tick` per operating tick, so an operation takes `per_tick × 200` |
| no gas (or another gas) **holds** the progress | the constant-usage handler overrides `resetProgress` to `updateOperations(0)` | `IdleReason::NoChemical` (held, no FE spent) |
| recipe type `mekanism:purifying` | `TileEntityPurificationChamber.getRecipeType()` | `runtime::purifying` |
| block 3.5 / 16, `facing`×`active` | `MekanismBlockTypes.PURIFICATION_CHAMBER` (`createFactoryMachine`), `blockstates/purification_chamber.json` | barrel template (3.5/16, `facing`×`open`), the same recorded deviation as the other machines |

The numbers were re-read for **this** machine rather than carried over from slice 5: it is **200
FE/t**, not the injection chamber's 400 and not the three simpler machines' 50, so an operation
costs 40,000 FE and the buffer is 80,000.

### The recipe table: 15 of the jar's 28 purifying recipes

`tools/gen_purifying.py` reads every `"type": "mekanism:purifying"` file in the jar and keeps a row
where both sides exist in this port:

- **item tags expanded to their 26.3 members** (`c:ores/{iron,gold,copper}`, `c:raw_materials/*`,
  `c:storage_blocks/raw_*`, `c:shards/{iron,gold,copper}`), each expansion its own row;
- the jar's 28 recipes are 4 files × 7 materials; the port registers iron, gold and copper, so 12
  recipes expand to **15 rows**: ore ×1 → **3** clumps (2 ores each for iron and copper, gold's two
  26.3 ores in the same expansion the other tables use), raw ore ×1 → **2**, raw block ×1 (+2 gas)
  → **18**, shard ×1 → **1**;
- **16 skipped, each printed**: the lead/osmium/tin/uranium ore, raw and shard tags — no such item
  in this port.

### The machine, in the port's three layers

- **`src/runtime.rs`** — `GasRecipe` (renamed from `InjectionRecipe`: the two machines run the same
  `ItemStackChemicalToItemStack` recipe type, so one shape serves both), `gas_pull` and
  `process_gas_tick` (renamed with it), `purifying::{recipe_for, lookup, ROW_COUNT}` and the five
  `PURIFY_*` constants.
- **`src/support.rs`** — `GasPart { operation, capacity, tank, recipe_for }` replaces the
  injection-only `InjectionPart`; the two machines are two `GasDecl` rows and one `Part`. The
  registration still answers `mekanism:chemical` with the machine's own 210-unit tank.
- **Content** — `mekanism:purification_chamber` (barrel template 3.5/16, the upstream blockstate's
  `facing`×`open`, the upstream model, `_active` model and all 12 textures), the three
  `mekanism:clump_{iron,gold,copper}` and three `mekanism:dirty_dust_*` items (the jar's
  `item/generated` models and textures), loot, the shaped recipe (vanilla stand-ins: 4 gold + 2
  redstone + 2 copper around an **Enrichment Chamber**, the upstream `ACA/OPO/ACA` pattern over
  ingredients this port has), the pickaxe tag, the creative tab and the lang keys.

Registering the clumps and dirty dusts also carries the two rows the chain needs, which the crusher
and enrichment generators had been printing as skipped: `c:clumps/*` → 1 dirty dust (crusher,
**145 → 148** rows) and `c:dirty_dusts/*` → 1 dust (enriching, **129 → 132** rows).

### Red → green

The runtime rules and the glue's declaration were written as tests first and ran red on the
untouched tree (`../_shared/evidence/mekanism/slice6-unit-red.log`):

```
error[E0425]: cannot find value `PURIFICATION` in this scope
    --> src/support.rs:1328:37
     |
1328 |         assert_eq!(machine_capacity(PURIFICATION), Some(PURIFY_CAPACITY));
     |                                     ^^^^^^^^^^^^ not found in this scope
…
error: could not compile `mekanism` (lib test) due to 34 previous errors
```

Then the constants, the generator's table, the shared gas core and the `GasPart` made the crate
green: **78 tests** (was 72) — 5 new `runtime::purification_tests`, 1 `support::tests`.

### Coverage — every family this slice ships

| family | status | proof |
|---|---|---|
| the Purification Chamber block, block entity, 80,000 FE buffer, three slots, furnace menu | **tested** | `A1`/`A2` (give/place/read back), `B2` (loot), `B1` (crafts), `I1` (`0/80000 FE, ...`) |
| one purification operation: 40,000 FE, 200 ticks, the input consumed, the jar's output stack | **tested** | `I1`: `iron_ore x1` → `mekanism:clump_iron x3`, `energy eq 40000` |
| oxygen pulled **through the capability** from a neighbour, one tick's worth per tick | **tested** | `I1`: tank `4000 → 3800`, machine's own tank `0` (`holds nothing 0/210 (answered by mekanism)`) |
| no tank beside it → no progress, no FE spent | **tested** | `I2` (4,66,16): `progress 0/200, input minecraft:iron_ore x1`, `eq 80000` |
| hydrogen chloride (the injection chamber's gas) → no progress, no FE, nothing drawn | **tested** | `I2` (7/8,66,16): same idle line, tank still `4000/64000`; sweep control: a hydrogen chloride tank at an iron-ore chamber, `5000/64000` unchanged |
| **all 15 carried purifying recipes** (input count, output id and count, input consumed, tank short exactly `200 × per_tick`) | **tested** | `J`: `rows purifying: 15 of 15` (`tools/gas_sweep.py --kind purifying`) |
| the jar's chain: clump → crusher → dirty dust | **tested** | `I3`: crusher reads `output mekanism:dirty_dust_iron x1`, `10000/20000 FE` left |
| dirty dust → dust (the jar's **enriching** row) | **tested** | `I3`: enrichment chamber reads `output mekanism:dust_iron x1`, `10000/20000 FE` left |
| a dirty dust in a purification chamber makes nothing (counterfactual) | **tested** | `I3`: `progress 0/200, input mekanism:dirty_dust_iron x1`, `eq 80000` |
| the three clumps and three dirty dusts: items, models, textures, give-able | **tested** | `A1` (6 items give-able) |
| the nine carried shaped recipes | **tested** | `B1` (`tools/craft_check.py`): nine crafts + six wrong-ingredient controls |
| the eight blocks' loot tables | **tested** | `B2`: each block drops its own item |
| lead/osmium/tin/uranium clumps and their ores | **not ported** | those items are not registered; the generator prints each skipped file |
| the `active` front texture and the `_active` model | **not ported** | carried in `assets/`, unused: the block template's `open` state stands in for `active` (the other machines' recorded deviation) |
| factories (purifying factory), upgrades, side configuration, the machine's own GUI | **not ported** | out of this slice (the same gaps as the other machines) |

### The ladder (one lease per step, `CARGO_INCREMENTAL=0`, no `--target-dir`)

| Step | Command | Result |
|---|---|---|
| runtime + glue tests (RED) | `cargo test --offline` on the untouched tree | **34 errors**, the new API missing (`slice6-unit-red.log`) |
| tests | `cargo test --offline` | **78 passed**, 0 failed (`sdk-test.log`) |
| lints | `cargo clippy --all-targets --offline -- -D warnings` | exit 0, 0 warnings (`sdk-clippy.log`) |
| format | `cargo fmt --check` | clean (`sdk-fmt.log`) |
| recipe tables | `gen_smelting.py --check`, `gen_enriching.py --check`, `gen_crushing.py --check`, `gen_injecting.py --check`, `gen_purifying.py --check` | 163 / **132** / **148** / 72 / **15** rows (`slice6-recipe-tables.log`) |
| package | `rm -f Cargo.lock && cargo horizon-mod build` | `Built ./target/horizon-mod/mekanism.hmod` (`sdk-build.log`) |
| same package twice | the same again | **`cmp` identical** (`sdk-build-second.log`, `sdk-reproducible.txt`) |
| registry check | `cargo horizon-mod check mekanism.hmod` | `mekanism 0.2.5 (native-mod, format native-1/0a875da…/e59da90…, for 26.3)`, **124,275 B, SHA-256 `ac8289c8…3828`**, exit 0 (`sdk-check.log`) |
| fits, the pin | `cargo horizon-mod fits mekanism.hmod --build 0a875da` | `0a875da  made for`, `FIT-PIN-EXIT:0` (`sdk-fits.log`, sha printed first) |
| fits, **a different build** | `cargo horizon-mod fits mekanism.hmod --build 0b14f8a` | `0b14f8a  fits`, `FIT-OTHER-EXIT:0` (`sdk-fits.log`) — the run that proves something |
| package gate | `python3 ports/tools/verify-sdk-package.py mekanism` | **1/1** (159 entries, no packed `Cargo.lock`) |
| archive shape | `unzip -l mekanism.hmod` | 159 files, no `Cargo.lock` (`sdk-entries.txt`) |

The launcher build (`launcher-game.sh build mekanism`, in a lease) printed `Compiling mekanism (1 of
1)` and produced `native-0a875da-6e2fafb2fa07`, which is the trap's check that the binary under test
carries this package.

### In-game evidence (`--offscreen`, the launcher build)

`../_shared/evidence/mekanism-e2e/e2e-package.log` → `PASS` + `EXIT:0`, quoted from phases I and J:

```
== I1: one iron ore becomes three clumps for 40,000 FE and exactly 200 oxygen ==
  chemical insert 4000 mekanism:oxygen 0 66 16: chemical: inserted 4000 mekanism:oxygen into mekanism:basic_chemical_tank (4000/64000)
  info(1,66,16): mekanism:purification_chamber: 0/80000 FE, progress 0/200, input minecraft:iron_ore x1, output empty x0
  energy(1,66,16): 78800
  info(1,66,16): mekanism:purification_chamber: 40000/80000 FE, progress 0/200, input empty x0, output mekanism:clump_iron x3
  energy(1,66,16): 40000
  chemical read 0 66 16: chemical: mekanism:basic_chemical_tank holds mekanism:oxygen 3800/64000 (answered by mekanism)
  data get block 0 66 16 amount: 0, 66, 16 has the following block data: 3800
  data get block 1 66 16 amount: 1, 66, 16 has the following block data: 0
  chemical read 1 66 16: chemical: mekanism:purification_chamber holds nothing 0/210 (answered by mekanism)
== I2: without oxygen, or with the injection chamber's hydrogen chloride, nothing moves ==
  chemical insert 4000 mekanism:hydrogen_chloride 7 66 16: chemical: inserted 4000 mekanism:hydrogen_chloride into mekanism:basic_chemical_tank (4000/64000)
  info(4,66,16): mekanism:purification_chamber: 80000/80000 FE, progress 0/200, input minecraft:iron_ore x1, output empty x0
  energy(4,66,16): 80000
  info(8,66,16): mekanism:purification_chamber: 80000/80000 FE, progress 0/200, input minecraft:iron_ore x1, output empty x0
  energy(8,66,16): 80000
  chemical read 7 66 16: chemical: mekanism:basic_chemical_tank holds mekanism:hydrogen_chloride 4000/64000 (answered by mekanism)
== I3: the jar's chain: clump -> crusher -> dirty dust -> enriching chamber -> dust ==
  info(0,68,16): mekanism:crusher: 10000/20000 FE, progress 0/200, input empty x0, output mekanism:dirty_dust_iron x1
  energy(0,68,16): 10000
  info(3,68,16): mekanism:enrichment_chamber: 10000/20000 FE, progress 0/200, input empty x0, output mekanism:dust_iron x1
  energy(3,68,16): 10000
  info(6,68,16): mekanism:purification_chamber: 80000/80000 FE, progress 0/200, input mekanism:dirty_dust_iron x1, output empty x0
  energy(6,68,16): 80000
  a clump crushed into a dirty dust and that dirty dust enriched into a dust; the purification chamber has no row for a dirty dust
== J: every carried purifying recipe in a real Purification Chamber ==
  rows from the jar's mekanism:purifying data: 15
  minecraft:copper_ore x1 + mekanism:oxygen x1/t -> {"count": 3, "item": "mekanism:clump_copper"} (chemical: mekanism:basic_chemical_tank holds mekanism:oxygen 4800/64000 (answered by mekanism))
  …
  minecraft:raw_iron_block x1 + mekanism:oxygen x2/t -> {"count": 18, "item": "mekanism:clump_iron"} (chemical: mekanism:basic_chemical_tank holds mekanism:oxygen 4600/64000 (answered by mekanism))
rows purifying: 15 of 15
sweep PASS: all 15 carried purifying recipes ran in a real machine with their declared input count and output stack, the input was consumed, and the neighbour tank lost exactly the gas the operation spent
== control: a tank of a gas the purifying recipe does not take moves nothing ==
  gas: chemical: mekanism:basic_chemical_tank holds mekanism:hydrogen_chloride 5000/64000 (answered by mekanism)
  machine: [{"count": 1, "item": "minecraft:iron_ore"}], 80000 FE
  control PASS: the input is still there, nothing was made and no gas was drawn
```

What the numbers prove:

- **the operation is exactly one operation at the jar's price**: 200 ticks × 200 FE = 40,000 FE —
  the buffer goes 80,000 → **40,000**, the input leaves the slot and slot 2 gains the jar's
  **three** `mekanism:clump_iron`;
- **the oxygen is the recipe's, per tick**: the neighbour tank goes 4,000 → **3,800** (exactly
  `200 × 1`), and the machine's own tank reads **0**, so nothing was manufactured or over-drawn;
- **the controls are two-sided**: with no tank the machine held its progress at 0 and its 80,000 FE
  intact; with the **injection chamber's** hydrogen chloride beside it nothing moved either, and the
  tank was not drawn from at all — the gas id in the table is what decides, not the presence of a
  tank;
- **every row costs what it declares**: a one-unit row leaves 4,800, the raw-block rows (2/tick)
  leave 4,600, and each produced the jar's stack (18 for a raw block, 3 for an ore, 2 for a raw ore,
  1 for a shard);
- **the chain runs end to end**: the clump crushed into a dirty dust for 10,000 FE, that dirty dust
  enriched into a dust for 10,000 FE, and the same dirty dust in a purification chamber made
  nothing with all 80,000 FE intact.

| leg | result | evidence |
|---|---|---|
| package (default) | **`PASS` + `EXIT:0`** | `e2e-package.log` |
| unmodded game (`GAME=$CONTROL_GAME CONTROL=0`) | **`FAIL: give mekanism:energized_smelter failed` + `EXIT:1`** | `e2e-control.log` |
| fail-capable (`SELFTEST=1`) | **`FAIL: expected /mekanism info at 1,66,16 to say 'output empty x0', got 'mekanism:purification_chamber: 40000/80000 FE, progress 0/200, input empty x0, output mekanism:clump_iron x3'` + `EXIT:1`** | `e2e-selftest.log` |
| differential (`NOCABLE=1`) | **`PASS` + `EXIT:0`** (phase I passes with no cable too) | `e2e-nocable.log` |
| log gate | `python3 ports/tools/check-e2e-logs.py mekanism-e2e --strict` | `logs=6 ok=6 missing-exit=0 bad-exit=0` |

The `SELFTEST=1` flip moved to **this** slice's assertion (it was the injection chamber's output):
the newest family is the one that has to prove it can fail.

### What the harness taught this slice

1. **A Python tool's stdout is block-buffered when it is piped**, so a sweep that prints only per
   batch can go silent for minutes while it is working: the first D-sweep run was killed by
   `e2e-guard`'s 900 s idle limit with no output after `rows … 148` (kept as
   `../_shared/evidence/mekanism/e2e-attempt-idle-timeout.log`). Every tool call in `tools/e2e.sh`
   is `python3 -u` now, so the guard sees real liveness; the run then passed. The guard itself is
   real: its `EXIT:124` was a scheduling signal, not a port defect.
2. **A new member of the `BLOCKS` array moves the A2 probe again**: the unknown-id probe stood at
   `8,64,26`, which is now the eighth block's slot, so it moved to `10,64,26`. (Same class as slice
   5's note.)
3. **The brief's chain step and the jar disagree**: `from_dirty_dust` is `mekanism:enriching`, not
   `mekanism:purifying` (see above). The e2e therefore proves the jar's chain and keeps the
   purification chamber's missing row as a counterfactual, rather than inventing a recipe.

### Gaps after slice 6

Everything in *Gaps / deviations*, *Gaps after the migration*, *Gaps after slice 3*, *Gaps after
slice 4* and *Gaps after slice 5* still stands. Changed: the **purification chamber is ported**, so
the ore-processing chain is now smelter · enrichment · crusher · injection · purification, and the
port ships the three clumps and three dirty dusts, which also carries the crusher's clump rows and
the enrichment chamber's dirty-dust rows. Still missing: the **Ore Washer** (water as a gas), the
crystals and slurries, the factories, the chemicals as items, and the `c:ores/gold` expansion still
omits `minecraft:nether_gold_ore` in all three ore-table generators (a pre-existing gap of the tag
expansion, not introduced here).

### `## Upstream defects fixed`

None found in this slice. The one candidate — a purification chamber "should" turn a dirty dust into
a dust — is not a defect: the jar's own data puts that step in the enrichment chamber, and the port
follows the data.

### Deviations this slice records

- **The machine pulls its gas; upstream is pushed into** — the slice-5 deviation, unchanged and for
  the same reason (this slice is the same consumer through `mekanism:chemical`).
- **`randomizedConsumption` is not modelled**: the deterministic `constantUse` amount (1 unit/tick)
  is spent instead of the statistical mean, exactly as the injection chamber records.
- **The block is the barrel template** (`facing`×`open`), not upstream's `facing`×`active`; the
  `_active` model and 12 textures are carried, unused.
- **No upgrades, no factory, no ejector, no side configuration, no GUI** — the other machines' gaps.
- **The purification chamber has no recipe for a dirty dust** — the jar's rule, proven in `I3`.

Skills: superpowers/using-superpowers,brainstorming,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

### Changelog (0.2.5) — supersedes 0.2.4

> **0.2.5 — the Purification Chamber, the jar's clump table and the ore-processing chain's middle
> step.** A new machine on the shared gas-machine core (the same `ItemStackChemicalToItemStack`
> machine the injection chamber is): **200 FE/t × 200 ticks (40,000 FE an operation)**, an **80,000
> FE** insert-only buffer, the same **210-unit** oxygen tank answered through `mekanism:chemical`,
> the same three slots and vanilla furnace menu, and the jar's `mekanism:purifying` table over the
> items this port has — **15 rows**: ore → **3 clumps**, raw ore → **2**, raw block → **18** and
> shard → **1** for iron, gold and copper, with the six `mekanism:clump_*` and
> `mekanism:dirty_dust_*` items carried (models, textures, tab, lang). Registering them also carries
> the crusher's clump → dirty dust rows (145 → 148) and the enrichment chamber's dirty dust → dust
> rows (129 → 132), so the jar's chain is complete in game: clump → crusher → dirty dust → enriching
> chamber → dust, while a purification chamber has no row for a dirty dust (the jar's
> `from_dirty_dust` is an enriching recipe). The machine pulls one tick's oxygen at a time from a
> neighbour tank through `mekanism:chemical` and spends exactly `200 × per_tick` units an operation.
> Package: **159 entries, 124,275 B**, sha256
> `ac8289c802ffdba25a1b3f7a96fea5c0904b8c7a65d20ca49417dea6f9363828`; `check` exit 0; `fits` `made
> for` at the pin and `fits` at `0b14f8a`; 78 tests, clippy `-D warnings` clean; in game `PASS` +
> `EXIT:0` with all 15 purifying rows and the chain proven, the unmodded game `EXIT:1`, `SELFTEST=1`
> `EXIT:1`, `NOCABLE=1` `PASS` + `EXIT:0`.

## Slice 7 — the basic factory family (0.2.6, 2026-11-22)

### The scope authority, quoted

The slice is the port's own next gap, named by both lists:

> **Factories** (`basic_smelting_factory` etc.): the same recipe in parallel, hearts of the
> `TileEntityFactory` family; needs multi-operation-per-tick (`operationsPerTick`) and a larger
> energy buffer. (`FINDINGS.md` "Next slices" 2)

> Ore processing beyond smelting, enriching, crushing and injection … plus factories and the rest of
> the chain … (`notes.md` "Gaps / deviations" 1)

and the 0.2.5 report's own next-slice proposal: **the basic factory family — `mekanism:basic_purifying_factory`
plus its four siblings**, the same recipes in parallel, `operationsPerTick`, a larger buffer and one
input/output pair per process.

**Chosen: all five Basic factories** (`basic_smelting_factory`, `basic_enriching_factory`,
`basic_crushing_factory`, `basic_injecting_factory`, `basic_purifying_factory`) — one block per item
machine the port already runs. It fits the **`deep` tier** as a machines-shaped feature (five block
entities with their own saved state, containers, energy balances, and two capability consumers), and
it ships nothing the port does not already have a recipe table for.

### What the jar says (upstream truth, re-read for this family)

Every number was re-read from `v1.21.1-10.7.19.85`; none is carried over from slices 5–6, whose
usage figures differ from each other and from these.

| value | source | port |
|---|---|---|
| **three processes** in a basic factory | `common/tier/FactoryTier.java` — `BASIC(BaseTier.BASIC, 3)` | `FACTORY_PROCESSES = 3` |
| **buffer = max(base storage / 2, base usage) × processes** | `common/content/blocktype/Factory.java` — `setMachineData`: `clampToLong(Math.max(origEnergy.getConfigStorage() * 0.5, origEnergy.getUsage()) * tier.processes)` | `factory_capacity`, so **30,000** FE for smelting/enriching/crushing (20,000/2 × 3), **240,000** for injecting (160,000/2 × 3) and **120,000** for purifying (80,000/2 × 3) |
| **usage is the base machine's, per process** | `MekanismBlockTypes.…withEnergyConfig(MekanismConfig.usage.<machine>, …)`; `UsageConfig.java`: smelter/enrichment/crusher **50**, purification **200**, injection **400** | `SMELTER_OPERATION`/`CHAMBER_OPERATION`/`CRUSHER_OPERATION`/`PURIFY_OPERATION`/`INJECTION_OPERATION` — a working process spends its own tick, so three working processes cost 3 × usage per tick |
| **200 ticks per operation** | `TileEntityFactory.BASE_TICKS_REQUIRED = 10 * TICKS_PER_SECOND` | `FACTORY_TICKS = 200` |
| **one input and one output slot per process** | `TileEntityItemToItemFactory.addSlots`: a `FactoryInputInventorySlot` and an `OutputInventorySlot` at x = base + i × mult, one `FactoryRecipeCacheLookupMonitor` per process | slots 0–2 inputs, 3–5 outputs; one progress per process |
| **`operationsPerTick`** | `TileEntityFactory.recalculateUpgrades`: `MekanismUtils.getOperationsPerTick(this, BASE_TICKS_REQUIRED, 1)`; `MekanismUtils.java:339` — one per tick unless a speed-upgraded operation takes less than a tick | `operations_per_tick(ticks × 10, 1)`; the port ships no upgrades, so **1**, and the rule is unit-tested |
| **one shared tank of `MAX_GAS` × processes** | `TileEntityItemStackChemicalToItemStackFactory.getInitialChemicalTanks`: `BasicChemicalTank.inputModern(capacity * tier.processes, …)`, `cap = AttributeFactoryType…` → `TileEntityAdvancedElectricMachine.MAX_GAS` (**210**) | `INJECTING_FACTORY_TANK` = `PURIFYING_FACTORY_TANK` = **630** |
| **one energy container for all processes** | `TileEntityFactory.getInitialEnergyContainers`: one `MachineEnergyContainer.input(this, …)`; `onUpdateServer` runs each process's monitor against it | one buffer for the block; every process's tick draws from it |
| recipe type per factory type | `TileEntityItemStackToItemStackFactory.getRecipeType` (SMELTING/ENRICHING/CRUSHING) and `TileEntityItemStackChemicalToItemStackFactory.getRecipeType` (INJECTING/PURIFYING) | the existing `smelting`, `enriching`, `crushing`, `injecting`, `purifying` tables |
| block 3.5 / 16, `facing` × `active` | `MekanismBlockTypes.getFactory(tier, type)` → `FactoryBuilder`, `blockstates/basic_<type>_factory.json` | barrel template (3.5/16, stone, requires a tool), `facing` × `open` — the other machines' recorded deviation |
| recipe `mekanism:mek_data`, `ACA/IPI/ACA` over `mekanism:alloys/basic`, `c:circuits/basic`, `c:ingots/iron` and the base machine | `data/mekanism/recipe/factory/basic/<type>.json` | `minecraft:crafting_shaped`, the same pattern and base machine, gold/redstone/iron as the stand-ins (the precedent of the nine earlier recipes) |

### The family, in the port's three layers

- **`src/runtime.rs`** — the `FACTORY_*` constants and the pure rules: `factory_capacity`
  (`Factory.setMachineData`), `factory_tank`, `operations_per_tick` (`getOperationsPerTick`), the
  `FactoryProcess` (progress + its own input/output pair), `process_factory_tick` and
  `process_gas_factory_tick` (the existing single-machine cores run once per process over one shared
  buffer/tank), and `factory_gas_want` (one tick's gas per **working** process, less what the tank
  already holds, and nothing at all while the buffer cannot pay for a tick).
- **`src/support.rs`** — `FactorPart`/`GasFactoryPart` and the two declaration tables
  (`FactoryDecl`, `GasFactoryDecl`), a six-slot container (`factory_container`, no menu), the
  `factory_capacity`/`factory_ticks` entries in the two tables `/mekanism` reads, the factory branch
  of `/mekanism info` (the sum of the three process slots, so nine clumps in three output slots
  read `x9`), the `progress` **int array** the factory saves (upstream's `SerializationConstants.PROGRESS`),
  and the 630-unit chemical capability on the two gas factories.
- **Content** — five blocks (`basic_{smelting,enriching,crushing,injecting,purifying}_factory`) with
  their blockstates/models/textures (the jar's per-type fronts, sides, backs, tops and bottoms, plus
  the shared back panel and the enriching `elements` texture), item models, block declarations,
  loot tables, the five shaped recipes, the pickaxe tag, the creative tab and the lang keys.

### Red → green

The new rules were written as tests first and ran red on the untouched tree
(`../_shared/evidence/mekanism/slice7-unit-red.log`, then `slice7-unit-red-2.log` for the gas-ask
function):

```
error[E0425]: cannot find value `FACTORY_SLOTS` in this scope
error[E0425]: cannot find value `SMELTING_FACTORY` in this scope
...
error[E0425]: cannot find function `factory_gas_want` in this scope
error: could not compile `mekanism` (lib test) due to 71 previous errors
```

Then the constants, the two tick loops and the declarations made the crate green: **92 tests**
(was 78) — 11 new `runtime::factory_tests` and 3 new `support::factory_support_tests`.

### Coverage — every family this slice ships

| family | status | proof |
|---|---|---|
| the five factory blocks, block entities, buffers and six slots | **tested** | `A1`/`A2` (13 blocks give-able/place/read back), `B2` (loot), `B1` (the five craft), `K1`/`K4` (`/mekanism info` reports each buffer and the three-process line) |
| a basic purifying factory: three ore in three processes → 9 clumps, 3 × 40,000 FE, 3 × 200 oxygen | **tested** | `K1`: `input empty x0, output mekanism:clump_iron x9`, `energy eq 0`, tank `3400/64000`; unit: `three_ore_in_three_processes_make_three_operations_side_by_side`, `a_gas_factory_spends_one_tick_of_each_process_s_gas` |
| **one** ore in one process is **one** operation (3 clumps, 40,000 FE, 200 gas) | **tested** | `K2`: `output mekanism:clump_iron x3`, `energy eq 80000`, tank `3800/64000`; unit: `one_process_working_costs_one_operation_not_the_whole_factory` |
| the buffer is shared per process: 40,000 FE buys 200 progress ticks, not three operations | **tested** | `K3`: `0/120000 FE (3 processes), progress 67/200, input minecraft:iron_ore x3, output empty x0`, `energy eq 0`, tank `3800/64000`; unit: `the_shared_buffer_pays_for_every_working_process` |
| a basic smelting factory: three ore → three ingots for the 30,000 FE buffer | **tested** | `K4`: `output minecraft:iron_ingot x3`, `energy eq 0` |
| a factory with an input it has no recipe for burns nothing | **tested** | `K5`: `progress 0/200, input minecraft:diamond x1`, `eq 30000` |
| the factories' FE, progress array and slots survive save + relaunch | **tested** | persistence phase: the drained K3 factory reads back `0/120000 FE (3 processes), progress 67/200, input minecraft:iron_ore x3` |
| `operationsPerTick` | **tested** | unit `a_whole_tick_operation_is_one_operation_per_tick` (200 ticks → 1; 0.5 tick → 2) |
| the five recipes craft, ingredients consumed | **tested** | `B1` (`craft_check.py`) and one wrong-ingredient factory control |
| the `active` front texture and the `_active` models | **not ported** | carried, unused: the block template's `open` stands in for `active` (the other machines' deviation) |
| the factories' own GUI (six slots, three progress bars, sorting) | **not ported** | `menu: None`; `/mekanism info` and hoppers reach the six slots |
| upgrades, side configuration, ejector, sorting | **not ported** | no upgrade system in this port, so `operationsPerTick` is the baseline 1 |
| advanced/elite/ultimate factories | **not ported** | `FactoryTier` rows 5/7/9; the five basic blocks are the slice |

### The ladder (one lease per step, `CARGO_INCREMENTAL=0`, no `--target-dir`)

| Step | Command | Result |
|---|---|---|
| runtime + glue tests (RED) | `cargo test --offline` on the untouched tree | **71 errors**, the new API missing (`slice7-unit-red.log`; the gas ask, `slice7-unit-red-2.log`, 32 errors) |
| tests | `cargo test --offline` | **92 passed**, 0 failed (`sdk-test.log`) |
| lints | `cargo clippy --all-targets --offline -- -D warnings` | exit 0, 0 warnings (`sdk-clippy.log`) |
| format | `cargo fmt --check` | clean (`sdk-fmt.log`) |
| recipe tables | the five `gen_*.py --check` (`HORIZON_RES` = the prepared 26.3 root) | 163 / 132 / 148 / 72 / 15 rows (`slice7-recipe-tables.log`) |
| package | `rm -f Cargo.lock && cargo horizon-mod build` | `Built ./target/horizon-mod/mekanism.hmod` (`slice7-build.log`) |
| same package twice | the same again | **`cmp` identical** (`slice7-build-second.log`, `slice7-reproducible.txt`) |
| registry check | `cargo horizon-mod check mekanism.hmod` | `mekanism 0.2.6 (native-mod, format native-1/0a875da…/e59da90…, for 26.3)`, **161,073 B, SHA-256 `6633dde7…0e67`**, exit 0 (`slice7-check.log`) |
| fits, the pin | `cargo horizon-mod fits mekanism.hmod --build 0a875da` | `0a875da  made for`, `FIT-PIN-EXIT:0` (`slice7-fits.log`, sha printed first) |
| fits, **a different build** | `cargo horizon-mod fits mekanism.hmod --build 0b14f8a` | `0b14f8a  fits`, `FIT-OTHER-EXIT:0` (`slice7-fits.log`) |
| package gate | `python3 ports/tools/verify-sdk-package.py mekanism` | **1/1** (220 entries, no packed `Cargo.lock`) |
| archive shape | `unzip -l mekanism.hmod` | 220 files, no `Cargo.lock` |

The launcher build (`launcher-game.sh build mekanism`, in a lease) printed `Compiling mekanism (1 of
1)` and produced `native-0a875da-c9d32f247453` (`slice7-launcher-build.log`). The stale
`native-0a875da-ec80a5edc241` build (same 0.2.6 manifest, older code) was removed first — the
launcher reuses a build when the manifest is byte-identical, so an edit inside an unpublished
version is invisible until the old `versions/native-*` folder and its export are gone.

### In-game evidence (`--offscreen`, the launcher build)

`../_shared/evidence/mekanism-e2e/e2e-package.log` → `PASS` + `EXIT:0`, quoted from phase K and the
persistence phase:

```
== K1: three ore in three processes become nine clumps for 600 oxygen and 120,000 FE ==
  chemical insert 4000 mekanism:oxygen 0 70 0: chemical: inserted 4000 mekanism:oxygen into mekanism:basic_chemical_tank (4000/64000)
  info(1,70,0): mekanism:basic_purifying_factory: 0/120000 FE (3 processes), progress 0/200, input minecraft:iron_ore x3, output empty x0
== K2: one ore in one process is one operation, not three ==
== K3: the buffer is shared: 40,000 FE buys 200 progress ticks, not three operations ==
== K4: the item factory path: three ore smelt side by side for the 30,000 FE buffer ==
  info(0,70,12): mekanism:basic_smelting_factory: 0/30000 FE (3 processes), progress 0/200, input minecraft:iron_ore x3, output empty x0
== K5: a factory with an input it has no recipe for makes no progress and burns nothing ==
  info(1,70,0): mekanism:basic_purifying_factory: 0/120000 FE (3 processes), progress 0/200, input empty x0, output mekanism:clump_iron x9
  energy(1,70,0): 0
  chemical read 0 70 0: chemical: mekanism:basic_chemical_tank holds mekanism:oxygen 3400/64000 (answered by mekanism)
  info(1,70,4): mekanism:basic_purifying_factory: 80000/120000 FE (3 processes), progress 0/200, input empty x0, output mekanism:clump_iron x3
  energy(1,70,4): 80000
  chemical read 0 70 4: chemical: mekanism:basic_chemical_tank holds mekanism:oxygen 3800/64000 (answered by mekanism)
  info(1,70,8): mekanism:basic_purifying_factory: 0/120000 FE (3 processes), progress 67/200, input minecraft:iron_ore x3, output empty x0
  energy(1,70,8): 0
  chemical read 0 70 8: chemical: mekanism:basic_chemical_tank holds mekanism:oxygen 3800/64000 (answered by mekanism)
  info(0,70,12): mekanism:basic_smelting_factory: 0/30000 FE (3 processes), progress 0/200, input empty x0, output minecraft:iron_ingot x3
  energy(0,70,12): 0
  info(0,70,16): mekanism:basic_smelting_factory: 30000/30000 FE (3 processes), progress 0/200, input minecraft:diamond x1, output empty x0
  energy(0,70,16): 30000
== persistence: save, quit and relaunch read the block entities back ==
  after relaunch, factory: mekanism:basic_purifying_factory: 0/120000 FE (3 processes), progress 67/200, input minecraft:iron_ore x3, output empty x0
```

and from phase A/B, the content and recipe half:

```
  13 blocks and 13 items are give-able
  13 blocks place and read back; an unknown id is refused
  13 blocks each dropped their own item
  basic purifying factory: 4 gold + 2 redstone + 2 iron + a mekanism:purification_chamber -> {"count": 1, "item": "mekanism:basic_purifying_factory", "slot": 200}
  (… the other four factories, the nine earlier recipes and the wrong-ingredient controls …)
```

What the numbers prove:

- **three processes, not three operations in a row**: three ore all leave their slots in the same
  200 ticks and the three output slots hold **nine** clumps; the buffer goes 120,000 → **0** and the
  neighbour tank 4,000 → **3,400**, so the electricity and the gas were charged **once per process**
  (`3 × 40,000 FE`, `3 × 200` units);
- **one ore costs one operation**: 3 clumps, the buffer at **80,000** (one 40,000 operation) and the
  tank at **3,800** (one 200-unit operation). A factory that silently ran one operation three times,
  or that charged per factory rather than per process, fails one of these two;
- **the shared buffer pays every working process**: with only 40,000 FE in a 120,000 FE buffer at
  3 × 200 FE/t, exactly **200** progress ticks happen (67 + 67 + 66), **no** operation completes and
  exactly **200** units of gas are drawn — a factory that charged 200 FE/t for the whole block would
  have finished all three;
- **the item path is the same core**: three ore become three ingots for the 30,000 FE buffer, and a
  diamond makes no progress with its 30,000 FE intact;
- **the state is the block entity's**: after `save`, quit and relaunch the drained factory still
  reads `progress 67/200` with its three ore in their three input slots.

| leg | result | evidence |
|---|---|---|
| package (default) | **`PASS` + `EXIT:0`** | `e2e-package.log` |
| unmodded game (`GAME=$CONTROL_GAME CONTROL=0`) | **`FAIL: give mekanism:energized_smelter failed` + `EXIT:1`** | `e2e-control.log` |
| fail-capable (`SELFTEST=1`) | **`FAIL: expected /mekanism info at 1,70,0 to say 'output empty x0', got … output mekanism:clump_iron x9` + `EXIT:1`** | `e2e-selftest.log` |
| differential (`NOCABLE=1`) | **`PASS` + `EXIT:0`** (the factory phases need no cable and still pass) | `e2e-nocable.log` |
| log gate | `python3 ports/tools/check-e2e-logs.py mekanism-e2e --strict` | `logs=6 ok=6 missing-exit=0 bad-exit=0` |
| regression | phases D/H/J | **148/148 crushing, 72/72 injecting, 15/15 purifying** rows still sweep |

The `SELFTEST=1` flip moved to **this** slice's assertion: the four older flips (crusher, smelter,
chamber, purification chamber) are now ordinary assertions, so the newest family is the one that
proves it can fail.

### What the harness taught this slice

1. **The first run found a real defect and the unit tests had not.** The factory drew its
   neighbour's gas while it had no energy, so `K3` read 3,797 units instead of 3,800: an unpowered
   factory sipped gas it could not use. `factory_gas_want` now takes the buffer and the operation
   and only counts the processes this tick can pay for, in the tick's own order; the regression test
   pins `energy 0 → no gas` and `one tick's energy → one process's gas`.
2. **The launcher reuses a build while the manifest is byte-identical.** After the gas fix the
   package was still 0.2.6, so `native-build` would have reused the pre-fix `native-0a875da-ec80a5edc241`;
   removing that version folder and its export made it print `Compiling mekanism (1 of 1)` again.
3. **A wandering Enderman killed the player during the survival crafting phase** on the no-cable
   leg. `arena()` now sets `difficulty peaceful` and `doMobSpawning false` alongside its
   `kill @e[type=!player]`, so the check no longer depends on what spawned while it ran.
4. **`gen_smelting.py` needs the prepared resources**: without `HORIZON_RES` it reads an absent
   `~/.local/horizon-client/26.3`, finds 0 recipes and reports the committed table as stale. Set
   `HORIZON_RES=/home/adlf/Desktop/horizon/.local/horizon-client/26.3` for the recipe-table gate.

### Gaps after slice 7

Everything in *Gaps / deviations*, *Gaps after the migration*, and *Gaps after slices 3–6* still
stands. Changed: the **basic factory tier is ported** for all five item machines. Still missing: the
advanced/elite/ultimate factory tiers (the same code with a different process count and buffer), the
Ore Washer (water as a gas), the crystals and slurries, the chemicals as items, upgrades (so
`operationsPerTick` stays 1), side configuration and the mod's own GUIs.

### `## Upstream defects fixed`

None found in this slice. The gas sip was a defect in **this port's** new code, not upstream's (the
upstream machine fills its tank from the chemical slot regardless of energy, but this port's
recorded deviation is to pull from a neighbour, and it only pulls what it is about to spend).

### Deviations this slice records

- **The factories have no GUI**: `menu: None`; the six slots are reachable by hoppers and
  `/mekanism info` reports their sum. Upstream draws a six-slot screen with three progress bars.
- **`operationsPerTick` is the baseline 1**: there is no upgrade system to make an operation take
  less than a tick; the rule and its formula are ported and tested, not exercised above the baseline.
- **The one tank is pulled from a neighbour**, not filled from a chemical slot item — the same
  deviation the injection and purification chambers record.
- **The block is the barrel template** (`facing`×`open`), not upstream's `facing`×`active`; the
  `_active` front textures are carried, unused.
- **No sorting, ejector, side configuration or security**, as on every other machine of this port.

Skills: superpowers/using-superpowers,brainstorming,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

### Changelog (0.2.6) — supersedes 0.2.5

> **0.2.6 — the basic factory family.** Five new blocks — `basic_smelting_factory`,
> `basic_enriching_factory`, `basic_crushing_factory`, `basic_injecting_factory` and
> `basic_purifying_factory` — each running the same recipe **three times side by side**
> (`FactoryTier.BASIC.processes`), with one input and one output slot per process, its own progress
> and one shared buffer given by `Factory.setMachineData`: **max(base storage / 2, base usage) × 3**,
> so **30,000 FE** for the three item factories, **240,000** for the injecting factory and
> **120,000** for the purifying one. The two gas factories share one tank of **630** units
> (`MAX_GAS` 210 × 3) and draw one tick's gas for every **working** process through
> `mekanism:chemical`. Worked in the wrong direction: three ore in a basic purifying factory become
> **nine** clumps for **3 × 40,000 FE** and **600** oxygen, while **one** ore costs one operation
> (3 clumps, 40,000 FE, 200 oxygen) and 40,000 FE buys exactly **200** progress ticks, not three
> operations. `operationsPerTick` is ported and tested (baseline 1 without upgrades). The five
> shaped recipes use the upstream `ACA/IPI/ACA` pattern around each base machine with vanilla
> stand-ins for the alloys/circuits this port does not register. Package: **220 entries, 161,073 B**,
> sha256 `6633dde7616f86fb8d8a6baad3cbaa1f842d977ae500a207000345a8a8b60e67`; `check` exit 0; `fits`
> `made for` at the pin and `fits` at `0b14f8a`; 92 tests, clippy `-D warnings` clean; in game
> `PASS` + `EXIT:0` with the factory phase and the 148/72/15-row sweeps, the unmodded game `EXIT:1`,
> `SELFTEST=1` `EXIT:1` on the factory's own assertion, `NOCABLE=1` `PASS` + `EXIT:0`.

## Slice 8 — the Chemical Washer, the port's first fluid machine (0.2.7, 2026-11-22)

### The scope authority, quoted

The gap line this slice comes from is the port's own, named by all three of its lists:

> Ore processing beyond smelting, enriching, crushing and injection (**Purification** and the Ore
> Washer — both need a second gas/fluid input — plus factories …) (`notes.md` "Gaps / deviations" 1)

> the **Ore Washer** (water as a gas) … (`FINDINGS.md` "Next slices" 1, after slice 5)

> Still missing: … the **Ore Washer** (water as a gas), the crystals and slurries … (`notes.md`
> "Gaps after slice 7")

and the 0.2.6 report's next-slice proposal: **the Chemical Washer** — `FluidChemicalToChemicalRecipe`,
a 10,000 mB water tank plus a slurry tank in and a second out, 200 FE/t, 80,000 FE.

**Chosen: the Chemical Washer** (`mekanism:washing`). It fits the **`deep` tier** as a
machines-shaped feature — one block entity with its own saved state, three tanks, an energy balance
and a capability provider *and* consumer — and it is the port's first machine whose input is a
**fluid**, which is why it is also the slice that proves "chemicals are not fluids" in the positive
direction. No entity, renderer, dimension or custom vanilla hook.

### The fluid capability at the pin: enough, without a new API

The pin's SDK already carries the whole fluid surface, so this slice adds no capability:

| piece | where it is at `0a875da` | used for |
|---|---|---|
| `ModFluidTanks` (capacities, faces, fill/drain tanks) | `crates/horizon-mod-vocab/src/item/containers.rs:224` | the washer's one 10,000 mB water tank |
| `DefaultCapabilitiesRegistrar::block_fluids` | `crates/horizon-mod-api/src/parts/default_capabilities.rs:43` | the declaration |
| `FluidResource`, `FLUIDS` | `crates/horizon-mod-vocab/src/block/fluid_capability.rs:68` | the key the harness fills through |
| the `fluids` list in the entity's saved compound | `hooks/notes.rs:1610` ("the tanks' contents live in the entity's saved compound under `fluids`") | what the tick reads and writes |

`FluidResource` is one of the two resource types the SDK shares between crates (`ItemResource` is the
other), so unlike `mekanism:chemical` (§9k) a fluid capability is answerable across packages — the
e2e's read is `(answered by the game)`, not by this port. The one gap that remains is §9l's:
`native_move_fluids` is a `helpers[]` entry a package cannot call and refuses any fluid but
water/lava engine-side; this slice does not move fluids between blocks (the machine fills its own tank
through the key and spends it), so the gap does not block it.

### What the jar says (upstream truth, re-read from `v1.21.1-10.7.19.85`, `a00109e4`)

| value | source | port |
|---|---|---|
| usage **200 FE/t** | `UsageConfig.java:67` (`chemicalWasher`, `200L`) | `WASHER_USAGE` |
| storage **80,000 FE** | `StorageConfig.java:84-85` (`chemicalWasher`, `80_000L, 1`) | `WASHER_CAPACITY` |
| 200 ticks per operation, so **40,000 FE** | `TileEntityRecipeMachine`'s `BASE_TICKS_REQUIRED` | `WASHER_OPERATION` |
| water tank **10,000 mB**, input only | `TileEntityChemicalWasher.MAX_FLUID = 10 * BUCKET_VOLUME`; `BasicFluidTank.input(MAX_FLUID, fluid -> containsRecipeAB(...))` | `WASHER_WATER`; `block_fluids` with `inputs [0]`, `outputs []` |
| two slurry tanks of **10,000**, insert-only in / extract-only out | `MAX_SLURRY = 10 * BUCKET_VOLUME`; `BasicChemicalTank.inputModern` / `.output` | `WASHER_SLURRY`; `WasherTanks` (0 = dirty in, 1 = clean out) |
| recipe type `mekanism:washing` | `TileEntityChemicalWasher.getRecipeType()` → `MekanismRecipeType.WASHING` | `runtime::washing` |
| 5 mB water + 1 dirty slurry → 1 clean slurry, **per operation** | `processing/<m>/slurry/clean.json`; `TwoInputCachedRecipe` overrides no `useResources`, so both inputs are taken in `finishProcessing` | `WashRecipe`, `process_wash_tick` |
| a mismatched recipe (no water, a clean slurry, too little) **resets**; no energy or output room **holds** | `CachedRecipeHelper.twoInputCalculateOperationsThisTick` + `InputHandler.calculateOperationsCanSupport` (`resetProgress`) | `IdleReason::{NoFluid, NoRecipe, NotEnoughInput}` reset; `{NoEnergy, NoOutputSpace}` hold |
| slurries are chemicals of the same registry, `dirty_`/`clean_` × 7 materials | `MekanismChemicals.PROCESSED_RESOURCES` → `ChemicalDeferredRegister.registerSlurry`; `PrimaryResource` | `runtime::SLURRIES` (14 ids); `known_chemical` accepts them |
| 7 `mekanism:washing` recipes | one `clean.json` per `PrimaryResource` | 7 rows, every one carried |

### The slice in the port's three layers

- **`src/runtime.rs`** — `SLURRIES` (14 ids) and `known_slurry`, with `known_chemical` now answering
  both registries; `FluidTank` and `insert_fluid` (water and nothing else — upstream's tank predicate
  is `containsRecipeAB`, and every washing row takes water); `WashRecipe`, `washing::{recipe_for,
  ROW_COUNT}` (generated by `tools/gen_washing.py`); `process_wash_tick`, `room_in_tank` and
  `washer_pull`; the `WASHER_*`/`WATER` constants; `IdleReason::NoFluid`.
- **`src/support.rs`** — the block's declaration (no container: its inputs are tanks, so upstream's
  four slots are recorded as a deviation), its 80,000 FE buffer, `block_fluids` (`washer_fluids()`),
  the `fluids`-list read/write (`read_washer_fluid`/`write_washer_fluid`, the game's own shape),
  `WasherTanks` (two chemical tanks through `mekanism:chemical`, tank 0 insert-only and tank 1
  extract-only), `WasherPart` (the tick plus `washer_draw`, which pulls the operation's dirty slurry
  from a neighbour through the key — the gas machines' recorded "no pipes" deviation), the washer's
  `/mekanism info` line, `/mekanism fluid read|insert` (through `horizon:fluids`) and
  `/mekanism chemical drain-tank` (a named tank, so the clean output can be drained).
- **Content** — `mekanism:chemical_washer` with the jar's **own 28-element model** and its seven
  textures (`models/ports`, `ports_large`, `ports_led`, `ports_large_led`, `chemical_washer`,
  `chemical_washer_elements`, `steel_casing`), the blockstate, the block declaration (3.5/16, a tool),
  loot, the shaped recipe and the lang keys.

### Red → green

The runtime rules and the glue's declarations were written as tests first and ran red on the
untouched tree (`../_shared/evidence/mekanism/slice8-unit-red.log`):

```
error[E0425]: cannot find value `WASHER` in this scope
error[E0425]: cannot find function `process_wash_tick` in this scope
error: could not compile `mekanism` (lib test) due to 147 previous errors
```

Then the constants, the slurry table, the generator's washing table, the three-tank tick and the
declarations made the crate green: **108 tests** (was 92) — 16 new (12 `runtime::washer_tests`, and the
washer's declaration, water tank, saved shape and info line in `support::tests`).

### Coverage — every family this slice ships

| family | status | proof |
|---|---|---|
| the washer block, its block entity, 80,000 FE buffer | **tested** | `A1`/`A2` (give/place/read back), `B2` (loot), `B1` (crafts), `L1` (`80000/80000 FE`) |
| its one 10,000 mB water tank, filled **through `horizon:fluids`** | **tested** | `L1`: `fluid: inserted 10000 minecraft:water … (10000/10000)`, saved `fluids[0].Amount` 10000, `holds minecraft:water 10000/10000 (answered by the game)` |
| its two slurry tanks through `mekanism:chemical` (0 dirty in, 1 clean out) | **tested** | `L1` insert `(1000/10000)`, `chemical read` 0 → nothing after the operation; `L4` `drain-tank 250 1` → `drained 1 mekanism:clean_iron (tank 0/10000, dropper 1/16000)` |
| one washing operation: 200 ticks, 40,000 FE, 5 mB water, 1 dirty in, 1 clean out | **tested** | `L1`: `0/80000 FE, progress 0/200, water 9995/10000 mB, input empty x0, output mekanism:clean_iron x1`; saved `energy` 0, `fluids[0].Amount` 9995, `input_amount` 0, `output_chemical`/`output_amount`; the neighbour tank 1,000 → 999 |
| a clean slurry in the input: no recipe, no progress, no water, no FE, nothing drawn | **tested** | `L2`: `80000/80000 FE, progress 0/200, water 1000/10000 mB, input mekanism:clean_iron x1000, output empty x0`; the neighbour still 1,000 |
| dirty slurry beside a machine with no water: no progress, no FE, nothing drawn | **tested** | `L3`: `80000/80000 FE, progress 0/200, water 0/10000 mB, input empty x0, output empty x0`; the neighbour still 1,000 |
| **all 7 carried washing rows** (water spent, dirty consumed, clean made, one operation's FE) | **tested** | `M`: `rows washed: 7 of 7` (`tools/wash_sweep.py`) |
| the slurry ids are chemicals of Mekanism's registry | **tested** | unit `the_slurry_table_is_mekanism_s_fourteen_chemicals`; `L2` inserts `mekanism:clean_iron` through the key |
| water is not a chemical / a chemical tank is not a fluid tank | **tested** | `L4`: `unknown chemical minecraft:water`; `no fluid handler at 0 72 4` |
| the washer's three tanks survive save + relaunch | **tested** | persistence: `0/80000 FE, progress 67/200, water 1000/10000 mB, input mekanism:dirty_iron x10, output empty x0` before and after |
| the washer's four container slots (bucket in, dropper out, energy) | **not ported** | its inputs are tanks; recorded as a deviation (the machine reaches them through the capabilities, and `/mekanism info`/`drain-tank` are the harness's read/write path) |
| its own GUI | **not ported** | the other machines' gap: no screens in this port |
| the crystallizer and dissolution chamber (the rest of the slurry chain) | **not ported** | their own machines (`mekanism:crystallizing`, `mekanism:dissolving`); the slurries are ids this port now knows, so they are the next consumer |
| `active` / `open` face texture | **deviation** | the jar's washer has no `active` state at all; the barrel template's unused `open` state stands in, as on every other machine |
| upgrades, side configuration, ejector, security | **not ported** | the other machines' gaps |

### The ladder (one lease per step, `CARGO_INCREMENTAL=0`, no `--target-dir`)

| Step | Command | Result |
|---|---|---|
| runtime + glue tests (RED) | `cargo test --offline` on the untouched tree | **147 errors**, the new API missing (`slice8-unit-red.log`) |
| tests | `cargo test --offline` | **108 passed**, 0 failed |
| lints | `cargo clippy --all-targets --offline -- -D warnings` | exit 0, 0 warnings (`slice8-clippy.log`) |
| format | `cargo fmt --check` (never `--all`) | clean (`slice8-clippy.log`) |
| recipe tables | the six `gen_*.py --check` (`HORIZON_RES` set) | 163 / 132 / 148 / 72 / 15 / **7** rows |
| package | `rm -f Cargo.lock && cargo horizon-mod build` | `Built ./target/horizon-mod/mekanism.hmod` (`slice8-build.log`) |
| same package twice | the same again | **`cmp` identical** (`slice8-build-second.log`, `slice8-reproducible.txt`) |
| registry check | `cargo horizon-mod check mekanism.hmod` | `mekanism 0.2.7 (native-mod, format native-1/0a875da…/e59da90…, for 26.3)`, **179,723 B, SHA-256 `38a7bca5…458a4`**, exit 0 (`slice8-check.log`) |
| fits, the pin | `cargo horizon-mod fits mekanism.hmod --build 0a875da` | `0a875da  made for`, `FIT-PIN-EXIT:0` (`slice8-fits.log`, sha printed first) |
| fits, **a different build** | `cargo horizon-mod fits mekanism.hmod --build 0b14f8a` | `0b14f8a  fits`, `FIT-OTHER-EXIT:0` (`slice8-fits.log`) — the run that proves something |
| package gate | `python3 ports/tools/verify-sdk-package.py mekanism` | **1/1** (233 entries, no packed `Cargo.lock`) |
| archive shape | `unzip -l mekanism.hmod` | 233 files, no `Cargo.lock` |

The launcher build (`launcher-game.sh build mekanism`, in a lease) printed `Compiling mekanism (1 of
1)` and produced `native-0a875da-46a111dc6bcd` (`slice8-launcher-build.log`). The stale
`native-0a875da-c5974b56f2f6` build (same 0.2.7 manifest, older code) was removed first: the
launcher reuses a build while the manifest is byte-identical, so an edit inside an unpublished
version is invisible until the old version folder and its export are gone (the slice-7 trap, hit
once more here because the pull change landed after the first 0.2.7 build).

### In-game evidence (`--offscreen`, the launcher build)

`../_shared/evidence/mekanism-e2e/e2e-package.log` → `PASS` + `EXIT:0`, quoted from phases L and M:

```
== L1: water through horizon:fluids, the tank's slurry through mekanism:chemical, one operation ==
  chemical insert 1000 mekanism:dirty_iron 0 72 0: chemical: inserted 1000 mekanism:dirty_iron into mekanism:basic_chemical_tank (1000/64000)
  info(1,72,0): mekanism:chemical_washer: 80000/80000 FE, progress 0/200, water 0/10000 mB, input empty x0, output empty x0
  chemical read 0 72 0: chemical: mekanism:basic_chemical_tank holds mekanism:dirty_iron 1000/64000 (answered by mekanism)
  fluid insert 10000 1 72 0: fluid: inserted 10000 minecraft:water into mekanism:chemical_washer (10000/10000)
  data get block 1 72 0 fluids[0].Amount: 1, 72, 0 has the following block data: 10000
  fluid read 1 72 0: fluid: mekanism:chemical_washer holds minecraft:water 10000/10000 (answered by the game)
  info(1,72,0): mekanism:chemical_washer: 0/80000 FE, progress 0/200, water 10000/10000 mB, input empty x0, output empty x0
  info(1,72,0): mekanism:chemical_washer: 0/80000 FE, progress 0/200, water 9995/10000 mB, input empty x0, output mekanism:clean_iron x1
  data get block 1 72 0 fluids[0].Amount: 1, 72, 0 has the following block data: 9995
  data get block 1 72 0 input_amount: 1, 72, 0 has the following block data: 0
  data get block 1 72 0 output_chemical: 1, 72, 0 has the following block data: "mekanism:clean_iron"
  data get block 1 72 0 output_amount: 1, 72, 0 has the following block data: 1
  data get block 1 72 0 energy: 1, 72, 0 has the following block data: 0
  chemical read 0 72 0: chemical: mekanism:basic_chemical_tank holds mekanism:dirty_iron 999/64000 (answered by mekanism)
  chemical read 1 72 0: chemical: mekanism:chemical_washer holds nothing 0/10000 (answered by mekanism)
== L2: a clean slurry in the input makes nothing, draws no water and takes nothing from the tank beside it ==
  fluid insert 1000 5 72 0: fluid: inserted 1000 minecraft:water into mekanism:chemical_washer (1000/10000)
  chemical insert 1000 mekanism:clean_iron 5 72 0: chemical: inserted 1000 mekanism:clean_iron into mekanism:chemical_washer (1000/10000)
  info(5,72,0): mekanism:chemical_washer: 80000/80000 FE, progress 0/200, water 1000/10000 mB, input mekanism:clean_iron x1000, output empty x0
  energy(5,72,0): 80000
  chemical read 4 72 0: chemical: mekanism:basic_chemical_tank holds mekanism:dirty_iron 1000/64000 (answered by mekanism)
== L3: dirty slurry beside a machine with no water spends no FE and draws nothing ==
  info(8,72,0): mekanism:chemical_washer: 80000/80000 FE, progress 0/200, water 0/10000 mB, input empty x0, output empty x0
  energy(8,72,0): 80000
  chemical read 7 72 0: chemical: mekanism:basic_chemical_tank holds mekanism:dirty_iron 1000/64000 (answered by mekanism)
== L4: water is not a chemical, a chemical tank is not a fluid tank, and the clean slurry drains ==
  chemical insert 100 minecraft:water 1 72 0: chemical: unknown chemical minecraft:water
  fluid insert 100 0 72 4: fluid: no fluid handler at 0 72 4
  chemical drain-tank 250 1 1 72 0: chemical: drained 1 mekanism:clean_iron into the gauge dropper (tank 0/10000, dropper 1/16000)
== M: every carried washing recipe in a real Chemical Washer ==
  rows from the jar's mekanism:washing data: 7
  mekanism:dirty_copper x1 + 5 mB water -> {'mekanism:clean_copper': 1} (water 495, input 0, energy 40000)
  …
rows washed: 7 of 7
sweep PASS: all 7 carried washing recipes ran in a real Chemical Washer with their declared water and
slurry, the dirty slurry consumed, the clean slurry made, and exactly one operation's water and FE spent
== persistence: save, quit and relaunch read the block entities back ==
  before save, washer:  mekanism:chemical_washer: 0/80000 FE, progress 67/200, water 1000/10000 mB, input mekanism:dirty_iron x10, output empty x0
  after relaunch, washer: mekanism:chemical_washer: 0/80000 FE, progress 67/200, water 1000/10000 mB, input mekanism:dirty_iron x10, output empty x0
```

What the numbers prove:

- **the water arrives through the game's own fluid handler**: `fluid: inserted 10000
  minecraft:water …` is a `FLUIDS` capability insert, the block entity's saved `fluids` list reads
  `Amount: 10000`, and the read-back names `(answered by the game)` — the engine's provider, not this
  port's. That is the positive half of "chemicals are not fluids"; the negative half is the same run
  (`unknown chemical minecraft:water`, `no fluid handler at 0 72 4`);
- **one operation is exactly the jar's price**: 200 ticks x 200 FE = 40,000 FE (the buffer charged
  with exactly one operation reads **0** afterwards), **5 mB** of water (10,000 → 9,995) and **one
  unit** of dirty slurry (the neighbour's 1,000 → 999, pulled through `mekanism:chemical` and spent at
  the finish) for **one unit** of clean slurry — all four read from the saved data, not from the info
  line alone;
- **the tank beside it is the chemical side**: the machine's own 10,000-unit tank is empty after the
  operation (`holds nothing 0/10000`), so the slurry it spent came through the capability;
- **water and slurry are spent at the finish, not per tick**: the mid-operation washer (persistence
  phase) holds all 1,000 mB at progress 67/200;
- **every row costs what it declares**: each of the 7 washing rows ran in a real washer with 500 mB of
  water (495 after), its one unit of dirty slurry consumed, its own clean slurry made and 40,000 FE
  spent;
- **the state is the block entity's**: after `save`, quit and relaunch the washer still reads
  `progress 67/200` with its water and its ten units of dirty slurry.

| leg | result | evidence |
|---|---|---|
| package (default) | **`PASS` + `EXIT:0`** | `e2e-package.log` |
| unmodded game (`GAME=$CONTROL_GAME CONTROL=0`) | **`FAIL: give mekanism:energized_smelter failed` + `EXIT:1`** | `e2e-control.log` |
| fail-capable (`SELFTEST=1`) | **`FAIL: expected /mekanism info at 1,72,0 to say 'output empty x0', got '… output mekanism:clean_iron x1'` + `EXIT:1`** | `e2e-selftest.log` |
| differential (`NOCABLE=1`) | **`PASS` + `EXIT:0`** (phase L needs no cable and still passes) | `e2e-nocable.log` |
| log gate | `python3 ports/tools/check-e2e-logs.py mekanism-e2e --strict` | `logs=6 ok=6 missing-exit=0 bad-exit=0` |

The `SELFTEST=1` flip moved to **this** slice's assertion (it was the basic purifying factory's
output): the newest family is the one that has to prove it can fail.

### What the harness taught this slice

1. **A machine that keeps working makes an exact FE reading impossible.** The first version charged
   the full 80,000 FE with 1,000 units in the tank; at any read the washer had done one operation and
   was 10–30 ticks into the next, so `40000/80000` could never be asserted. The phase now charges
   **exactly one operation** (40,000 FE) with the buffer's 80,000 proven separately, and the machine
   stops at 0 FE — which is also the stronger statement (the operation spends exactly 40,000).
2. **`ctl chat`'s reply is not the command's answer.** The first sweep read the feedback from the
   `ctl chat` reply and got `''`; every `/mekanism` answer has to be read from the game's
   `latest.log` (the gas and crushing sweeps already did).
3. **A `data get` value can hold a colon** (`"mekanism:clean_iron"`): splitting on the last `:` cuts
   the id in half. The sweep splits on `block data: ` instead.
4. **The idle assertion has to come before the charge** (the other machines' phases do): once the
   buffer pays, the machine works one tick per tick and no read catches it at progress 0.

### Gaps after slice 8

Everything in *Gaps / deviations*, *Gaps after the migration* and *Gaps after slices 3–7* still stands
where it is not superseded. Changed:

- the **Ore Washer is ported**, so the ore-processing chain is now smelter · enrichment · crusher ·
  injection · purification · **washer**;
- the port **publishes** the fluid side of a machine too (through the game's `horizon:fluids`), and
  its chemical id table now carries Mekanism's **14 slurries** (`runtime::SLURRIES`), so the
  crystallizer, the dissolution chamber and any slurry-consuming mod are unblocked on the ids;
- the washer has **no container** and **no GUI**: its four upstream slots (a bucket in, a dropper out,
  an energy slot) are recorded as a deviation, and `/mekanism info`, `/mekanism fluid read|insert`
  and `/mekanism chemical drain-tank` are the harness's read/write path;
- the washer **pulls** its dirty slurry from a neighbour (one operation's worth) instead of being
  filled by a pipe: the gas machines' recorded deviation, for the same reason (this port ships no
  pipes).

Still missing: the crystallizer and dissolution chamber (the slurries' other two machines), the
pigments, the advanced/elite/ultimate tiers, upgrades, side configuration, the mod's own GUIs.

### `## Upstream defects fixed`

None found in this slice. Every number is the jar's own, re-read for this machine; the two behaviours
that look odd are the artefact's and are carried as they are: the washer's block has **no `active`
state** (so the barrel template's unused `open` is the only stand-in), and both inputs are consumed
**at the finish**, not per tick (`TwoInputCachedRecipe` overrides no `useResources`) — the
mid-operation persistence phase pins the second one.

### Deviations this slice records

- **No container and no GUI**: the four upstream slots are conveniences over the same tanks; the
  tanks are the interface, reached through the two capabilities.
- **The machine pulls its slurry** from an adjacent chemical handler, one operation's worth per
  operation, and only when it could complete one — the gas machines' recorded deviation.
- **The block is the barrel template** (`facing` × `open`); upstream's washer has only `facing`, so
  the template's `open` state is never set. Its **model and seven textures are the jar's own** (the
  28-element model), unlike the other machines' plain cube — the only machine whose authentic model
  this port could carry unchanged.
- **The recipe uses vanilla stand-ins**: `IBI/CXC/ITI` with a bucket for the basic fluid tank,
  redstone for the ultimate circuit and an iron block for the steel casing, around this port's own
  Basic Chemical Tank (the precedent of the fourteen earlier recipes).
- **No upgrades, side configuration, ejector or security**, as on every other machine of this port.

Skills: superpowers/using-superpowers,brainstorming,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices,rust-port

### Changelog (0.2.7) — supersedes 0.2.6

> **0.2.7 — the Chemical Washer, the port's first fluid machine.** It runs the jar's
> `FluidChemicalToChemicalRecipe` (`mekanism:washing`): **200 FE/t × 200 ticks (40,000 FE an
> operation)**, an **80,000 FE** insert-only buffer, a **10,000 mB water tank** declared through the
> game's own **`horizon:fluids`** capability — its contents in the block entity's `fluids` list, so
> water arrives through a real fluid handler — and **two 10,000-unit slurry tanks** through
> `mekanism:chemical` (dirty in, clean out), with **5 mB of water and one unit of a dirty slurry
> turned into one unit of its clean slurry per operation**, at the operation's finish as the jar does.
> The seven `mekanism:washing` rows (copper, gold, iron, lead, osmium, tin, uranium) are all carried,
> the port's chemical registry gains Mekanism's **14 slurries** (`dirty_*`/`clean_*`), and the block
> ships the jar's own 28-element model and seven textures. Worked in the wrong direction in game:
> water through the fluid key lands in the saved data and is spent 5 mB an operation, dirty slurry
> arrives through the chemical key (1,000 → 999 for one operation), a clean slurry makes nothing, an
> empty water tank spends no FE and draws nothing, water is refused by the chemical key, a chemical
> tank answers no fluid handler, the clean slurry drains through tank 1, and after `save`+relaunch the
> washer still holds its progress and all three tanks. Package: **233 entries, 179,723 B**, sha256
> `38a7bca520354e06932a914fbcd70adb0f2c2f12624b74598a855bcc4a7458a4`; `check` exit 0; `fits` `made
> for` at the pin and `fits` at `0b14f8a`; 108 tests, clippy `-D warnings` clean; in game `PASS` +
> `EXIT:0` with all 7 washing rows, the unmodded game `EXIT:1`, `SELFTEST=1` `EXIT:1` on the washer's
> own assertion, `NOCABLE=1` `PASS` + `EXIT:0`.

## Slice 9 — the Chemical Crystallizer (0.2.8, 2026-11-23)

### The scope authority, quoted

The gap line is the port's own, and it is the 0.2.7 report's `## Next slice`:

> the crystallizer (`mekanism:crystallizing`) — 200 units of a clean slurry into a
> `mekanism:crystal_<material>` — is the washer's consumer and needs **no new capability**: one
> chemical in, one item out, on the chemical key slice 4 published. (`notes.md` "Gaps after slice 8")

and `notes.md` "Gaps / deviations" 1 named the crystals among what was still missing
("Still missing: … the crystals and slurries …").

**Chosen: the Chemical Crystallizer** (`mekanism:crystallizing`) with the **three crystals this port
can finish** (iron, gold, copper). It is the washer's consumer — the last step of the jar's slurry
branch, clean slurry → crystal, which the enriching chamber then turns into a dust — and it needs no
new capability at all: the chemical key takes a slurry, and the product is an ordinary item in the
container's output slot. It fits the **`deep` tier** as a machines-shaped feature (one block entity,
its saved tank and buffer, one container, its energy balance in its own tick), with no entity,
renderer, dimension or custom vanilla hook.

### What the jar says (upstream truth, re-read from `v1.21.1-10.7.19.85`, `a00109e4`)

| value | source | port |
|---|---|---|
| usage **400 FE/t** | `UsageConfig.java:68` (`chemicalCrystallizer`, `400L`) | `CRYSTALLIZER_USAGE` |
| storage **160,000 FE** | `StorageConfig.java:86` (`chemicalCrystallizer`, `160_000L, 1`) | `CRYSTALLIZER_CAPACITY` |
| 200 ticks per operation, so **80,000 FE** | `TileEntityChemicalCrystallizer.BASE_TICKS_REQUIRED = 10 * SharedConstants.TICKS_PER_SECOND` (`:62`) | `CRYSTALLIZER_OPERATION` |
| one **10,000-unit** chemical tank, insert-only, and **its predicate is `containsRecipe`** | `MAX_CHEMICAL = 10 * BUCKET_VOLUME` (`:61`); `BasicChemicalTank.inputModern(MAX_CHEMICAL, this::containsRecipe, …)` (`:94`) | `CRYSTALLIZER_TANK`; `crystallizing::accepts` |
| **200 units → 1 crystal**, the slurry taken when the operation finishes | `processing/<m>/crystal/from_slurry.json` (`{"amount": 200, …}`); `OneInputCachedRecipe.crystallizing` (`:148`), whose `finishProcessing` calls `inputHandler.use` | `CrystallizeRecipe`, `process_crystal_tick` |
| a chemical with no row, an empty tank and too little slurry **reset**; no energy or no output room **hold** | `CachedRecipe`'s `NOT_ENOUGH_INPUT`/`mismatchedRecipe` vs `NOT_ENOUGH_ENERGY`/`NOT_ENOUGH_OUTPUT_SPACE` (`TRACKED_ERROR_TYPES`, `:49-54`) | `IdleReason::{NoChemicalInput, NoRecipe, NotEnoughInput}` reset; `{NoEnergy, NoOutputSpace}` hold |
| insert-only energy, one energy slot, one output slot, one chemical-container input slot | `MachineEnergyContainer.input` (`:109`); `configComponent.setupItemIOConfig(inputSlot, outputSlot, energySlot)` (`:99`) | energy through `block_energy` (insert-only faces); one output slot; **no** chemical-container or energy slot (recorded deviation) |
| block: `facing` only, **no `active` state**, hardness 3.5 / resistance 16, a tool | `blockstates/chemical_crystallizer.json` (4 variants); `MekanismBlockTypes.createMachine` | barrel template (3.5/16, `facing` × the template's unused `open`), the washer's recorded deviation |
| the jar's **composite** model (a cutout child and a translucent one) over seven textures | `models/block/chemical_crystallizer.json` (`neoforge:composite`) | flattened into one model by `tools/carry_crystallizer.py`, `render_type: cutout` (recorded deviation) |
| ten `mekanism:crystallizing` recipes | two in `recipe/crystallizing/` (lithium, brine→salt), eight in `processing/*/crystal/` (copper, gold, iron, lead, osmium, tin, uranium, plus antimatter) | `tools/gen_crystallizing.py`: **3 rows**, 7 skipped because their output item is not registered |

### The three carried crystals

Because the port registers no crystal items yet, a crystallizer row is only runnable if its **output
exists**: `tools/gen_crystallizing.py` keeps the three ore slurry rows and prints the seven it drops
(lithium dust, salt, the antimatter pellet, and `crystal_{lead,osmium,tin,uranium}` — the four
slurries the washer *can* make but whose crystals this port does not ship: gap 1 below). The three
crystals are plain items on the `minecraft:gunpowder` template (stack 64), `item/generated` models
and the jar's own textures; the crystallizer's seven textures and its model are the jar's bytes
(`tools/carry_crystallizer.py --check` re-derives all ten carried files).

### The slice in the port's three layers

- **`src/runtime.rs`** — `CrystallizeRecipe` (`chemical`, `amount`, `output`, `output_count`),
  `crystallizing::{recipe_for, accepts, slurries, slurries_that_fit, ROW_COUNT}` (the table generated
  from the jar), `process_crystal_tick` (the operation, its `Outcome`s and its energy), the
  `crystallizer_pull` rule, and the three constants. `CRYSTALLIZER_OPERATION.usage * ticks = 80,000`,
  so the buffer holds exactly two operations — a property the unit test pins and the e2e charges.
- **`src/support.rs`** — the block's declaration (hardness/resistance/tool, no container faces of its
  own beyond the one output slot), its 160,000 FE buffer, its **one-slot container** (`inputs []`,
  `outputs [0]`, so a hopper pulls the crystals), `CrystalTank(BlockSide)` answering
  `mekanism:chemical` for `mekanism:chemical_crystallizer` with upstream's *tank predicate*
  (`crystallizing::accepts`), `CrystallizerPart` (the tick: draw one operation's slurry from a
  neighbour through the key, then one operation's tick), and its `/mekanism info` line.
- **Content** — `mekanism:chemical_crystallizer` (the flattened jar model, seven textures, blockstate,
  3.5/16 + tool), the three `mekanism:crystal_{iron,gold,copper}` items with the jar's textures,
  their lang keys, the shaped recipe (vanilla stand-ins: 4 obsidian, 4 amethyst, 2 redstone, an iron
  block — the precedent of the fifteen earlier recipes), the loot table, the pickaxe tag and the
  creative tab.

### Red → green

The slice's tests were written first and ran red on the untouched tree
(`../_shared/evidence/mekanism/slice9-unit-red.log`), **67 errors**, e.g.:

```
error[E0433]: cannot find module or crate `crystallizing` in this scope
     --> src/runtime.rs:5993:20
      |
 5993 |         assert!(!crystallizing::accepts("mekanism:clean_lead"), "no crystal item");
error: could not compile `mekanism` (lib test) due to 67 previous errors
```

The **fix** this slice's first e2e forced has its own red (`slice9-fix-red.log`), on the tree with the
test and the glue call but not the rule:

```
error[E0425]: cannot find function `slurries_that_fit` in module `crystallizing`
     --> src/support.rs:1540:34
      |
 1540 |     for slurry in crystallizing::slurries_that_fit(output, limit) {
```

Then green: **124 tests** (was 108 at 0.2.7; +16 for the crystallizer's rules and this fix).

### The two defects the first 0.2.8 run found

**1. The crystallizer stopped after one operation (the port's own glue; fixed).** The first full e2e
left it at `80000/160000 FE, output crystal_iron x1` with the neighbour tank frozen at 800 and its own
tank empty — one operation, then 1,300 ticks of nothing, which is why the run's N1 failed on `x5`.
`tools/probe-crystal.sh` reproduced it in eight 100-tick reads (a tank of 1,000 beside a charged
machine), and the code showed the cause: `crystallizer_draw`'s empty-tank loop asked each slurry in
turn but used the room check as a **loop-wide** verdict — `return 0` on the first candidate whose
crystal did not match the slot. The slot held `crystal_iron`; the table's first row is
`clean_copper`, a different item, so the loop gave up before reaching `clean_iron`. A slot of one
material's crystals hid every other row.

**Fixed** by moving the rule into the pure core:
`crystallizing::slurries_that_fit(output, max_stack)` yields only the slurries whose crystal the slot
could take, and the glue iterates it. A full stack, or a slot of another item, yields nothing (so a
stalled crystallizer still siphons nothing — the slice-7 guard); a slot of `crystal_iron` yields
`clean_iron`. Pinned by
`a_slot_of_one_crystal_asks_for_that_materials_slurry_and_skips_the_rest`; proven in game by N1's
**second** operation (two crystals from one charge), which the buggy build could not produce.

**2. A harness coordinate collision (not a port defect; fixed in `tools/e2e.sh`).** N4's hopper/chest
under the crystallizer sat at `1,71,8`/`1,70,8` — directly on the purifying factory that phase K
leaves at `1,70,8` for the persistence check. The chest **replaced** that factory, so the relaunch
phase read a chest ("No block entity there.") and failed. N's column moved to `z=10`; the persistence
factory reads back unchanged.

### Coverage — every family this slice ships

Per the parity rule (AGENTS.md, 2026-11-20):

| family | status | proof |
|---|---|---|
| the crystallizer block, its block entity, its 160,000 FE buffer, its one output slot, its `/mekanism info` line | **tested** | N1 `info(1,72,10): mekanism:chemical_crystallizer: 0/160000 FE, progress 0/200, …`; `support::crystallizer_support_tests` |
| one crystallizing operation: 80,000 FE, 200 ticks, 200 units consumed at the finish, one crystal in the slot | **tested** | N2: 80,000 FE → `0/160000 FE, progress 0/200, output crystal_iron x1`, neighbour 800, machine tank 0 |
| the buffer holds exactly two operations; 1,000 units = five operations = 400,000 FE | **tested** | N1 (one charge → x2, 0 FE, neighbour 600) and N1b (two more charges → x5, neighbour 0) |
| a **dirty** slurry: no progress, no FE spent, and the machine's tank refuses it by name | **tested** | N3: `inserted 0 mekanism:dirty_iron … (0/10000)`, `160000/160000 FE, progress 0/200`, neighbour still 1000 |
| **all 3 carried crystallizing rows** (input amount, output id and count, slurry consumed) | **tested** | O: `rows crystallized: 3 of 3` (`tools/crystal_sweep.py`) |
| the three crystal items and the block: give-able, placeable, read back | **tested** | A1/A2 (the block and the three crystals are in the port's own lists) |
| the crystallizer's shaped recipe | **tested** | B1: 4 obsidian + 4 amethyst + 2 redstone + iron block → `mekanism:chemical_crystallizer`, plus the wrong-ingredient control |
| the crystallizer's loot table | **tested** | B2: each of the 15 blocks drops its own item |
| the crystals leave the output slot through a hopper | **tested** | N4: `ctl container` at the chest shows `crystal_iron` ×5, slot empty afterwards |
| progress and the tank survive a save and relaunch | **tested** | persistence: `0/160000 FE, progress 67/200, input mekanism:clean_iron x400` before and after |
| `crystal_{lead,osmium,tin,uranium}` | **not ported** | those crystal items are not registered, so `gen_crystallizing.py` drops their four rows (the washer can make the slurries — gap 1) |
| `mekanism:dust_lithium`, `mekanism:salt`, `mekanism:pellet_antimatter` | **not ported** | their output items are not registered; the three rows are dropped and printed |
| the `active` front texture, the composite (translucent) model, the chemical-container and energy slots, the GUI | **not ported** | recorded deviations below |

### The ladder (one lease per step, `CARGO_INCREMENTAL=0`, no `--target-dir`)

| Step | Command | Result |
|---|---|---|
| runtime + glue rules, RED first | `cargo test --offline` on the untouched tree | **67 errors** (`slice9-unit-red.log`) |
| the fix, RED first | the same with the test and the call, not the rule | **`E0425: … slurries_that_fit`** (`slice9-fix-red.log`) |
| tests | `cargo test --offline` | **124 passed**, 0 failed (`sdk-test.log`) |
| lints | `cargo clippy --all-targets --offline -- -D warnings` | exit 0, 0 warnings (`sdk-clippy.log`) |
| format | `cargo fmt --check` (never `--all`) | clean (`sdk-clippy.log`) |
| recipe tables | the seven `gen_*.py --check`, `carry_crystallizer.py --check` (`HORIZON_RES` set) | 163 / 132 / 148 / 72 / 15 / 7 / **3** rows; 10 carried files match the jar (`slice9-recipe-tables.log`) |
| package, twice | `rm -f Cargo.lock && cargo horizon-mod build` | **193,757 B**, `cmp` identical, sha256 `ff719b85…e8945` (`slice9-build.log`, `slice9-build-second.log`, `slice9-reproducible.txt`) |
| registry check | `cargo horizon-mod check mekanism.hmod` | exit 0, `mekanism 0.2.8 (native-mod, format native-1/0a875da…/e59da90…, for 26.3)`, 250 entries (`slice9-check.log`) |
| fits, the pin | `cargo horizon-mod fits mekanism.hmod --build 0a875da` | `0a875da  made for`, exit 0 (`slice9-fits.log`) |
| fits, a different build | `cargo horizon-mod fits mekanism.hmod --build 0b14f8a` | `0b14f8a  fits`, exit 0 — the run that proves something (`slice9-fits.log`) |
| archive | `unzip -l mekanism.hmod` | 250 entries, no `Cargo.lock` (`slice9-entries.txt`) |
| package gate | `python3 ports/tools/verify-sdk-package.py mekanism` | **1/1** (250 entries, no packed `Cargo.lock`) |
| unmodded game | `GAME=$CONTROL_GAME CONTROL=0 tools/e2e.sh` | **`FAIL: give mekanism:energized_smelter failed` + `EXIT:1`** (`e2e-control.log`) |
| fail-capable | `SELFTEST=1 tools/e2e.sh` | **`FAIL: expected /mekanism info at 1,72,10 to say 'output empty x0', got '… output mekanism:crystal_iron x2'` + `EXIT:1`** (`e2e-selftest.log`) |
| differential | `NOCABLE=1 tools/e2e.sh` | **`PASS` + `EXIT:0`** (`e2e-nocable.log`) |
| in game | `build-slot.sh run --step e2e -- bash tools/e2e.sh` on the launcher build | **`PASS` + `EXIT:0`** (`e2e-package.log`) |
| log gate | `python3 ports/tools/check-e2e-logs.py mekanism-e2e --strict` | `logs=6 ok=6 missing-exit=0 bad-exit=0` |
| launcher build | `launcher-game.sh build mekanism` (in a lease, the stale `native-*` removed first) | `Compiling mekanism (1 of 1)`, `native-0a875da-8581709df4b9` (`slice9-launcher-build.log`) |

### In-game evidence (`--offscreen`, the launcher build)

`../_shared/evidence/mekanism-e2e/e2e-package.log`, quoted from this slice's phases:

```
== N1: two operations, the buffer's whole 160,000 FE, from 1,000 units ==
  chemical insert 1000 mekanism:clean_iron 0 72 10: chemical: inserted 1000 mekanism:clean_iron into mekanism:basic_chemical_tank (1000/64000)
  info(1,72,10): mekanism:chemical_crystallizer: 0/160000 FE, progress 0/200, input empty x0, output mekanism:crystal_iron x2
  energy(1,72,10): 0
  chemical read 0 72 10: chemical: mekanism:basic_chemical_tank holds mekanism:clean_iron 600/64000 (answered by mekanism)
  chemical read 1 72 10: chemical: mekanism:chemical_crystallizer holds nothing 0/10000 (answered by mekanism)
== N1b: three more operations, three more charges, five crystals from 1,000 units ==
  info(1,72,10): mekanism:chemical_crystallizer: 0/160000 FE, progress 0/200, input empty x0, output mekanism:crystal_iron x5
  energy(1,72,10): 0
  data get block 1 72 10 energy: 1, 72, 10 has the following block data: 0
  chemical read 0 72 10: chemical: mekanism:basic_chemical_tank holds nothing 0/64000 (answered by mekanism)
  chemical read 1 72 10: chemical: mekanism:chemical_crystallizer holds nothing 0/10000 (answered by mekanism)
== N2: one operation costs 80,000 FE and 200 units, and makes one crystal ==
  info(5,72,8): mekanism:chemical_crystallizer: 0/160000 FE, progress 0/200, input empty x0, output mekanism:crystal_iron x1
  energy(5,72,8): 0
  chemical read 4 72 8: chemical: mekanism:basic_chemical_tank holds mekanism:clean_iron 800/64000 (answered by mekanism)
  chemical read 5 72 8: chemical: mekanism:chemical_crystallizer holds nothing 0/10000 (answered by mekanism)
== N3: a dirty slurry makes no progress, spends no FE, and the tank refuses it by name ==
  chemical insert 100 mekanism:dirty_iron 1 72 12: chemical: inserted 0 mekanism:dirty_iron into mekanism:chemical_crystallizer (0/10000)
  info(1,72,12): mekanism:chemical_crystallizer: 160000/160000 FE, progress 0/200, input empty x0, output empty x0
  energy(1,72,12): 160000
  chemical read 0 72 12: chemical: mekanism:basic_chemical_tank holds mekanism:dirty_iron 1000/64000 (answered by mekanism)
== N4: a hopper under the output slot pulls the crystals into a chest ==
  ctl container 1 70 10: {"slots":[{"count":5,"item":"mekanism:crystal_iron"},null,…]}
  info(1,72,10): mekanism:chemical_crystallizer: 0/160000 FE, progress 0/200, input empty x0, output empty x0
== O: every carried crystallizing recipe in a real Chemical Crystallizer ==
  rows from the jar's mekanism:crystallizing data: 3
  mekanism:clean_copper x200 -> mekanism:crystal_copper x1 (tank 0, energy 80000)
  mekanism:clean_gold x200 -> mekanism:crystal_gold x1 (tank 0, energy 80000)
  mekanism:clean_iron x200 -> mekanism:crystal_iron x1 (tank 0, energy 80000)
rows crystallized: 3 of 3
  before save, crystallizer: mekanism:chemical_crystallizer: 0/160000 FE, progress 67/200, input mekanism:clean_iron x400, output empty x0
  after relaunch, crystallizer: mekanism:chemical_crystallizer: 0/160000 FE, progress 67/200, input mekanism:clean_iron x400, output empty x0
PASS: … the crystallizer turns 200 units of a clean slurry into one crystal for 80,000 FE and five
operations into five crystals, refusing a dirty slurry at its tank while a dirty slurry in a
neighbour tank spends nothing …
EXIT:0
```

What the numbers prove:

- one charge of 160,000 FE bought **exactly two** crystals and left the buffer at **0**, so the
  operation costs 80,000 FE (200 ticks × 400) and the buffer holds exactly two of them;
- the neighbour tank went 1,000 → **600** for those two operations (200 units each) and to **0** after
  five, so the machine spends exactly the row's amount per operation, and the machine's own tank reads
  0 (the slurry is spent at the finish);
- **two more charges** (160,000 + 80,000 = 400,000 FE in all) finished the five operations, which is
  the second operation the stall bug lost and the rest of the chain;
- one charge of 80,000 FE alone made **one** crystal and left the neighbour at 800, which pins the
  per-operation cost in the other direction;
- a dirty slurry beside it left `160000/160000 FE, progress 0/200` untouched and the neighbour at
  1,000, and the machine's own tank answered `inserted 0 … (0/10000)`: upstream's `containsRecipe`
  predicate refuses it **by name**, and nothing is siphoned;
- all **3** carried rows crystallized their declared crystal from their declared slurry amount;
- the hopper took the five crystals into the chest below and the output slot was empty afterwards;
- the crystallizer's progress and its 400 units of clean slurry survived `save`, quit and relaunch.

The rest of the leg is unchanged and still passes: the content/recipe/loot phases (now 15 blocks, 16
shaped recipes), the crusher and crushing sweep (148), the cable→cube→chamber→smelter chain, the
chemical capability, the injection/purifying/washing machines and sweeps (72/15/7), the factories
(slice 7) and the save/relaunch of every machine type.

### What the harness taught this slice

- **`setblock <air>` in a chunk the player has left answers `Could not set the block`** and leaves the
  block in place: the persistence phase's "cut the cable" silently did nothing on the first run. It
  now teleports the player back, clears the row and **prints what is there** (`cleared for the stall:
  1,64,0 minecraft:air, 2,64,0 minecraft:air`), so a failed clear is visible in the transcript rather
  than assumed.
- **A new phase's blocks must not land on an earlier phase's fixture.** The hopper chain that drains
  the crystallizer overwrote the purifying factory the persistence check reads (defect 2 above); the
  arena has rows at `y=70` (factories), `y=72` (the chemical machines), so the crystallizer's column
  moved to `z=10`.
- A `ctl wait N` is N **game ticks** (the replies count them), which is why a 200-tick operation is
  waited out with `ctl wait 430` rather than a wall-clock sleep; the log's tick numbers make a run's
  arithmetic checkable after the fact.

### Gaps after slice 9

1. **Four slurries have no crystal**: the washer makes `clean_{lead,osmium,tin,uranium}` and this port
   registers no `crystal_*` for them, so `gen_crystallizing.py` drops their four rows. Adding the four
   items + textures completes the washer→crystallizer→enricher chain for every row (a one-slice job).
2. **No chemical-container or energy slot**: upstream's `inputSlot` (a tank item's chemical) and
   `energySlot` are not carried; the tank is filled through `mekanism:chemical` and the buffer through
   `block_energy`, as every other machine of this port.
3. **The models**: the crystallizer's jar model is a `neoforge:composite` (a cutout child and a
   translucent one) and is flattened into one `cutout` model, so its glass draws cutout.
4. **No `active` state**: the jar's crystallizer has `facing` only, so the barrel template's unused
   `open` state is the only stand-in (the washer's recorded deviation, not a loss here).
5. **No GUI, upgrades, side configuration, ejector or security**, as on every other machine.
6. **Recipes use vanilla stand-ins** (obsidian/amethyst/redstone/iron block), the precedent of the
   fifteen earlier ones: the real ingredients (steel casing, ultimate circuit, enriched alloy) are not
   registered.
7. Everything else in *Gaps / deviations* and *Gaps after slice 8* still stands.

### `## Upstream defects fixed`

None found in this slice. The stall was this port's own glue (defect 1 above), and the jar's rows,
numbers and tank predicate are consistent with what it ships.

### Deviations this slice records

- **No input slot**: upstream's `ChemicalInventorySlot` takes a chemical container item; the port has
  the tank and the key instead (gap 2).
- **The draw-from-a-neighbour rule** is the gas machines' recorded deviation: the port ships no pipes,
  so the machine takes the operation's slurry from an adjacent handler — only when it could finish
  that operation (its crystal fits), which is the guard the stall fix tightened.
- **The crystals are plain items** on the gunpowder template with the jar's textures (no custom item
  behaviour, no `mekanism:crystal` component).
- **The four missing crystals and the seven dropped rows** are gap 1 above.

Skills: superpowers/using-superpowers,brainstorming,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices,rust-port

### Changelog (0.2.8) — supersedes 0.2.7

> **0.2.8 — the Chemical Crystallizer, the washer's consumer.** It runs the jar's
> `mekanism:crystallizing` table over the three crystals this port registers: **400 FE/t × 200 ticks
> (80,000 FE an operation)**, a **160,000 FE** insert-only buffer (exactly two operations), one
> **10,000-unit** slurry tank whose predicate is upstream's `containsRecipe` (a clean slurry with a row
> and nothing else — a dirty slurry is refused by name), and one output slot a hopper can pull from,
> turning **200 units of a clean slurry into one `mekanism:crystal_<material>`** at the operation's
> finish. The three crystals (iron, gold, copper) are carried with the jar's textures, and the block
> ships the jar's model (flattened from its composite) and seven textures. Worked in game: one charge
> of 160,000 FE makes exactly **two** crystals and drains the neighbour by 400 units; 400,000 FE in
> three charges makes **five** from 1,000 units with the tank at 0; one 80,000 charge makes **one**
> for 200 units; a dirty slurry makes no progress, spends no FE and is refused by the machine's tank;
> all 3 rows run in a real crystallizer; a hopper empties the output slot; and the progress and the
> tank survive `save`+relaunch. The first run of this version caught and fixed a real stall: the
> empty-tank draw loop gave up on the whole table when the output slot held a *different* crystal, so
> the machine ran one operation and then nothing — the rule is now
> `crystallizing::slurries_that_fit`. Package: **250 entries, 193,757 B**, sha256
> `ff719b859f3cc0ca810a86b4d01fa60f23cc00c66a9d37a0eeec24da3ade8945`; `check` exit 0; `fits` `made
> for` at the pin and `fits` at `0b14f8a`; 124 tests, clippy `-D warnings` clean; in game `PASS` +
> `EXIT:0`; the unmodded game `EXIT:1`, `SELFTEST=1` `EXIT:1` on the crystallizer's own assertion,
> `NOCABLE=1` `PASS` + `EXIT:0`.

## Slice 10 — the four missing crystals (0.2.9, 2026-11-23)

### The scope authority, quoted

The gap line is this port's own, "Gaps after slice 9" item 1 (and the slice-9 coverage row for the
four items):

> **Four slurries have no crystal**: the washer makes `clean_{lead,osmium,tin,uranium}` and this port
> registers no `crystal_*` for them, so `gen_crystallizing.py` drops their four rows. Adding the four
> items + textures completes the washer→crystallizer chain for every row (a one-slice job).

**Chosen: the four crystals** (`mekanism:crystal_{lead,osmium,tin,uranium}`). It is not a new
family — it is the slice-9 crystallizer at four more rows — so it needs **no new capability, hook,
block or menu**: four item declarations, the jar's four item models and textures, and the
regenerated table. It sits on the `deep` row exactly as slice 9 did (the machines-shaped feature is
already shipped; this slice completes its data so no washer row dead-ends).

### What the jar says (re-read from `v1.21.1-10.7.19.85`, `a00109e4`)

| value | source | port |
|---|---|---|
| four more rows, `200` units → `1` crystal, `clean_<m>` → `crystal_<m>` for lead, osmium, tin, uranium | `data/mekanism/recipe/processing/{lead,osmium,tin,uranium}/crystal/from_slurry.json` | the regenerated `crystallizing::TABLE` (7 rows) |
| the four items' art | `assets/mekanism/{textures/item,models/item}/crystal_{lead,osmium,tin,uranium}.*` | `tools/carry_crystallizer.py` (now 18 carried files) |
| the four names | `item.mekanism.crystal_{lead,osmium,tin,uranium}` in the jar's `en_us.json` | `assets/mekanism/lang/en_us.json` |
| the stack size | the same `minecraft:gunpowder` template as iron/gold/copper (64) | `data/mekanism/horizon/item/crystal_<m>.json` |

`gen_crystallizing.py` now reports **10 source recipes, 7 rows, 3 skipped**: the rows it still leaves
out are `lithium` → `dust_lithium`, `brine` → `salt` and `antimatter` → `pellet_antimatter`, whose
output items this port does not register (gap 2 below).

### The family in the port's three layers

- **`src/runtime.rs`** — no new rule. The generated `crystallizing::TABLE` grows 3 → 7 rows, so
  `ROW_COUNT`, `recipe_for`, `accepts`, `slurries` and `slurries_that_fit` all read the new rows;
  the tests pin the four new materials, the table's order and the stall rule at a **late** row.
- **`src/support.rs`** — unchanged: the crystallizer's tick, tank, draw loop, info line and
  container are generic over the table, which is why the four rows work through the shipped glue.
- **Content** — four `data/mekanism/horizon/item/crystal_<material>.json`, four carried item models
  and textures, four lang keys and four creative-tab entries.

### Red → green

The tests were written first and ran red on the untouched table
(`../_shared/evidence/mekanism/slice10-unit-red.log`), **121 passed, 4 failed**, e.g.:

```
---- runtime::crystallizer_tests::every_crystallizing_row_is_the_jar_s stdout ----
thread 'runtime::crystallizer_tests::every_crystallizing_row_is_the_jar_s' panicked at src/runtime.rs:5911:9:
assertion `left == right` failed: the seven slurries the washer makes, each with its crystal
  left: 3
 right: 7

---- runtime::crystallizer_tests::the_four_new_crystals_complete_every_slurry_the_washer_makes stdout ----
thread 'runtime::crystallizer_tests::the_four_new_crystals_complete_every_slurry_the_washer_makes' (90632) panicked at src/runtime.rs:5956:36:
no row for mekanism:clean_lead: the washer can make it

test result: FAILED. 121 passed; 4 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.01s
```

Then green: **125 tests** (was 124; +1 rule test, and three existing tests extended).

### Coverage — every family this slice ships

Per the parity rule (AGENTS.md, 2026-11-20):

| family | status | proof |
|---|---|---|
| `mekanism:crystal_{lead,osmium,tin,uranium}` as items: give-able, in the creative tab, named | **tested** | A1 now gives **20** items (`… twenty items …` in the PASS line) |
| the four new crystallizing rows: input amount, output id and count, slurry consumed, one operation's FE | **tested** | O: `rows crystallized: 7 of 7` (`tools/crystal_sweep.py`), each row `(tank 0, energy 80000)` |
| a lead tank's 1,000 units beside one charge: exactly two `crystal_lead`, neighbour 600, machine tank empty | **tested** | N0: `0/160000 FE, progress 0/200, input empty x0, output mekanism:crystal_lead x2`, `energy 0`, `holds mekanism:clean_lead 600/64000 (answered by mekanism)`, `holds nothing 0/10000` |
| the stall rule at a late row (`crystal_lead` must ask for `clean_lead`, not the earlier rows) | **tested** | `a_slot_of_one_crystal_asks_for_that_materials_slurry_and_skips_the_rest` (unit) + N0 running **two** operations |
| `mekanism:dust_lithium`, `mekanism:salt`, `mekanism:pellet_antimatter` | **not ported** | their output items are not registered; the tool prints the three drops |
| the enricher leg for these four materials (`crystal_<m>` → `shard_<m>`, `dust_<m>`) | **not ported** | `mekanism:shard_{lead,osmium,tin,uranium}` and `dust_{lead,osmium,tin,uranium}` are not registered, so `gen_enriching.py` keeps dropping those rows (gap 2) |
| everything slice 9 proved (blocks, recipes, loot, sweeps, factories, persistence) | **still green** | the same package leg: `PASS` + `EXIT:0`, 7/7 crystallizing rows, all six e2e logs green |

### The ladder (one lease per step, `CARGO_INCREMENTAL=0`, no `--target-dir`)

| Step | Command | Result |
|---|---|---|
| the four rows + the late-row stall case, RED first | `cargo test --offline` on the untouched table | **121 passed, 4 failed** (`slice10-unit-red.log`) |
| tests | `cargo test --offline` | **125 passed**, 0 failed (`slice10-test.log`, `sdk-test.log`) |
| lints | `cargo clippy --all-targets --offline -- -D warnings` | exit 0, 0 warnings (`slice10-clippy.log`) |
| format | `cargo fmt --check` (never `--all`) | clean (`slice10-clippy.log`) |
| recipe tables | the seven `gen_*.py --check` + `carry_crystallizer.py --check` (`HORIZON_RES` set) | 163 / 132 / 148 / 72 / 15 / 7 / **7** rows; **18** carried files match the jar (`slice10-recipe-tables.log`) |
| package, twice | `rm -f Cargo.lock && cargo horizon-mod build` | **197,883 B**, `cmp` identical, sha256 `3f72a2ac…08a025` (`slice10-build.log`, `slice10-build-second.log`, `slice10-reproducible.txt`) |
| registry check | `cargo horizon-mod check mekanism.hmod` | exit 0, `mekanism 0.2.9 (native-mod, format native-1/0a875da…/e59da90…, for 26.3)`, 262 entries (`slice10-check.log`) |
| fits, the pin | `cargo horizon-mod fits mekanism.hmod --build 0a875da` | `0a875da  made for`, exit 0 (`slice10-fits.log`, sha printed beside it) |
| fits, a different build | `cargo horizon-mod fits mekanism.hmod --build 0b14f8a` | `0b14f8a  fits`, exit 0 — the run that proves something (`slice10-fits.log`) |
| archive | `unzip -l mekanism.hmod` | 262 entries, no `Cargo.lock` (`slice10-entries.txt`) |
| package gate | `python3 ports/tools/verify-sdk-package.py mekanism` | **1/1** (262 entries, no packed `Cargo.lock`) |
| launcher build | `launcher-game.sh build mekanism` (in a lease, after removing every `native-*` tag that carried this mod) | `Compiling mekanism (1 of 1)`, `native-0a875da-40fc7fa7ae4b` (`slice10-launcher-build.log`) |
| in game | `build-slot.sh run --step e2e -- bash tools/e2e.sh` on the launcher build | **`PASS` + `EXIT:0`** (`../_shared/evidence/mekanism-e2e/e2e-package.log`) |
| unmodded game | `GAME=$CONTROL_GAME CONTROL=0 tools/e2e.sh` | **`FAIL: give mekanism:energized_smelter failed` + `EXIT:1`** (`e2e-control.log`) |
| fail-capable | `SELFTEST=1 tools/e2e.sh` | **`FAIL: expected /mekanism info at 1,72,14 to say 'output empty x0', got '… output mekanism:crystal_lead x2'` + `EXIT:1`** (`e2e-selftest.log`) |
| differential | `NOCABLE=1 tools/e2e.sh` | **`PASS` + `EXIT:0`** (`e2e-nocable.log`) |
| log gate | `python3 ports/tools/check-e2e-logs.py mekanism-e2e --strict` | `logs=6 ok=6 missing-exit=0 bad-exit=0` |

### In-game evidence (`--offscreen`, the launcher build)

`../_shared/evidence/mekanism-e2e/e2e-package.log`, this slice's phases:

```
== N0: slice 10's four crystals — 1,000 units of clean_lead, one charge, two crystal_lead ==
  chemical insert 1000 mekanism:clean_lead 0 72 14: chemical: inserted 1000 mekanism:clean_lead into mekanism:basic_chemical_tank (1000/64000)
  info(1,72,14): mekanism:chemical_crystallizer: 0/160000 FE, progress 0/200, input empty x0, output mekanism:crystal_lead x2
  energy(1,72,14): 0
  chemical read 0 72 14: chemical: mekanism:basic_chemical_tank holds mekanism:clean_lead 600/64000 (answered by mekanism)
  chemical read 1 72 14: chemical: mekanism:chemical_crystallizer holds nothing 0/10000 (answered by mekanism)
…
  mekanism:clean_copper x200 -> mekanism:crystal_copper x1 (tank 0, energy 80000)
  mekanism:clean_gold x200 -> mekanism:crystal_gold x1 (tank 0, energy 80000)
  mekanism:clean_iron x200 -> mekanism:crystal_iron x1 (tank 0, energy 80000)
  mekanism:clean_lead x200 -> mekanism:crystal_lead x1 (tank 0, energy 80000)
  mekanism:clean_osmium x200 -> mekanism:crystal_osmium x1 (tank 0, energy 80000)
  mekanism:clean_tin x200 -> mekanism:crystal_tin x1 (tank 0, energy 80000)
  mekanism:clean_uranium x200 -> mekanism:crystal_uranium x1 (tank 0, energy 80000)
rows crystallized: 7 of 7
… PASS: … EXIT:0
```

What the numbers prove:

- the lead tank went 1,000 → **600** and two `crystal_lead` appeared for one 160,000 FE charge, so
  the new row costs one operation's 80,000 FE and 200 units exactly as iron/gold/copper do, and the
  buffer still holds exactly two operations;
- the machine's own tank reads empty, so the drawn 200 units are spent at the operation's finish;
- every one of the **seven** carried rows ran in a real crystallizer and left `tank 0, energy 80000`
  — no washer recipe dead-ends any more;
- the selftest flips **this** assertion (it expects `output empty x0` at 1,72,14 and gets
  `crystal_lead x2`), so the newest family's check is the one proven able to fail;
- the older legs are unchanged: the control game cannot give the blocks (`EXIT:1`), the differential
  without the cable still passes, and every machine's FE/progress/tank survives save + relaunch.

All **four** legs of this slice were run on the final launcher build
`native-0a875da-40fc7fa7ae4b`, whose exported `horizon-native-mods/mekanism/` is `cmp`-identical to
this tree (README, `src/runtime.rs`, `horizon-mod.toml`, the four item files, the lang file), so the
`PASS`/`EXIT` verdicts belong to the package recorded below and not to an earlier build.

### What the harness taught this slice

- **`native-*` tags in the launcher's versions folder carry this mod even when another job built
  it.** The folder held a stale 0.2.8 tag, and while this slice ran, concurrent jobs' builds (the
  shared `e2e` instance compiles every installed mod) produced **three** further 0.2.9 tags carrying
  this working tree. `built_tag` accepts any tag whose packaged manifest matches the port, so the e2e
  could have run a binary nobody had watched compile. All mekanism-carrying tags were removed before
  the final build, and the log's `Compiling mekanism (1 of 1)` plus `cmp` on the exported
  `horizon-native-mods/mekanism/` (README, `src/runtime.rs`, `horizon-mod.toml`, the four item files,
  the lang file — all identical to the tree) are the proof the four legs ran this slice's tree.
- **A phase that adds no block still needs a free column.** N0 starts a tank at `0,72,14` and a
  crystallizer at `1,72,14`; `z=10` already held slice 9's tank/crystallizer/hopper/chest chain and
  `z=12` the dirty-slurry control, so the new pair took the next free row rather than reusing one.
- The e2e is run from the **port** directory: the slot runner runs the command in the caller's cwd,
  and `bash tools/e2e.sh` from the campaign root is `EXIT:127`.

### Gaps after slice 10

1. The **enricher leg** for the seven crystals: the jar's `crystal_<m>` → `shard_<m>` and `dust_<m>`
   rows are still dropped because `mekanism:shard_{lead,osmium,tin,uranium}` and
   `mekanism:dust_{lead,osmium,tin,uranium}` are not registered (for iron/gold/copper the shards
   are, and the tool drops those three rows for the same reason). Registering the four shards and
   four dusts would close the chain into the smelter.
2. `mekanism:dust_lithium`, `mekanism:salt`, `mekanism:pellet_antimatter`: their output items are
   not registered, so the jar's three non-slurry crystallizing rows stay dropped.
3. The chemical-container and energy slots, the composite model, the `active` state and the GUI are
   slice 9's recorded deviations and still stand.
4. Everything else in *Gaps / deviations*, *Gaps after slice 8* and *Gaps after slice 9* still
   stands.

### `## Upstream defects fixed`

None found in this slice: the jar's four rows are consistent with its own items, textures and lang
keys, and the port's table regeneration reproduces them exactly.

### Deviations this slice records

- The four crystals are **plain items** on the gunpowder template with the jar's own textures — no
  custom item behaviour and no `mekanism:crystal` component, exactly as iron/gold/copper.
- The creative tab carries the four beside the existing three, in material order.

Skills: superpowers/using-superpowers,brainstorming,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices,rust-port

### Changelog (0.2.9) — supersedes 0.2.8

> **0.2.9 — the four missing crystals.** The Chemical Crystallizer now runs **every** row the washer
> can feed it: `mekanism:crystal_{lead,osmium,tin,uranium}` join iron, gold and copper, so all
> **seven** `mekanism:crystallizing` slurries crystallize — 200 units of a clean slurry into one
> crystal for 80,000 FE — and no washer recipe dead-ends. The four items are the jar's own textures
> and models, named in lang and listed in the creative tab. Worked in game: a tank of 1,000
> `mekanism:clean_lead` beside a crystallizer charged with 160,000 FE yields exactly **two**
> `crystal_lead` with the neighbour at **600** and the buffer at 0; the sweep runs **7 of 7** rows
> and every one leaves `tank 0, energy 80000`; `SELFTEST=1` fails on the lead phase's own assertion
> (`output empty x0` vs `crystal_lead x2`); the unmodded game still cannot give the blocks and the
> no-cable differential still passes; every earlier leg is unchanged. Package: **262 entries,
> 197,883 B**, sha256 `3f72a2acaeed253f580e975d3fb6a7cc376bca57732c535b6e5e470e1b08a025`; `check`
> exit 0; `fits` `made for` at the pin and `fits` at `0b14f8a`; 125 tests, clippy `-D warnings`
> clean; in game `PASS` + `EXIT:0`, control `EXIT:1`, selftest `EXIT:1`, nocable `PASS` + `EXIT:0`,
> log gate 6/6.

## Slice 11 — the crystal → shard injection leg (0.2.10, 2026-11-23)

### The scope authority, quoted

The gap is this port's own, "Gaps after slice 10" item 1 (and the slice-10 coverage row for the
four shards):

> **The enricher leg** for the seven crystals: the jar's `crystal_<m>` → `shard_<m>` and
> `dust_<m>` rows are still dropped because `mekanism:shard_{lead,osmium,tin,uranium}` and
> `mekanism:dust_{lead,osmium,tin,uranium}` are not registered (for iron/gold/copper the shards
> are, and the tool drops those three rows for the same reason). Registering the four shards and
> four dusts would close the chain into the smelter.

**Chosen: the seven `crystal_<material>` → `shard_<material>` rows** of the Chemical Injection
Chamber. It is not a new family — it is the shipped gas machine on seven more rows — so it needs no
new capability, hook, block, menu or state: `tools/gen_injecting.py` gains the `c:crystals/*`
expansion, four shard items are declared with the jar's own art, and the generated table grows
**72 → 79 rows**. It remains a machines-shaped feature on the ledger's `deep` row, as every slice
since 1 has been.

**The optional half was not taken.** The brief allowed the four `dirty_dust_*` + four `dust_*` items
"if room remains … to close the crushing → enriching → smelting leg". Measuring the jar, it does not
close that leg: the crushing step into a dirty dust needs `mekanism:clump_{lead,osmium,tin,uranium}`
(not registered, so `gen_crushing.py` still drops those rows), and the smelting step needs
`mekanism:ingot_{lead,osmium,tin,uranium}` (the jar's `processing/<m>/ingot/from_dust_smelting.json`
outputs those four ids, which this port has no item for), so eight more items would add four
enriching rows that dead-end in both directions. The port also has no enriching sweep to prove a row
in game, and the parity rule forbids carrying a recipe that is never crafted. They stay a gap, and
this slice says so rather than adding dead data.

### What the jar says (re-read from `v1.21.1-10.7.19.85`, `a00109e4`)

| value | source | port |
|---|---|---|
| seven rows, `1` crystal + `1` unit of hydrogen chloride **per tick**, `200` ticks an operation, output `1` shard | `data/mekanism/recipe/processing/{copper,gold,iron,lead,osmium,tin,uranium}/shard/from_crystal.json` (`type: mekanism:injecting`, `per_tick_usage: true`) | `injecting::TABLE`, rows 1–7 of the regenerated table |
| the input is a **tag**, `c:crystals/<material>`, not an item id | the same files | `ITEM_TAGS["c:crystals/<m>"] = ["mekanism:crystal_<m>"]`: this port's crystal is the only member the game has, exactly as the previous tag expansions name the only 26.3 members |
| the four new items' art | `assets/mekanism/{textures/item,models/item}/shard_{lead,osmium,tin,uranium}.*` | `tools/carry_shards.py` (14 files: the four new pairs, re-deriving iron/gold/copper to prove the earlier carry was faithful) |
| the four names | `item.mekanism.shard_{lead,osmium,tin,uranium}` in the jar's `en_us.json` | `assets/mekanism/lang/en_us.json` |
| the stack size | the same `minecraft:gunpowder` template as every other item | `data/mekanism/horizon/item/shard_<m>.json` |

`gen_injecting.py` now reports **91 source recipes, 79 rows, 15 skipped** (was 72/22): the 15 are the
two tags with no 26.3 member (`c:bricks/normal`, `c:gunpowders`), the twelve lead/osmium/tin/uranium
ore, raw-ore and raw-block rows (26.3 has no such ore) and the plutonium pellet row. Every one of the
22 rows the old tool dropped for a *crystal* is now carried.

### The slice in the port's three layers

- **`src/runtime.rs`** — no new rule: the gas machine is already generic over the table
  (`process_gas_tick`, `gas_pull`, `recipe_for`). The generated `injecting::TABLE` grows 72 → 79, so
  `ROW_COUNT` reads 79 and the machine serves the seven rows through the shipped glue. One new test
  states the family rule: **every crystal the crystallizer makes injects into that material's shard**
  — input 1, hydrogen chloride only, 1 unit a tick, output 1 — and the test asserts the crystal list
  is exactly `crystallizing::ROW_COUNT` long, so a future crystal cannot be added without its leg.
- **`src/support.rs`** — unchanged. The chamber's tick, tank, draw loop, info line and container are
  generic over the table, which is why the seven rows work without a line of glue.
- **Content** — four `data/mekanism/horizon/item/shard_<material>.json`, four carried item models
  and textures (plus the three existing ones re-derived), four lang keys, four creative-tab entries.

### Red → green

The tests were written first and ran red on the untouched table
(`../_shared/evidence/mekanism/slice11-unit-red.log`), **124 passed, 2 failed**:

```
---- runtime::injection_tests::every_crystal_the_crystallizer_makes_injects_into_its_material_s_shard stdout ----

thread 'runtime::injection_tests::every_crystal_the_crystallizer_makes_injects_into_its_material_s_shard' (172027) panicked at src/runtime.rs:4813:36:
no injecting row for mekanism:crystal_copper

---- runtime::injection_tests::the_injection_table_is_the_jar_s_recipes_over_this_port_s_items stdout ----

thread 'runtime::injection_tests::the_injection_table_is_the_jar_s_recipes_over_this_port_s_items' (172031) panicked at src/runtime.rs:4788:9:
assertion `left == right` failed: the rows the generator keeps from the jar's 91 injecting recipes
  left: 72
 right: 79

test result: FAILED. 124 passed; 2 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.01s
```

Then green: **126 tests** (was 125; +1 family test and the table test's count raised to 79).

### Coverage — every family this slice ships

Per the parity rule (AGENTS.md, 2026-11-20):

| family | status | proof |
|---|---|---|
| `mekanism:shard_{lead,osmium,tin,uranium}` as items: give-able, in the creative tab, named | **tested** | A1 now gives **24** items (`… twenty-four …` in the PASS line) |
| the seven `crystal_<m>` → `shard_<m>` rows: input count, output id and count, 200 units of gas, one operation's 80,000 FE | **tested** | H: `rows injecting: 79 of 79`, each new row `crystal_<m> x1 + hydrogen_chloride x1/t -> shard_<m> (count 1)` with the tank at 4,800 of 5,000 |
| the lead headline: one crystal + 4,000 HCl in a 160,000 FE buffer → exactly one shard_lead, 80,000 FE left, tank 3,800, machine tank empty | **tested** | P: `80000/160000 FE, progress 0/200, input empty x0, output mekanism:shard_lead x1`, `energy 80000`, `holds mekanism:hydrogen_chloride 3800/64000`, `holds nothing 0/210` |
| the newest family's assertion is fail-capable | **tested** | `SELFTEST=1`: `FAIL: … to say 'output empty x0', got '… output mekanism:shard_lead x1'` + `EXIT:1` |
| `mekanism:dirty_dust_{lead,osmium,tin,uranium}` + `mekanism:dust_{lead,osmium,tin,uranium}` | **not ported** | they do not close the leg: no clumps to crush into them and no `mekanism:ingot_*` to smelt them into (26.3 has neither), and no enriching sweep would prove the four rows — see "Gaps after slice 11" |
| the lead/osmium/tin/uranium **ore, raw ore and raw block** injecting rows | **not ported** | 26.3 has no lead/osmium/tin/uranium ore; the tool prints the twelve drops |
| everything slices 1–10 proved | **still green** | the same package leg: `PASS` + `EXIT:0`, 79/79 injecting rows, 148 crushing, 15 purifying, 7 washing, 7/7 crystallizing, all six e2e logs green |

### The ladder (one lease per step, `CARGO_INCREMENTAL=0`, no `--target-dir`)

| Step | Command | Result |
|---|---|---|
| the seven rows + the family test, RED first | `cargo test --offline` on the untouched table | **124 passed, 2 failed** (`slice11-unit-red.log`) |
| tests | `cargo test --offline` | **126 passed**, 0 failed (`slice11-test.log`, `sdk-test.log`) |
| lints | `cargo clippy --all-targets --offline -- -D warnings` | exit 0, 0 warnings (`slice11-clippy.log`, `sdk-clippy.log`) |
| format | `cargo fmt --check` (never `--all`) | clean (same step) |
| recipe tables | the seven `gen_*.py --check` + `carry_crystallizer.py --check` + `carry_shards.py --check` (`HORIZON_RES` set) | 163 / 132 / 148 / **79** / 15 / 7 / 7 rows; **18** + **14** carried files match the jar (`slice11-recipe-tables.log`) |
| package, twice | `rm -f Cargo.lock && cargo horizon-mod build` | **202,188 B**, `cmp` identical, sha256 `216345bb…533368b` (`slice11-build.log`, `slice11-build-second.log`, `slice11-reproducible.txt`) |
| registry check | `cargo horizon-mod check mekanism.hmod` | exit 0, `mekanism 0.2.10 (native-mod, format native-1/0a875da…/e59da90…, for 26.3)`, 274 entries (`slice11-check.log`, `sdk-check.log`) |
| fits, the pin | `cargo horizon-mod fits mekanism.hmod --build 0a875da` | `0a875da  made for`, exit 0, sha printed beside it (`slice11-fits.log`, `sdk-fits.log`) |
| fits, a different build | `cargo horizon-mod fits mekanism.hmod --build 0b14f8a` | `0b14f8a  fits`, exit 0 — the run that proves something (same log) |
| archive | `unzip -l mekanism.hmod` | 274 entries, no `Cargo.lock` |
| package gate | `python3 ports/tools/verify-sdk-package.py mekanism` | **1/1** (274 entries, no packed `Cargo.lock`) |
| launcher build | `launcher-game.sh build mekanism` (in a lease, after removing every `native-*` tag that carried this mod) | `Compiling mekanism (1 of 1)`, `native-0a875da-200d1e6142d3` (`slice11-launcher-build.log`) |
| in game | `build-slot.sh run --step e2e -- bash tools/e2e.sh` on the launcher build | **`PASS` + `EXIT:0`** (`../_shared/evidence/mekanism-e2e/e2e-package.log`) |
| unmodded game | `GAME=$CONTROL_GAME CONTROL=0 tools/e2e.sh` | **`FAIL: give mekanism:energized_smelter failed` + `EXIT:1`** (`e2e-control.log`) |
| fail-capable | `SELFTEST=1 tools/e2e.sh` | **`FAIL: expected /mekanism info at 1,72,16 to say 'output empty x0', got '… output mekanism:shard_lead x1'` + `EXIT:1`** (`e2e-selftest.log`) |
| differential | `NOCABLE=1 tools/e2e.sh` | **`PASS` + `EXIT:0`** (`e2e-nocable.log`) |
| log gate | `python3 ports/tools/check-e2e-logs.py mekanism-e2e --strict` | `logs=6 ok=6 missing-exit=0 bad-exit=0` |

The package-building steps ran with **`BUILD_LOCAL=1`**: the slot runner forwards `build`/`check` to
the second machine, whose cargo has no `cargo-horizon-mod` subcommand (`error: no such command:
horizon-mod`), while `test` and `lint` forward fine. The lease, the per-step job count and the
`CARGO_INCREMENTAL=0` rule are unchanged.

### In-game evidence (`--offscreen`, the launcher build)

`../_shared/evidence/mekanism-e2e/e2e-package.log`, this slice's phases:

```
== H: every carried injecting recipe in a real Chemical Injection Chamber ==
  rows from the jar's mekanism:injecting data: 79
  mekanism:crystal_copper x1 + mekanism:hydrogen_chloride x1/t -> {"count": 1, "item": "mekanism:shard_copper"} (chemical: mekanism:basic_chemical_tank holds mekanism:hydrogen_chloride 4800/64000 (answered by mekanism))
  mekanism:crystal_gold x1 + mekanism:hydrogen_chloride x1/t -> {"count": 1, "item": "mekanism:shard_gold"} (… 4800/64000 …)
  mekanism:crystal_iron x1 + mekanism:hydrogen_chloride x1/t -> {"count": 1, "item": "mekanism:shard_iron"} (… 4800/64000 …)
  mekanism:crystal_lead x1 + mekanism:hydrogen_chloride x1/t -> {"count": 1, "item": "mekanism:shard_lead"} (… 4800/64000 …)
  mekanism:crystal_osmium x1 + mekanism:hydrogen_chloride x1/t -> {"count": 1, "item": "mekanism:shard_osmium"} (… 4800/64000 …)
  mekanism:crystal_tin x1 + mekanism:hydrogen_chloride x1/t -> {"count": 1, "item": "mekanism:shard_tin"} (… 4800/64000 …)
  mekanism:crystal_uranium x1 + mekanism:hydrogen_chloride x1/t -> {"count": 1, "item": "mekanism:shard_uranium"} (… 4800/64000 …)
rows injecting: 79 of 79
sweep PASS: all 79 carried injecting recipes ran in a real machine …
…
== P: slice 11's crystal leg — one crystal_lead + 4,000 HCl -> one shard_lead ==
  chemical insert 4000 mekanism:hydrogen_chloride 0 72 16: chemical: inserted 4000 mekanism:hydrogen_chloride into mekanism:basic_chemical_tank (4000/64000)
  info(1,72,16): mekanism:chemical_injection_chamber: 80000/160000 FE, progress 0/200, input empty x0, output mekanism:shard_lead x1
  energy(1,72,16): 80000
  chemical read 0 72 16: chemical: mekanism:basic_chemical_tank holds mekanism:hydrogen_chloride 3800/64000 (answered by mekanism)
  chemical read 1 72 16: chemical: mekanism:chemical_injection_chamber holds nothing 0/210 (answered by mekanism)
…
  mekanism:clean_lead x200 -> mekanism:crystal_lead x1 (tank 0, energy 80000)
rows crystallized: 7 of 7
… PASS: … EXIT:0
```

What the numbers prove:

- all **seven** crystal rows ran in a real chamber from the item the crystallizer makes, each
  spending exactly 200 units of the tank's 5,000 (a tick's one unit over the 200-tick operation) and
  producing exactly one shard — no crystal the port ships dead-ends at the chamber any more;
- the lead headline charged the chamber to its whole 160,000 FE buffer and the operation spent
  exactly **80,000** (400 FE/t × 200 ticks), leaving `80000/160000` and the input slot empty with one
  `shard_lead` in the output — one crystal, one shard, one operation;
- the neighbour tank went 4,000 → **3,800** through `mekanism:chemical` and the machine's own 210-unit
  tank reads **0**, so the gas is drawn a tick at a time and spent, not buffered;
- the selftest flips **this** phase's assertion (`output empty x0` vs `shard_lead x1`), so the newest
  family's check is the one proven able to fail;
- the earlier legs are unchanged: 148 crushing, 15 purifying, 7 washing and 7/7 crystallizing rows,
  the five factories, the menus, save + relaunch, the control game's refusal (`EXIT:1`) and the
  no-cable differential (`PASS`).

All **four** legs ran on the final launcher build `native-0a875da-200d1e6142d3`, whose exported
`horizon-native-mods/mekanism/` is `cmp`-identical to this tree (`horizon-mod.toml`, `src/`, the lang
file, the four new item files, the creative tab, a new shard texture), so the `PASS`/`EXIT` verdicts
belong to the package recorded below.

### What the harness taught this slice

- **The brief's headline energy reading was arithmetically impossible, and the artefact wins.** It
  asked for `0/160000 FE` after one operation charged to 160,000; the jar's chamber is 400 FE/t ×
  200 ticks = **80,000** an operation, so a full buffer leaves **80,000**. The phase asserts
  `80000/160000 FE` and the exact 80,000 spend — the stronger claim, since it pins the operation's
  cost rather than the buffer running dry. (A crystallizer reads `0/160000` after two operations;
  that is where the number came from.)
- **Only one `native-*` tag carried this mod this time**, `native-0a875da-40fc7fa7ae4b` (slice 10's).
  It was removed before the final build, so the build log's `Compiling mekanism (1 of 1)` and
  `native-0a875da-200d1e6142d3` cannot be a stale binary another job produced. The other 24 tags in
  the versions folder carry other ports and were left alone.
- **A `c:` tag family whose member this port owns is carried, not dropped.** `c:crystals/<m>` was
  skipped for three slices because "no 26.3 member" meant "no vanilla member"; once the port registers
  the crystal itself, the tag's 26.3 expansion is that item, and the row is the jar's. The same
  reasoning is what keeps `c:ores/lead` dropped: 26.3 has no lead ore and this port registers none.
- **The sweep's row floor is a fail-capable assertion.** Phase H required `-ge 60`, which a
  regression to 72 would still pass; it now requires `-ge 79`, so losing the crystal rows fails the
  leg even if the unit test were deleted.
- **A headlined `setblock` in a chunk the player has left answers "Could not set the block"** — phase
  P's pair stands at y=72, z=16, and the player was in The End at y≈66..72 throughout; the helper's
  read-back check is what makes that visible instead of a silent no-op.

### Gaps after slice 11

1. **The four `dirty_dust_*` + four `dust_*` items** (slice 10's gap 1, second half): registering them
   adds four `mekanism:enriching` rows (`c:dirty_dusts/<m>` → `dust_<m>`), but the leg still does not
   close — the crushing step needs `mekanism:clump_{lead,osmium,tin,uranium}`, and the smelting step
   needs `mekanism:ingot_{lead,osmium,tin,uranium}`, which neither 26.3 nor this port has. A future
   slice that takes it should carry the four clumps and four ingots in the same version and add an
   enriching sweep, so the rows are provable rather than dead.
2. The jar's **lead/osmium/tin/uranium ore, raw ore and raw block** injecting rows (12) stay dropped:
   they need ores 26.3 does not have. Same for the tag's `c:storage_blocks/raw_*` members.
3. The jar's `data/c/tags/item/{crystals,shards}/<material>.json` and its `mekanism:tags/item/{crystals,shards}`
   parents are **still not declared** by the port (slice 10's note). The machine's table is Rust and
   the generator's `ITEM_TAGS` expansion plays the tag's role there, so nothing in this port breaks —
   but another mod asking the game for "any lead crystal" by tag would not see these items. Adding the
   14 tag files needs an in-game way to assert membership (the port has no tag readout today), so they
   stay a gap rather than an unprovable carry.
4. `mekanism:dust_lithium`, `mekanism:salt`, `mekanism:pellet_antimatter`: their output items are not
   registered, so the jar's three non-slurry crystallizing rows stay dropped (slice 10's gap 2).
5. The chemical-container and energy slots, the composite model, the `active` state and the GUI are
   slice 9's recorded deviations and still stand; everything else in *Gaps / deviations*, *Gaps after
   slice 8*, *Gaps after slice 9* and *Gaps after slice 10* still stands.

### `## Upstream defects fixed`

None found in this slice: the jar's seven rows are consistent with its own tag, items, textures and
lang keys, and the regenerated table reproduces them exactly (one crystal + 1 HCl/t → one shard).

### Deviations this slice records

- The four shards are **plain items** on the gunpowder template with the jar's own textures — no
  custom item behaviour, exactly as iron/gold/copper.
- `c:crystals/<material>` is expanded to this port's `mekanism:crystal_<material>`, the only crystal
  item the game has. In a pack that also installed another mod's crystals the tag would hold those
  too; here it holds one, and the rollout maps the jar's tag onto it rather than inventing an id.
- The creative tab carries the four beside the existing three, in material order.

Skills: superpowers/using-superpowers,brainstorming,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices,rust-port

### Changelog (0.2.10) — supersedes 0.2.9

> **0.2.10 — the crystal → shard leg.** The Chemical Injection Chamber now runs the jar's
> `processing/<material>/shard/from_crystal.json` rows for **every** crystal the crystallizer makes:
> one `crystal_<material>` plus one unit of hydrogen chloride a tick, 200 ticks an operation, become
> one `shard_<material>` for 80,000 FE. `mekanism:shard_{lead,osmium,tin,uranium}` join iron, gold
> and copper (the jar's own textures, models, names and tab entries), so the chain runs
> washer → crystallizer → injection chamber → enriching chamber without a dead end on the crystal
> side. The injecting table is **79 rows of the jar's 91** (72 before; 15 skipped, none for a
> crystal). Worked in game: a 4,000-unit hydrogen chloride tank beside a chamber charged with
> 160,000 FE turns one `crystal_lead` into exactly one `shard_lead`, leaving `80000/160000 FE`,
> `progress 0/200`, the input empty and the neighbour at **3,800** with the machine's own tank at 0;
> the sweep runs **79 of 79** injecting rows, the seven crystal rows among them; `SELFTEST=1` fails
> on the lead injection's own assertion (`output empty x0`); the unmodded game still cannot give the
> blocks and the no-cable differential still passes; every earlier leg is unchanged. Package: **274
> entries, 202,188 B**, sha256 `216345bbec2e6136e03284bf2f9927ba8506c57f6269ee1f488626603533368b`;
> `check` exit 0; `fits` `made for` at the pin and `fits` at `0b14f8a`; 126 tests, clippy `-D
> warnings` clean; in game `PASS` + `EXIT:0`, control `EXIT:1`, selftest `EXIT:1`, nocable `PASS` +
> `EXIT:0`, log gate 6/6.

## Slice 12 — the ore chain for the four extra metals (0.2.11, 2026-11-23)

### The scope authority, quoted

The gap is this port's own, "Gaps after slice 11" item 1:

> **The four `dirty_dust_*` + four `dust_*` items** (slice 10's gap 1, second half): registering them
> adds four `mekanism:enriching` rows (`c:dirty_dusts/<m>` → `dust_<m>`), but the leg still does not
> close — the crushing step needs `mekanism:clump_{lead,osmium,tin,uranium}`, and the smelting step
> needs `mekanism:ingot_{lead,osmium,tin,uranium}`, which neither 26.3 nor this port has. A future
> slice that takes it should carry the four clumps and four ingots in the same version and add an
> enriching sweep, so the rows are provable rather than dead.

**Chosen: exactly that slice**, the sixteen items the leg needs (four clumps, four dirty dusts, four
dusts, four ingots) and the three row families they open: the Crusher's clump → dirty dust (148 → 152),
the Enrichment Chamber's dirty dust → dust (132 → 136) and the Energized Smelter's dust → ingot (3 → 7).
It also adds the port's **first enriching sweep** — the parity rule's debt for the 132 enriching rows
carried since slice 2 — and proves all 136 in a real machine. It is the same machines-shaped work on
the ledger's `deep` row: no new capability, hook, block entity, menu or state, only items and table
rows the shipped machines already serve.

### What the jar says (re-read from `v1.21.1-10.7.19.85`, `a00109e4`)

| value | source | port |
|---|---|---|
| one clump + 0 gas → one dirty dust, 200 ticks | `processing/{lead,osmium,tin,uranium}/dirty_dust/from_clump.json` (`type: mekanism:crushing`, input `c:clumps/<m>`, count 1) | `crushing::TABLE`, the four new rows |
| one dirty dust → one dust | `processing/<m>/dust/from_dirty_dust.json` (`type: mekanism:enriching`, input `c:dirty_dusts/<m>`, count 1) | `enriching::TABLE`, the four new rows |
| one dust → one ingot, 200 ticks | `processing/<m>/ingot/from_dust_smelting.json` (`type: minecraft:smelting`, `cookingtime` 200) | `smelting::MEKANISM_ROWS`, 3 → 7 rows |
| the sixteen items' art | `assets/mekanism/{textures/item,models/item}/{clump,dirty_dust,dust,ingot}_<m>.*` | `tools/carry_ore_chain.py` (50 files: the 16 new pairs plus iron/gold/copper re-derived, 25 items in all) |
| the sixteen names | `item.mekanism.<kind>_<m>` in the jar's `en_us.json` | `assets/mekanism/lang/en_us.json` |
| the stack size | the same `minecraft:gunpowder` template as every other item | `data/mekanism/horizon/item/<kind>_<m>.json` |

The generators now report **313 crushing recipes → 152 rows** (183 skipped, 4 fewer than 148/187) and
**322 enriching recipes → 136 rows** (195 skipped), and the smelter's own rows are **7** (three vanilla
dusts plus the four jar dusts). The four `c:ingots/<m>` crushing rows (`dust/from_ingot.json`) the jar
also holds are **not** taken: they are not part of the chain this slice closes, and the brief's table
counts (152 / 136 / 7) are the scope — see "Gaps after slice 12" item 1.

### The slice in the port's three layers

- **`src/runtime.rs`** — the generated `crushing::TABLE` and `enriching::TABLE` grow by four rows each;
  `smelting::MEKANISM_ROWS` grows from three to seven and gains a `#[cfg(test)] mekanism_rows()` size
  accessor. Three new tests state the family rule per direction: one clump crushes into its dirty dust,
  one dirty dust enriches into its dust, one dust smelts into its ingot — and each pins its table's row
  count (152 / 136 / 7), so a dropped tag mapping fails the unit test, not just the game leg.
- **`src/support.rs`** — unchanged. The three machines are generic over their tables, which is why the
  twelve new rows (and the four smelting rows) work with no line of glue.
- **Content** — sixteen `data/mekanism/horizon/item/<kind>_<m>.json` (the gunpowder template), sixteen
  lang keys, sixteen creative-tab entries in material order, and the sixteen items' jar models and
  textures through `tools/carry_ore_chain.py --check`.

### Red → green

The three tests were written first and ran red on the 0.2.10 tree
(`../_shared/evidence/mekanism/slice12-unit-red.log`), **126 passed, 3 failed**:

```
---- runtime::tests::the_ore_chain_crushes_every_clump_into_its_dirty_dust stdout ----
thread '...' panicked at src/runtime.rs:4502:13:
assertion `left == right` failed: mekanism:clump_lead
  left: None
 right: Some(MachineRecipe { input: 1, output: ItemAmount { item: "mekanism:dirty_dust_lead", count: 1 } })

---- runtime::tests::the_ore_chain_enriches_every_dirty_dust_into_its_dust stdout ----
thread '...' panicked at src/runtime.rs:4516:13:
assertion `left == right` failed: mekanism:dirty_dust_lead
  left: None
 right: Some(MachineRecipe { input: 1, output: ItemAmount { item: "mekanism:dust_lead", count: 1 } })

---- runtime::tests::the_ore_chain_smelts_every_dust_into_its_ingot stdout ----
thread '...' panicked at src/runtime.rs:4530:13:
assertion `left == right` failed: mekanism:dust_lead
  left: None
 right: Some(MachineRecipe { input: 1, output: ItemAmount { item: "mekanism:ingot_lead", count: 1 } })

test result: FAILED. 126 passed; 3 failed; 0 ignored; 0 measured; 0 filtered out
```

Then green: **129 tests** (was 126; +3), 0 failed.

### Coverage — every family this slice ships

Per the parity rule (AGENTS.md, 2026-11-20):

| family | status | proof |
|---|---|---|
| the sixteen new items: give-able, named, declared in the creative tab | **tested** (give-ability; the tab list itself has no in-game readout, as in every earlier slice) | A1 gives **forty** items (`… forty items …` in the PASS line) |
| clump → dirty dust for the four metals (crushing 152 rows) | **tested** | D: `rows crushed: 152 of 152`, each new row `clump_<m> x1 -> dirty_dust_<m>`, input consumed |
| dirty dust → dust for the four metals (enriching 136 rows) | **tested** | R: `rows enriching: 136 of 136`, each row's declared input count and output stack, input consumed |
| dust → ingot for the four metals (the smelter's own 7 rows) | **tested** | Q: `10000/20000 FE, progress 0/200, input empty x0, output mekanism:ingot_lead x1` |
| the whole chain in real machines, one operation each | **tested** | Q: enrichment `dust_lead x1` at 10,000 FE, smelter `ingot_lead x1` at 10,000 FE, crusher `dirty_dust_lead x1` at 10,000 FE (200 ticks × 50 FE/t from a 20,000 FE buffer) |
| the enriching table has no row for an unregistered input | **tested** | R control: a chamber fed `minecraft:dirt` still holds it and makes nothing (`enriched dirt: [{"count": 1, "item": "minecraft:dirt"}, null, null]`) |
| the newest family's assertion is fail-capable | **tested** | `SELFTEST=1`: `FAIL: … to say 'output empty x0', got '… output mekanism:dust_lead x1'` + `EXIT:1` |
| everything slices 1–11 proved | **still green** | the same package leg: `PASS` + `EXIT:0`, 79/79 injecting, 15/15 purifying, 152/152 crushing, 7/7 washing, 7/7 crystallizing, all six e2e logs green |
| the jar's `c:ingots/<m>` → dust rows | **not ported** | outside this slice's scope (the brief's 152/136/7 counts); see gaps item 1 |
| the 163-row vanilla smelting table | **partly tested** | phase E/Q prove ore → ingot, sand → glass and the seven dust → ingot rows; no sweep yet — the next parity debt (gaps item 2) |

### The ladder (one lease per step, `CARGO_INCREMENTAL=0`, no `--target-dir`)

| Step | Command | Result |
|---|---|---|
| the three family tests, RED first | `cargo test --offline` on the 0.2.10 tree | **126 passed, 3 failed** (`slice12-unit-red.log`) |
| tests | `cargo test --offline` | **129 passed**, 0 failed (`slice12-test.log`, `sdk-test.log`) |
| lints | `cargo clippy --all-targets --offline -- -D warnings` | exit 0, 0 warnings (`slice12-clippy.log`, `sdk-clippy.log`) |
| format | `cargo fmt --check` (never `--all`) | clean (same step) |
| recipe tables | the seven `gen_*.py --check` + `carry_crystallizer.py --check` + `carry_shards.py --check` + `carry_ore_chain.py --check` (`HORIZON_RES` set) | 163 / **136** / **152** / 79 / 15 / 7 / 7 rows; **18** + **14** + **50** carried files match the jar (`slice12-recipe-tables.log`) |
| package, twice | `rm -f Cargo.lock && cargo horizon-mod build` | **219,678 B**, `cmp` identical, sha256 `e487f3aebb981725c422219904b3c89a0f4c845944efe437327a5e801c623f66` (`slice12-build.log`, `slice12-build-second.log`, `slice12-reproducible.txt`) |
| registry check | `cargo horizon-mod check mekanism.hmod` | exit 0, `mekanism 0.2.11 (native-mod, format native-1/0a875da…/e59da90…, for 26.3)`, **322 entries** (`slice12-check.log`, `sdk-check.log`) |
| fits, the pin | `cargo horizon-mod fits mekanism.hmod --build 0a875da` | `0a875da  made for`, exit 0 (`slice12-fits.log`, `sdk-fits.log`) |
| fits, a different build | `cargo horizon-mod fits mekanism.hmod --build 0b14f8a` | `0b14f8a  fits`, exit 0 — the run that proves something (same log) |
| archive | `unzip -l mekanism.hmod` | 322 entries, 40 item files, no `Cargo.lock` (`slice12-entries.txt`) |
| package gate | `python3 ports/tools/verify-sdk-package.py mekanism` | **1/1** (322 entries, no packed `Cargo.lock`) |
| launcher build | `launcher-game.sh build mekanism` (in a lease, after removing the one `native-*` tag that carried this mod) | `Compiling mekanism (1 of 1)`, `native-0a875da-8722fcac5463` (`slice12-launcher-build.log`) |
| in game | `build-slot.sh run --step e2e -- bash tools/e2e.sh` on the launcher build | **`PASS` + `EXIT:0`** (`../_shared/evidence/mekanism-e2e/e2e-package.log`) |
| unmodded game | `GAME=$CONTROL_GAME CONTROL=0 tools/e2e.sh` | **`FAIL: give mekanism:energized_smelter failed` + `EXIT:1`** (`e2e-control.log`) |
| fail-capable | `SELFTEST=1 tools/e2e.sh` | **`FAIL: expected /mekanism info at 2,64,18 to say 'output empty x0', got '… output mekanism:dust_lead x1'` + `EXIT:1`** (`e2e-selftest.log`) |
| differential | `NOCABLE=1 tools/e2e.sh` | **`PASS` + `EXIT:0`** (`e2e-nocable.log`) |
| log gate | `python3 ports/tools/check-e2e-logs.py mekanism-e2e --strict` | `logs=6 ok=6 missing-exit=0 bad-exit=0` |

The package-building steps ran with **`BUILD_LOCAL=1`**: the slot runner forwards `build`/`check` to
the second machine, whose cargo has no `cargo-horizon-mod` subcommand (`error: no such command:
horizon-mod`), while `test` and `lint` forward fine. The lease, the per-step job count and the
`CARGO_INCREMENTAL=0` rule are unchanged.

### In-game evidence (`--offscreen`, the launcher build)

`../_shared/evidence/mekanism-e2e/e2e-package.log`, this slice's phases:

```
== Q: slice 12's chain — a lead clump, its dirty dust, its dust and its ingot ==
  info(2,64,18): mekanism:enrichment_chamber: 10000/20000 FE, progress 0/200, input empty x0, output mekanism:dust_lead x1
  energy(2,64,18): 10000
  info(4,64,18): mekanism:energized_smelter: 10000/20000 FE, progress 0/200, input empty x0, output mekanism:ingot_lead x1
  energy(4,64,18): 10000
  info(6,64,18): mekanism:crusher: 10000/20000 FE, progress 0/200, input empty x0, output mekanism:dirty_dust_lead x1
  energy(6,64,18): 10000
== R: every carried enriching recipe in a real Enrichment Chamber ==
  rows from the jar's mekanism:enriching data: 136
  mekanism:dirty_dust_lead x1 -> {"count": 1, "item": "mekanism:dust_lead"}
  …
  rows enriching: 136 of 136
  sweep PASS: all 136 carried enriching recipes ran in a real enrichment chamber …
  enriched dirt: [{"count": 1, "item": "minecraft:dirt"}, null, null]
  control PASS: the dirt is still in the input and nothing was made
```

What the numbers prove:

- one `mekanism:dirty_dust_lead` in a chamber charged to its whole 20,000 FE buffer becomes exactly one
  `mekanism:dust_lead`, spending exactly **10,000 FE** (50 FE/t × 200 ticks) and leaving `10000/20000`,
  `progress 0/200` and an empty input slot;
- that dust in a smelter becomes exactly one `mekanism:ingot_lead` for another **10,000 FE**;
- a `mekanism:clump_lead` in a crusher becomes exactly one `mekanism:dirty_dust_lead` for **10,000 FE**
  — the three rows the jar declares, each in its own real machine;
- the enriching sweep runs **all 136** rows the table carries: the 132 rows carried since slice 2 had
  never been exercised in a machine, and each now produces its declared stack from its declared input
  count with the input consumed; the no-recipe control proves the sweep's assertions can distinguish a
  row from `dirt`;
- the selftest flips **this** phase's assertion (`output empty x0` vs `dust_lead x1`), so the newest
  family's check is the one proven able to fail;
- the earlier legs are unchanged: 79/79 injecting, 15/15 purifying, 152/152 crushing, 7/7 washing,
  7/7 crystallizing, the five factories, the menus, save + relaunch, the control game's refusal
  (`EXIT:1`) and the no-cable differential (`PASS`).

All **four** legs ran on the final launcher build `native-0a875da-8722fcac5463`, whose exported
`horizon-native-mods/mekanism/` is `cmp`-identical to this tree (the manifest, `src/`, `assets/`,
`data/` and the two licence files) and names **0.2.11**, so the `PASS`/`EXIT` verdicts belong to the
package recorded below.

### What the harness taught this slice

- **The parity debt was real and invisible.** 132 enriching rows had shipped without one of them ever
  being crafted in a machine: `check` validates the table's shape, the unit tests the lookups, and no
  leg touched the machine's other rows. The sweep is the first evidence that they work — and the four
  new rows ride it, so a lost tag mapping fails the leg's `-ge 136` floor as well as the unit test.
- **Two machines per row is the sweep's cost, not its risk.** 136 rows at batch 10 are 14 waits of 225
  ticks, ~5 minutes of game time; an enrichment chamber is the crusher's shape (three slots, one input,
  one output), so the crusher sweep's harness worked unchanged.
- **`SELFTEST` moved with the newest family.** Phase P no longer flips; the flip lives in phase Q. A
  selftest that keeps flipping an older phase stops proving the latest slice the moment the next one
  lands.
- **The stale tag had to go.** Only `native-0a875da-200d1e6142d3` (slice 11's) carried this mod, and it
  was removed before the build, so `Compiling mekanism (1 of 1)` and `native-0a875da-8722fcac5463`
  cannot be a reused binary. The other 21 tags carry other ports and were left alone.

### Gaps after slice 12

1. **The jar's `dust/from_ingot.json` rows for the four now-registered ingots** are four crushing rows
   (`c:ingots/<m>` → `dust_<m>`, 152 → 156) this slice does not take: they are outside the brief's
   chain and counts, and the crushing sweep would prove them at no extra cost. A next slice should add
   them with the crafting/block family below.
2. **The 163-row vanilla smelting table is still not swept.** Phases E/Q prove a handful of rows
   (ore → ingot, sand → glass, the seven dust → ingot); the parity rule's next debt is an smelting
   sweep over all 163, the way R pays the enriching one.
3. The four ingots have **no block, nugget or crafting recipes** (`ingot/from_block`, `from_nuggets`,
   `dust/from_ingot`, the nine-ingot block family), and the jar's `c:storage_blocks/<m>` art is not
   carried: blocks are block-entity-free content, a natural next slice with the crushing rows above.
4. The jar's `data/c/tags/item/{clumps,dirty_dusts,dusts,ingots}/<material>.json` are **still not
   declared** (slice 11's gap 3): the machine's tables are Rust and the generators' `TAGS` expansion
   plays the tag's role, so nothing in this port breaks, but another mod asking by tag would not see
   these items. Needs an in-game tag readout to be provable.
5. The chemical-container and energy slots, the composite model, the `active` state and the GUI are
   slice 9's recorded deviations and still stand; everything else in *Gaps / deviations* and the
   earlier slices' gap lists still stands.

### `## Upstream defects fixed`

None found in this slice: the jar's sixteen items, sixteen textures/models, sixteen lang keys and the
three row families are consistent with each other, and the regenerated tables reproduce the jar's
recipes exactly (one → one in every direction).

### Deviations this slice records

- The sixteen items are **plain items** on the gunpowder template with the jar's own art — no tool,
  armour, block or nugget behaviour, exactly as the iron/gold/copper shards and crystals before them.
- `c:clumps/<m>` and `c:dirty_dusts/<m>` are expanded to this port's `<kind>_<m>`, the only members the
  game has; a pack that also installed another mod's clumps would carry those too, so the expansion
  maps the jar's tag onto the ids this package declares rather than inventing one.
- The creative tab carries the sixteen beside their iron/gold/copper siblings, in material order.

Skills: superpowers/using-superpowers,brainstorming,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices,rust-review

### Changelog (0.2.11) — supersedes 0.2.10

> **0.2.11 — the four extra metals' ore chain.** `mekanism:clump_*`, `mekanism:dirty_dust_*`,
> `mekanism:dust_*` and `mekanism:ingot_*` now exist for **lead, osmium, tin and uranium** (the jar's
> own textures, models, names and tab entries), so the jar's chain runs end to end for them: a clump
> crushes into its dirty dust, that dirty dust enriches into its dust and that dust smelts into its
> ingot. The crushing table is **152 rows** of the jar's 313 (148 before), the enriching table **136**
> of 322 (132 before) and the smelter's own rows **7** (3 before). The port's **first enriching sweep**
> proves every one of the 136 rows in a real Enrichment Chamber — the parity rule's debt for the 132
> rows carried since slice 2. Worked in game: a chamber charged with 20,000 FE turns one
> `dirty_dust_lead` into exactly one `dust_lead` for 10,000 FE (`10000/20000 FE, progress 0/200,
> input empty x0`), that dust smelts into `ingot_lead` for 10,000 FE, and a `clump_lead` crushes into
> `dirty_dust_lead` for 10,000 FE; the sweep runs **136 of 136** rows and a `dirt` control makes
> nothing; `SELFTEST=1` fails on the enrichment's own assertion (`output empty x0`); the unmodded game
> still cannot give the blocks and the no-cable differential still passes; every earlier leg is
> unchanged. Package: **322 entries, 219,678 B**, sha256
> `e487f3aebb981725c422219904b3c89a0f4c845944efe437327a5e801c623f66`; `check` exit 0; `fits` `made
> for` at the pin and `fits` at `0b14f8a`; 129 tests, clippy `-D warnings` clean; in game `PASS` +
> `EXIT:0`, control `EXIT:1`, selftest `EXIT:1`, nocable `PASS` + `EXIT:0`, log gate 6/6.

## Slice 13 — the smelting sweep and the four ingot → dust rows (0.2.12, 2026-11-23)

### The scope authority, quoted

Both gaps are this port's own, "Gaps after slice 12" items 1 and 2 — the previous slice's own
next-slice proposal:

> 1. **The jar's `dust/from_ingot.json` rows for the four now-registered ingots** are four crushing
>    rows (`c:ingots/<m>` → `dust_<m>`, 152 → 156) this slice does not take: they are outside the
>    brief's chain and counts, and the crushing sweep would prove them at no extra cost.
> 2. **The 163-row vanilla smelting table is still not swept.** Phases E/Q prove a handful of rows
>    (ore → ingot, sand → glass, the seven dust → ingot); the parity rule's next debt is an smelting
>    sweep over all 163, the way R pays the enriching one.

**Chosen: both, in one version**, because they are the same debt seen from two sides — the last
carried table never swept (smelting: 163 vanilla rows plus the jar's seven dust rows) and the last
four jar rows the generators can now expand (the four `c:ingots/<m>` → `dust_<m>` crushing rows
slice 12's four ingots made possible). It is machines-shaped work on the ledger's `deep` row: no new
capability, hook, block entity, menu or state — four table rows the shipped Crusher already serves
and the in-game proof for a table the shipped Energized Smelter has carried since slice 1.

### What the jar and the data say

| value | source | port |
|---|---|---|
| one ingot → one dust, no gas | `processing/{lead,osmium,tin,uranium}/dust/from_ingot.json` (`type: mekanism:crushing`, input `c:ingots/<m>`, count 1) | `crushing::TABLE`, four new rows (152 → 156) |
| one dust → one ingot, 200 ticks, 0.3 xp | `processing/<m>/ingot/from_dust_smelting.json` (`type: minecraft:smelting`) | already `smelting::MEKANISM_ROWS` (7 rows since slice 12); swept for the first time |
| every vanilla smelting recipe | the prepared 26.3 `data/minecraft/recipe/*.json`, 73 recipes expanded over item tags | `smelting::TABLE`, 163 rows; swept for the first time |

The generators now report **313 crushing recipes → 156 rows** (179 skipped) and **73 smelting recipes
→ 163 rows**, and the jar holds **eight** `from_dust_smelting.json` files: bronze's dust and ingot are
not registered here, so `gen_smelting.py --mekanism-rows` keeps **7** — the same seven
`smelting::MEKANISM_ROWS` carries.

### The slice in the port's three layers

- **`src/runtime.rs`** — the generated `crushing::TABLE` grows by the four rows; `smelting` gains a
  `#[cfg(test)] rows()` accessor so a test can assert every row is reachable through the binary
  search the machine calls. Two new tests state the family rule: one ingot crushes into its dust
  (four new rows, plus the three vanilla-metal rows beside them), and the smelting table holds
  exactly 163 vanilla rows plus 7 jar rows with every one of them reachable.
- **`src/support.rs`** — unchanged. The Crusher and the Energized Smelter are generic over their
  tables, which is why four new rows and a 163-row sweep work with no line of glue.
- **Content** — unchanged: the four ingots and four dusts were registered in slice 12, and every
  smelting input and output is a vanilla item or one of the port's own.

### Red → green

The first red is the new `smelting::rows()` accessor missing, on the 0.2.11 tree
(`../_shared/evidence/mekanism/slice13-unit-red.log`):

```
error[E0425]: cannot find function `rows` in module `smelting`
    --> src/runtime.rs:4570:30
     |
4570 |         let rows = smelting::rows();
     |                              ^^^^ not found in `smelting`
```

Then the family test red — the four rows the slice adds, written first and run against the tree with
only the accessor added:

```
---- runtime::tests::the_crusher_turns_every_registered_ingot_into_its_dust stdout ----

thread 'runtime::tests::the_crusher_turns_every_registered_ingot_into_its_dust' panicked at src/runtime.rs:4559:13:
assertion `left == right` failed: mekanism:ingot_lead
  left: None
 right: Some(MachineRecipe { input: 1, output: ItemAmount { item: "mekanism:dust_lead", count: 1 } })

test result: FAILED. 130 passed; 1 failed; 0 ignored; 0 measured; 0 filtered out
```

Then green: **131 tests** (was 129; +2), 0 failed.

The smelting test is the sweep's unit half and is *green on the old tree by construction* — the table
was already complete, which is exactly why it had been unswept. It is the count pin (163 + 7 = 170,
and every row reachable through `lookup`), not a red; the fail-capability for the smelting family is
the in-game counterfactual pair below.

### Coverage — every family this slice ships

Per the parity rule (AGENTS.md, 2026-11-20), and the earlier slices' rows still stand:

| family | status | proof |
|---|---|---|
| ingot → dust for the four metals (crushing 156 rows) | **tested** | D: `rows crushed: 156 of 156`, the four new rows shown as `mekanism:ingot_lead|osmium|tin|uranium x1 -> {"count": 1, "item": "mekanism:dust_*"}`, input consumed |
| the 163-row vanilla smelting table | **tested** | T: `rows smelted: 163 of 163`, every row asserted by its own output id/count with the input consumed |
| the jar's 7 `from_dust_smelting` rows | **tested** | T: `jar  rows smelted: 7 of 7` (copper, gold, iron into vanilla ingots; lead, osmium, tin, uranium into this port's) |
| named smelting rows, headline | **tested** | S: coal ore → `minecraft:coal`, clay → `minecraft:terracotta`, `dust_tin` → `mekanism:ingot_tin`, each `10000/20000 FE, progress 0/200, input empty x0` |
| a smelter has no row for an arbitrary input | **tested** | S control: `20000/20000 FE, progress 0/200, input minecraft:dirt x1, output empty x0` (nothing spent, nothing made) and T: `smelter's no-recipe control` (`control PASS`) |
| the newest family's assertion is fail-capable | **tested** | `SELFTEST=1`: `FAIL: expected /mekanism info at 0,64,-10 to say 'output empty x0', got 'mekanism:energized_smelter: 10000/20000 FE, progress 0/200, input empty x0, output minecraft:coal x1'` + `EXIT:1` |
| the crushing sweep cannot pass on a non-row | **tested** | D control: a crusher fed `minecraft:dirt` still holds it (`control PASS`) |
| everything slices 1–12 proved | **still green** | same leg: 156/156 crushing, 163/163 + 7/7 smelting, 136/136 enriching, 79/79 injecting, 15/15 purifying, 7/7 washing, 7/7 crystallizing, the five factories, the menus, save + relaunch, the control game (`EXIT:1`), the no-cable differential (`PASS`), log gate 6/6 |
| the jar's `c:storage_blocks/<m>` blocks, nuggets and crafting recipes for the four metals | **not ported** | gap 3 below (a block/recipe slice, not this one's) |
| the `data/c/tags/item/*` tags for the port's items | **not ported** | slice 11's gap 3: the tables are Rust and the generators' `TAGS` plays the tag's role; needs an in-game tag readout to be provable |

### The sweep's budget (163 rows in one leg)

`tools/smelt_sweep.py` runs one operation per row (200 ticks, `TICKS=225`) on **one shared row of
smelters, batch 20** — 163 rows are **nine waits**, not 163, because a smelter only ever works on one
input so twenty of them do not interact. The waits are not the cost: the 163 × 4 ctl calls (setblock,
read-back, insert, charge) are. Measured on the delivered build, the two sweeps (163 + 7 rows, plus
the control) span **~5,800 game ticks** from phase T's start to the persistence phase, and the whole
package leg took **2,292 s** of the e2e guard's 3,600 s leg limit (`build-slot.sh events`). Every
failure message names the **row's 1-based index and input id**, not just a count:
`row 57 minecraft:coal_ore: expected {"item": "minecraft:coal", "count": 1}, got null`.

### The ladder (one lease per step, `CARGO_INCREMENTAL=0`, no `--target-dir`)

| Step | Command | Result |
|---|---|---|
| the family test, RED first | `cargo test --offline` on the 0.2.11 tree | `E0425` (no `rows()`), then **130 passed, 1 failed** (`slice13-unit-red.log`) |
| tests | `cargo test --offline` | **131 passed**, 0 failed (`slice13-test.log`, `sdk-test.log`) |
| lints | `cargo clippy --all-targets --offline -- -D warnings` | exit 0, 0 warnings (`slice13-clippy.log`, `sdk-clippy.log`) |
| format | `cargo fmt --check` (never `--all`) | clean (`slice13-fmt.log`, `sdk-fmt.log`) |
| recipe tables | the seven `gen_*.py --check` + `carry_crystallizer.py --check` + `carry_shards.py --check` + `carry_ore_chain.py --check` (`HORIZON_RES` set) | 163 / 136 / **156** / 79 / 15 / 7 / 7 rows; 18 + 14 + 50 carried files match the jar (`slice13-recipe-tables.log`) |
| recipe types | `python3 ports/tools/check-recipe-types.py mekanism` | `mekanism: ok`, exit 0 (`slice13-recipe-types.log`) |
| package, twice | `rm -f Cargo.lock && cargo horizon-mod build` | **220,447 B**, `cmp` identical, sha256 `0b20e8dbdfd9f5c82bd721305b8b883664b12a35864c1fbcc5588d7d18bfdb71` (`slice13-build.log`, `slice13-build-second.log`, `slice13-reproducible.txt`) |
| registry check | `cargo horizon-mod check mekanism.hmod` | exit 0, `mekanism 0.2.12 (native-mod, format native-1/0a875da…/e59da90…, for 26.3)`, **322 entries** (`slice13-check.log`, `sdk-check.log`) |
| fits, the pin | `cargo horizon-mod fits mekanism.hmod --build 0a875da` | `0a875da  made for`, exit 0 (`slice13-fits.log`, `sdk-fits.log`) |
| fits, a different build | `cargo horizon-mod fits mekanism.hmod --build 0b14f8a` | `0b14f8a  fits`, exit 0 — the run that proves something (same log) |
| archive | `unzip -l mekanism.hmod` | 322 entries, 40 item files, no `Cargo.lock` (`slice13-entries.txt`) |
| package gate | `python3 ports/tools/verify-sdk-package.py mekanism` | **1/1** (322 entries, no packed `Cargo.lock`, runtime byte-identical, 131 tests) |
| launcher build | `launcher-game.sh build mekanism` (in a lease; no `native-*` tag carried this mod before it) | `Compiling mekanism (1 of 1)`, `native-0a875da-a340191b3e97` (`slice13-launcher-build.log`) |
| in game | `build-slot.sh run --step e2e -- bash tools/e2e.sh` on the launcher build | **`PASS` + `EXIT:0`** (`../_shared/evidence/mekanism-e2e/e2e-package.log`) |
| unmodded game | `GAME=$CONTROL_GAME CONTROL=0 tools/e2e.sh` | **`FAIL: give mekanism:energized_smelter failed` + `EXIT:1`** (`e2e-control.log`) |
| fail-capable | `SELFTEST=1 tools/e2e.sh` | **`FAIL: expected /mekanism info at 0,64,-10 to say 'output empty x0', got '… output minecraft:coal x1'` + `EXIT:1`** (`e2e-selftest.log`) |
| differential | `NOCABLE=1 tools/e2e.sh` | **`PASS` + `EXIT:0`** (`e2e-nocable.log`) |
| log gate | `python3 ports/tools/check-e2e-logs.py mekanism-e2e --strict` | `logs=6 ok=6 missing-exit=0 bad-exit=0` |

The package-building steps ran with **`BUILD_LOCAL=1`**: the slot runner forwards `build`/`check` to
the second machine, whose cargo has no `cargo-horizon-mod` subcommand (`error: no such command:
horizon-mod`), while `test` and `lint` forward fine. The lease, the per-step job count and the
`CARGO_INCREMENTAL=0` rule are unchanged.

### In-game evidence (`--offscreen`, the launcher build)

`../_shared/evidence/mekanism-e2e/e2e-package.log`, this slice's phases:

```
== D: every carried crushing recipe in a real crusher ==
  …
  mekanism:ingot_lead x1 -> {"count": 1, "item": "mekanism:dust_lead"}
  mekanism:ingot_osmium x1 -> {"count": 1, "item": "mekanism:dust_osmium"}
  mekanism:ingot_tin x1 -> {"count": 1, "item": "mekanism:dust_tin"}
  mekanism:ingot_uranium x1 -> {"count": 1, "item": "mekanism:dust_uranium"}
  …
rows crushed: 156 of 156
  crushed dirt: [{"count": 1, "item": "minecraft:dirt"}, null, null]
  control PASS: the dirt is still in the input and nothing was made
== S: the smelting table's named rows — coal ore, clay, a tin dust and a dirt control ==
  info(0,64,-10): mekanism:energized_smelter: 10000/20000 FE, progress 0/200, input empty x0, output minecraft:coal x1
  info(2,64,-10): mekanism:energized_smelter: 10000/20000 FE, progress 0/200, input empty x0, output minecraft:terracotta x1
  info(4,64,-10): mekanism:energized_smelter: 10000/20000 FE, progress 0/200, input empty x0, output mekanism:ingot_tin x1
  info(6,64,-10): mekanism:energized_smelter: 20000/20000 FE, progress 0/200, input minecraft:dirt x1, output empty x0
== T: every carried smelting recipe in a real Energized Smelter ==
  rows from the 26.3 data's minecraft:smelting recipes: 163
  row 1 minecraft:acacia_leaves x1 -> {"count": 1, "item": "minecraft:leaf_litter"}
  …
  row 163 minecraft:yellow_terracotta x1 -> {"count": 1, "item": "minecraft:yellow_glazed_terracotta"}
rows smelted: 163 of 163
sweep PASS: all 163 carried smelting recipes ran in a real energized smelter with their declared output stack, and the input was consumed
  rows from the jar's processing/*/ingot/from_dust_smelting.json: 7
  row 4 mekanism:dust_lead x1 -> {"count": 1, "item": "mekanism:ingot_lead"}
  row 7 mekanism:dust_uranium x1 -> {"count": 1, "item": "mekanism:ingot_uranium"}
jar  rows smelted: 7 of 7
  control PASS: the dirt is still in the input and nothing was made
```

What the numbers prove:

- **every one of the 163 vanilla smelting rows** the table carries runs in a real Energized Smelter:
  its declared input is consumed, its declared output stack appears in the output slot, the unused
  middle slot stays empty, and the machine's own answer names it (`row N <input> x1 -> {…}`);
- **the jar's seven dust → ingot rows** run the same way, including the four slice 12 made reachable
  (`mekanism:dust_lead` → `mekanism:ingot_lead`, …, `dust_uranium` → `ingot_uranium`);
- **the four new crushing rows** run in a real Crusher (`156 of 156`), and the dirt control proves
  the sweep's assertion can distinguish a row from an input the table has no row for;
- the headline (phase S) asserts one named row per direction — a vanilla ore, a block, and one of the
  jar's own dusts — at exactly **10,000 FE** an operation, with the dirt machine holding its dirt at
  **20,000/20,000 FE** and making nothing;
- the selftest flips **that** assertion (`output empty x0` against a real `minecraft:coal x1`), so the
  newest family's check is the one proven able to fail;
- the earlier legs are unchanged: 156/156 crushing, 163/163 + 7/7 smelting, 136/136 enriching,
  79/79 injecting, 15/15 purifying, 7/7 washing, 7/7 crystallizing, the five factories, the menus,
  save + relaunch, the control game's refusal (`EXIT:1`) and the no-cable differential (`PASS`).

All four legs ran on the final launcher build `native-0a875da-a340191b3e97`, whose exported
`horizon-native-mods/mekanism/` is `cmp`-identical to this tree (the manifest, `src/`, `assets/`,
`data/` and the two licence files) and names **0.2.12**, so the `PASS`/`EXIT` verdicts belong to the
package recorded below.

### What the harness taught this slice

- **A 163-row sweep is affordable; the ctl calls are the cost.** Nine waits of 225 ticks for 163
  rows (batch 20) keeps the *tick* budget below 2,300 for both tables; the per-row placement is what
  makes the leg long (2,292 s of a 3,600 s limit). A later slice that adds another sweep should
  either share the row between two tables or drop the per-machine block read-back (the `container`
  insert already fails on a block that is not a container).
- **A green count pin is not the same as a proof.** `the_smelting_table_covers_every_carried_smelting_row`
  passed on the old tree because the table was already complete — the missing evidence was in game,
  not in the code. State that plainly instead of dressing a passing test as a red.
- **The first run of the new leg died in an unchanged phase (H) with `container … answered without
  slots: the integrated server stopped or did not answer within 10 s`** while three other ports' e2e
  legs ran on the same box. The same build and package passed H on the re-run, and the failing leg's
  own log had no panic. It is machine contention, not this slice — but a re-run is the only honest
  way to say so.
- **The flip has to move with the newest family.** Phase Q no longer flips; phase S does. A selftest
  that keeps flipping an older phase stops proving the latest slice the moment the next one lands.
- **The stale tag had to go.** No `native-*` tag carried this mod before the build, so
  `Compiling mekanism (1 of 1)` and `native-0a875da-a340191b3e97` cannot be a reused binary.

### Gaps after slice 13

1. **The four ingots still have no block, nugget or crafting recipes** (`ingot/from_block`,
   `from_nuggets`, the nine-ingot block family) and the jar's `c:storage_blocks/<m>` art is not
   carried: blocks are block-entity-free content and the natural next slice, with their loot tables
   and the `dust/from_block`/`ingot/from_block` rows.
2. **The jar's `data/c/tags/item/{clumps,dirty_dusts,dusts,ingots}/<material>.json` are still not
   declared** (slice 11's gap 3): nothing in this port breaks, but another mod asking by tag would not
   see these items. Needs an in-game tag readout to be provable.
3. The chemical-container and energy slots, the composite model, the `active` state and the GUI are
   slice 9's recorded deviations and still stand; everything else in *Gaps / deviations* and the
   earlier slices' gap lists still stands.

### `## Upstream defects fixed`

None found in this slice: the jar's eight `from_dust_smelting.json` files are consistent with its
dusts and ingots (bronze's is correctly dropped — this port has no bronze), the four `from_ingot`
rows are one-ingot-to-one-dust in both the jar and the regenerated table, and the 26.3 smelting data
reproduces exactly (163 rows from 73 recipes, unchanged by this slice).

### Deviations this slice records

- The four new crushing rows read `c:ingots/<m>`, expanded to this port's `ingot_<m>` — the only
  member the game has, exactly as the clump and dirty-dust expansions before them.
- The smelting sweep drives the *generated* rows (the 26.3 resources and the jar), not a hard-coded
  list, so the scenario and the tables cannot drift apart; `gen_smelting.py --check` keeps the
  committed table equal to the data, and the unit test pins 163 + 7.

Skills: superpowers/using-superpowers,brainstorming,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

### Changelog (0.2.12) — supersedes 0.2.11

> **0.2.12 — the smelting sweep and the four ingot → dust rows.** The Energized Smelter's table has
> been carried since slice 1 and never swept; now **every carried smelting row runs in a real
> machine**: `rows smelted: 163 of 163` for the vanilla table and `rows smelted: 7 of 7` for the jar's
> own dust → ingot rows, each asserted by its output id and count with the input consumed, and a
> dirt in a charged smelter holds its dirt and makes nothing. The Crusher gains the jar's four
> `c:ingots/<m>` → dust rows for lead, osmium, tin and uranium — `rows crushed: 156 of 156` (152
> before). Headline in game: a coal ore becomes coal, clay becomes terracotta and a tin dust becomes
> `mekanism:ingot_tin` for exactly 10,000 FE each; `SELFTEST=1` fails on the coal ore's own output
> (`output empty x0`), the unmodded game still cannot give the blocks, and the no-cable differential
> still passes. Package: **322 entries, 220,447 B**, sha256
> `0b20e8dbdfd9f5c82bd721305b8b883664b12a35864c1fbcc5588d7d18bfdb71`; `check` exit 0; `fits` `made
> for` at the pin and `fits` at `0b14f8a`; 131 tests, clippy `-D warnings` clean; in game `PASS` +
> `EXIT:0`, control `EXIT:1`, selftest `EXIT:1`, nocable `PASS` + `EXIT:0`, log gate 6/6.

## Slice 14 — the four metals' storage-block and nugget family (0.2.13, 2026-11-23)

### The scope authority, quoted

The gap line is this port's own, "Gaps after slice 13" item 1, and it is also `FINDINGS.md`'s
next-slice item 1 — the previous slice's own `## Next slice`:

> 1. **The four ingots still have no block, nugget or crafting recipes** (`ingot/from_block`,
>    `from_nuggets`, the nine-ingot block family) and the jar's `c:storage_blocks/<m>` art is not
>    carried: blocks are block-entity-free content and the natural next slice, with their loot tables
>    and the `dust/from_block`/`ingot/from_block` rows.

> 1. … Next: **the storage-block and nugget family for the four metals**
>    (`processing/<m>/storage_blocks/from_ingots.json`, `nugget/from_ingot.json`,
>    `ingot/from_block.json`, `ingot/from_nuggets.json` in the jar, plus the `c:storage_blocks/<m>` art)
>    — block-entity-free content with loot tables and shaped/shapeless recipes.

**Chosen: that family, and nothing else.** It is the whole of gap 1 that is implementable at this pin:
four storage blocks, four nuggets, their art, their loot, their vanilla tag memberships and every
crafting recipe the jar declares between blocks, ingots and nuggets. It fits the ledger's **`deep`**
row as the tier's **content half** — plain blocks and items on vanilla templates, no block entity, no
tick, no capability, no menu, no renderer — which is exactly the shape `horizon/docs/modpacks.md` asks
a `data`-shaped feature to take, and the shape the gap line named.

### What the jar's recipe set actually is (read, not assumed)

`data/mekanism/recipe/processing/<material>/…` in `Mekanism-1.21.1-10.7.19.85.jar`, all four metals
(lead, osmium, tin, uranium — the identical set modulo the material):

| file | type | shape | result |
|---|---|---|---|
| `storage_blocks/from_ingots.json` | `minecraft:crafting_shaped` | `###` / `#P#` / `###`, `#` = tag `c:ingots/<m>`, `P` = `mekanism:ingot_<m>` | `mekanism:block_<m>` ×1 |
| `ingot/from_block.json` | `minecraft:crafting_shapeless` | one `mekanism:block_<m>` | `mekanism:ingot_<m>` ×9 |
| `ingot/from_nuggets.json` | `minecraft:crafting_shaped` | `###` / `#P#` / `###`, `#` = tag `c:nuggets/<m>`, `P` = `mekanism:nugget_<m>` | `mekanism:ingot_<m>` ×1 |
| `nugget/from_ingot.json` | `minecraft:crafting_shapeless` | one `mekanism:ingot_<m>` | `mekanism:nugget_<m>` ×9 |

Lead, verbatim (the other three differ only in the material):

```json
{"type":"minecraft:crafting_shaped","category":"misc","key":{"#":{"tag":"c:ingots/lead"},"P":{"item":"mekanism:ingot_lead"}},"pattern":["###","#P#","###"],"result":{"count":1,"id":"mekanism:block_lead"}}
{"type":"minecraft:crafting_shapeless","category":"misc","ingredients":[{"item":"mekanism:block_lead"}],"result":{"count":9,"id":"mekanism:ingot_lead"}}
{"type":"minecraft:crafting_shaped","category":"misc","key":{"#":{"tag":"c:nuggets/lead"},"P":{"item":"mekanism:nugget_lead"}},"pattern":["###","#P#","###"],"result":{"count":1,"id":"mekanism:ingot_lead"}}
{"type":"minecraft:crafting_shapeless","category":"misc","ingredients":[{"item":"mekanism:ingot_lead"}],"result":{"count":9,"id":"mekanism:nugget_lead"}}
```

**Two rows that do not exist, and are therefore not carried** (the brief's "carry what exists"):

- **no `nugget/from_block`** — `grep -rl 'nugget_<m>' data/mekanism/recipe` finds only
  `nugget/from_ingot.json` and `ingot/from_nuggets.json` for each metal, so nine nuggets never come
  from a block;
- **no `dust/from_block`** — `find data -name 'from_block*'` has no dust row, and the only two
  recipes in the whole jar that name `mekanism:block_<m>` are the two above. The jar's `dust/from_ingot`
  row (one ingot → one dust, `mekanism:crushing`) is already in the Crusher's table since slice 13.

The jar's own item tags are shipped beside them and are what the recipes name:
`data/c/tags/item/{ingots,nuggets,storage_blocks}/<m>.json`, each `{"values":["mekanism:<kind>_<m>"]}` —
exact to carry, because this port registers the only member.

### What the jar says about the block and the nugget (upstream truth)

| value | source | port |
|---|---|---|
| osmium 7.5 hardness / 12 resistance | `BlockResourceInfo.java:10` (`OSMIUM("osmium", 7.5F, 12, …)`) | `data/mekanism/horizon/block/block_osmium.json` |
| tin 5 / 6 | `BlockResourceInfo.java:12` | `block_tin.json` |
| lead 5 / 9, uranium 5 / 9 | `BlockResourceInfo.java:14,16` | `block_lead.json`, `block_uranium.json` |
| `requiresCorrectToolForDrops()` and **no** `sound(...)` (so vanilla's default `STONE`) | `BlockResource.java:18` + `BlockResourceInfo.modifyProperties` | `"requires_tool": true`, `"sounds": "minecraft:stone"` |
| the block art | `assets/mekanism/models/block/storage/<m>.json` (`cube_all` over `mekanism:block/block_<m>`), `blockstates/block_<m>.json`, `models/item/block_<m>.json` | carried byte for byte |
| the nugget is a plain `Item` with the jar's own texture/model and "‹Metal› Nugget" | `assets/mekanism/models/item/nugget_<m>.json`, `lang/en_us.json` | item on `minecraft:gunpowder`, the jar's art and lang |
| `mineable/pickaxe`, `needs_stone_tool`, `beacon_base_blocks` list all four | `data/minecraft/tags/block/*.json` in the jar | `mineable/pickaxe` and `beacon_base_blocks` carried; `needs_stone_tool` **not** (the pin implements no tool-tier tag: `grep needs_stone_tool crates/**` is empty), recorded as a gap |

### The slice in the port's layers

- **`tools/carry_storage.py`** (new) derives 52 files from the jar and has `--check`: the 24 art
  files (models, blockstates, textures), the 12 `c:` tag files, and the **16 recipes translated to
  26.3's ingredient dialect and nothing else** — `{"item": x}`/`{"tag": x}` become a bare id and
  `#x` (slice 3's defect, which made every 1.21.1-shaped recipe unloadable). `--rows` reads the
  **committed** recipe and tag files and emits the grid each one declares for the in-game check.
- **Content** (authored): four `data/mekanism/horizon/block/block_<m>.json` declarations on
  `minecraft:iron_block` with the upstream numbers above, four `horizon/item/nugget_<m>.json` on
  `minecraft:gunpowder`, four `loot_table/blocks/block_<m>.json` (26.3's self-drop shape), eight lang
  keys, eight creative-tab entries, and the four blocks added to `mineable/pickaxe` plus the new
  `beacon_base_blocks` file.
- **`src/`** — **unchanged.** Nothing in this family is behaviour: the blocks are plain blocks, the
  nuggets plain items, and crafting is the engine's. The port's own gap line said it first ("blocks
  are block-entity-free content").
- **`tools/craft_family.py`** (new) crafts every row of `--rows` in a real table, asserting the
  result's id and count, that the stack reaches the inventory, that the grid emptied and that a
  counted ingredient is gone; `--control` runs the nine-ingot grid with dirt in the centre cell;
  `--selftest` inverts the nine-ingot row's assertion. The read of the grid goes through a guard that
  first proves the reply is the **crafting table's** menu (slot 200), because `ctl screen` otherwise
  answers the player's inventory menu and a "null result" there would be vacuous.

### Red → green

**The family's test is `tools/carry_storage.py --check`** (this slice changes no Rust, so there is no
cargo-level red to quote; AGENTS.md's "a job that touches no Rust" case). On the 0.2.12 tree
(`../_shared/evidence/mekanism/slice14-content-red.log`):

```
52 file(s) the jar carries are not in the package:
  missing assets/mekanism/blockstates/block_lead.json
  …
  missing data/mekanism/recipe/processing/uranium/storage_blocks/from_ingots.json
```

Then the files exist and it is green: `52 carried files match the jar` (`slice14-content-green.log`).

**The in-game red** is the flip of the newest family's own assertion: `SELFTEST=1` on the delivered
package (`../_shared/evidence/mekanism-e2e/e2e-selftest.log`):

```
FAIL: selftest: expected no result for block_lead from 9 ingot_lead, got mekanism:block_lead x1
FAIL: the storage-block and nugget recipe check failed
EXIT:1
```

An earlier selftest run failed on a later row instead (`nugget_uranium … got None`) because the flip
left its grid occupied and polluted the following crafts; the flip now closes its table and stops the
run, so the log names the flip's own row. That red is kept in the transcript above, not hidden.

### Coverage — every family this slice ships

| family | status | proof |
|---|---|---|
| the four storage blocks give, place and read back; an unknown id is refused | **tested** | A1: 19 blocks + 44 items give-able; A2: `19 blocks place and read back; an unknown id is refused` (probe at 15,64,26) |
| the four nuggets give and read back | **tested** | A1 (44 items) |
| the four blocks' loot tables drop the block | **tested** | B2: `19 blocks each dropped their own item`; U: `mekanism:block_lead broke into 1 of itself` (`ctl break` reply `.drops`) |
| **all 16 carried recipes** (block from 9 ingots, 9 ingots from a block, ingot from 9 nuggets, 9 nuggets from an ingot, ×4 metals), each crafted the way it declares | **tested** | U: `rows from the jar's storage-block and nugget recipes: 16`, then `craft PASS: all 16 carried storage-block and nugget recipes craft with their declared id and count, their grid empties and their ingredients are consumed` |
| the 3x3 recipes' tag-keyed cells actually resolve | **tested** | the four `block_<m> from 9 ingot_<m>` and four `ingot_<m> from 9 nugget_<m>` rows craft — with an unresolved tag the shaped recipe is rejected at load and the result slot stays empty; the game log holds **0** `invalid ingredient` lines on both the probe and the delivered leg |
| a wrong ingredient in the same grid makes nothing | **tested** | U control: `block_lead from 9 ingot_lead with dirt in the centre -> null`, `control PASS: eight ingots and a dirt make nothing` |
| the newest family's assertion can fail | **tested** | `SELFTEST=1` → the flip above, `EXIT:1` |
| `c:storage_blocks/<m>` and the `c:ingots`/`c:nuggets` tags for iron, gold and copper | **not ported** | only the four metals' three tag families are declared (the ones this family's recipes name); slice 11's gap 3 stands for the other materials |
| `needs_stone_tool` (a wooden pickaxe must not drop these blocks) | **blocked(pin implements no tool-tier tag)** | `grep -rn needs_stone_tool crates/` is empty at the pin, so the tag would be inert data; any pickaxe drops the block, recorded as a deviation |
| `dust/from_block`, `nugget/from_block` | **not ported — the jar has no such row** | see "What the jar's recipe set actually is"; inventing them would be a new shape |

### The ladder (one lease per step, `CARGO_INCREMENTAL=0`, no `--target-dir`)

| Step | Command (through the slot runner) | Result |
|---|---|---|
| the family's data test, RED first | `carry_storage.py --check` on the 0.2.12 tree | **52 missing files**, exit 1 (`slice14-content-red.log`) |
| the family's data test | `carry_storage.py --check` | `52 carried files match the jar`, exit 0 |
| tests | `cargo test --offline` (forwarded to the remote runner) | **131 passed**, 0 failed (`sdk-test.log`) |
| lints | `cargo clippy --all-targets --offline -- -D warnings` (forwarded) | exit 0, 0 warnings (`sdk-clippy.log`) |
| format | `cargo fmt --check` (forwarded) | clean (`sdk-fmt.log`) |
| recipe tables | `gen_{smelting,enriching,crushing,injecting,purifying,washing,crystallizing}.py --check` | 163 / 136 / 156 / 79 / 15 / 7 / 7 rows (`sdk-recipe-tables.log`) |
| carried art | `carry_{crystallizer,shards,ore_chain,storage}.py --check` | 52 files for this family, all the earlier ones green |
| recipe types | `python3 ports/tools/check-recipe-types.py mekanism` | `mekanism: ok` (`slice14-recipe-types.log`) |
| package | `rm -f Cargo.lock && cargo horizon-mod build` | `Built ./target/horizon-mod/mekanism.hmod` (`sdk-build.log`) |
| same package twice | the same again | **`cmp` identical** (`sdk-build-second.log`, `sdk-reproducible.txt`) |
| registry check | `cargo horizon-mod check mekanism.hmod` | `mekanism 0.2.13 (native-mod, format native-1/0a875da…/e59da90…, for 26.3)`, **241,323 B, SHA-256 `4b5163cd…b77382`**, exit 0 (`sdk-check.log`) |
| fits, the pin | `cargo horizon-mod fits mekanism.hmod --build 0a875da` | `0a875da  made for`, exit 0 (`sdk-fits.log`) |
| fits, **a different build** | `cargo horizon-mod fits mekanism.hmod --build 0b14f8a` | `0b14f8a  fits`, exit 0 (`sdk-fits.log`) |
| package gate | `python3 ports/tools/verify-sdk-package.py mekanism` | **1/1** (`387 entries`, no packed `Cargo.lock`) |
| archive shape | `unzip -l mekanism.hmod` | 387 files, no `Cargo.lock` (`sdk-entries.txt`) |
| launcher build | `ports/tools/launcher-game.sh build mekanism` | **`Compiling mekanism (1 of 1)`**, `native-0a875da-2e8eeedf8c96` (`slice14-launcher-build.log`) |

**No `native-*` tag carried this mod before the build**, checked twice
(`for d in …/versions/native-*; do [ -d "$d/horizon-native-mods/mekanism" ] && echo CARRIES; done` →
no output both times), so `Compiling mekanism (1 of 1)` and the new tag cannot be a reused binary.
(The launcher prunes native builds after an export, so `native-0a875da-2e8eeedf8c96` is no longer in
`…/versions/`; the exported game under `~/.cache/horizon-e2e/0a875da/mekanism/` is what the four legs
ran, and its ctl reports the same pin.)

### In-game evidence (`--offscreen`, the launcher build)

`ports/tools/launcher-game.sh run mekanism` → `PASS` + `EXIT:0`
(`../_shared/evidence/mekanism-e2e/e2e-package.log`), the new phase verbatim:

```
== U: slice 14's storage-block and nugget family in a real crafting table ==
  rows from the jar's storage-block and nugget recipes: 16
  block_lead from 9 ingot_lead -> {"count": 1, "item": "mekanism:block_lead", "slot": 200}
  ingot_lead x9 from block_lead -> {"count": 9, "item": "mekanism:ingot_lead", "slot": 200}
  ingot_lead from 9 nugget_lead -> {"count": 1, "item": "mekanism:ingot_lead", "slot": 200}
  nugget_lead x9 from ingot_lead -> {"count": 9, "item": "mekanism:nugget_lead", "slot": 200}
  … the same four rows for osmium, tin and uranium …
craft PASS: all 16 carried storage-block and nugget recipes craft with their declared id and count,
their grid empties and their ingredients are consumed
== control: dirt in the block_lead from 9 ingot_lead grid ==
  block_lead from 9 ingot_lead with dirt in the centre -> null
  control PASS: eight ingots and a dirt make nothing
== U: the placed block drops exactly one of itself ==
  mekanism:block_lead broke into 1 of itself
```

(One line per recipe is quoted from the log; the full sixteen are in it, and its `A2` line reads
`19 blocks place and read back; an unknown id is refused` while `B2` reads `19 blocks each dropped
their own item`.)

What the numbers prove: each recipe produced **exactly the declared id and count** (×1 for the two
3x3 rows, ×9 for the two shapeless ones), the grid emptied and the counted ingredient was gone, so
the ingredients really were consumed; the tag-keyed 3x3 rows only craft if `c:ingots/<m>` and
`c:nuggets/<m>` resolved; the same grid with **dirt** in the centre makes nothing, so the check
cannot pass on a table that crafts whatever it is handed; and the placed block broke into exactly one
of itself, i.e. its loot table dropped it in survival.

| leg | result | evidence |
|---|---|---|
| package (default) | **`PASS` + `EXIT:0`** | `e2e-package.log` |
| unmodded game (`GAME=$CONTROL_GAME CONTROL=0`) | **`FAIL: give mekanism:energized_smelter failed` + `EXIT:1`** | `e2e-control.log` |
| fail-capable (`SELFTEST=1`) | **`FAIL: selftest: expected no result for block_lead from 9 ingot_lead, got mekanism:block_lead x1` + `EXIT:1`** | `e2e-selftest.log` |
| differential (`NOCABLE=1`) | **`PASS` + `EXIT:0`** (no energy reaches the smelter or chamber; phase U still crafts 16/16) | `e2e-nocable.log` |
| log gate | `python3 ports/tools/check-e2e-logs.py mekanism-e2e --strict` | `logs=6 ok=6 missing-exit=0 bad-exit=0` (`slice14-log-gate.log`) |

Slices 1–13 are unchanged and still green in the same package leg: 156/156 crushing, 163/163 + 7/7
smelting, 136/136 enriching, 79/79 injecting, 15/15 purifying, 7/7 washing, 7/7 crystallizing, the
five factories, the menus, the save + relaunch.

### Harness facts this slice added

- **`ctl screen` answers the player's inventory menu when no screen is open.** A "the result slot is
  empty" assertion read from that reply is **vacuous** — it cost the first dirt control its meaning
  (the result slot 200 does not exist in the inventory menu, so it is always empty). Every read of the
  grid now goes through a guard that first proves the reply carries **slot 200**, the crafting table's
  result; if it does not, the run exits with `the crafting table is not open` instead of passing.
- **A phase that needs consumption or drops must set `gamemode survival` itself.** B1 ends in
  creative (a creative table returns the grid and a creative break drops nothing: the first run broke
  `block_lead` in **2 ticks** with `drops: {}`), so phase U sets survival at its start; the survival
  probe then dropped `{"mekanism:block_lead": 1}` from the same block with the same pickaxe — the
  differential that named the cause.
- **An early return in a sweep leaves its container state behind.** The first `SELFTEST=1` run's flip
  returned with nine ingots still in the grid, so a *later* row failed (`nugget_uranium … got None`)
  and the log did not name the flip. The flip now closes its table and stops the run, so the only
  `FAIL:` line is its own.

### Gaps after slice 14

1. **`needs_stone_tool`** (and every other `needs_*_tool` tag) is inert at this pin: no engine code
   reads it, so the four blocks drop to any pickaxe. Upstream gates them behind a stone pickaxe.
   Re-check when the engine implements tool tiers.
2. **The `c:` tags for the other materials are still undeclared** (slice 11's gap 3): the four metals'
   `c:ingots`, `c:nuggets` and `c:storage_blocks` now exist and are proven by the recipes; iron, gold
   and copper's own tags, and `c:clumps`/`c:dirty_dusts`/`c:dusts`, are not.
3. The raw storage blocks (`mekanism:block_raw_<m>`), the ores and the raw items remain unported —
   out of this family's scope; the jar's art for them is in the same `models/block/storage/` folder.
4. Everything else in *Gaps / deviations* and the earlier slices' gap lists still stands (the rest of
   Mekanism, the 129-of-322 enriching table, no pipes, the vanilla furnace GUI, the plain cube/cable
   models, the 4,000 FE cable call, no energy item, no `active` state, no config).

### `## Upstream defects fixed`

None found in this slice: the jar's four recipe shapes, the four `c:` tag files, the block
declarations' numbers and the loot tables are consistent with each other, and the one thing that
looked like a defect — the 3x3 rows putting the mod's own item in the centre beside a tag that holds
only that item — is deliberate upstream redundancy (it prefers the mod's ingot when another mod's
lead is also in the pack), so it is carried as written.

### Deviations this slice records

- **The recipes are the jar's, in 26.3's dialect.** `{"item": …}`/`{"tag": …}` are written as a bare
  id and `#tag`; nothing about the pattern, the key, the result or the count changed. This is the same
  translation slice 3 introduced for the five block recipes, and the game log shows 0
  `invalid ingredient` lines.
- **`c:ingots/<m>` and `c:nuggets/<m>` are declared for the four metals only**, because they are the
  tags the family's recipes name; the port's own items are their only members, which is exactly what
  the jar's files say.
- **The nuggets are plain items** on `minecraft:gunpowder` (stack 64) with the jar's art — no tool,
  armour or other behaviour, as the four metals' dusts and ingots before them.
- **`needs_stone_tool` is not carried** (see the coverage row): carrying a tag the engine ignores would
  claim a behaviour the port does not have.

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices (loaded for the slice; it changed no code because the slice adds none — it is the tier's content half, and the skill's `cargo fmt`/`clippy -D warnings`/`cargo test` hand-back checks ran as the unchanged regression gate)

### Changelog (0.2.13) — supersedes 0.2.12

> **0.2.13 — the four metals' storage blocks and nuggets.** `mekanism:block_{lead,osmium,tin,uranium}`
> and `mekanism:nugget_{lead,osmium,tin,uranium}` exist, with the jar's own models, blockstates,
> textures, names and tab entries and the upstream hardness/resistance per metal (osmium 7.5/12, lead
> and uranium 5/9, tin 5/6), self-drop loot and `mineable/pickaxe` + `beacon_base_blocks` membership.
> All **sixteen** of the jar's recipes between blocks, ingots and nuggets are carried — a 3x3 block
> from nine ingots and a 3x3 ingot from nine nuggets over the `c:ingots`/`c:nuggets` tags the port now
> declares, plus the shapeless nine-ingots-from-a-block and nine-nuggets-from-an-ingot rows — and every
> one of them is crafted in a real table in game: `craft PASS: all 16 carried storage-block and nugget
> recipes craft with their declared id and count, their grid empties and their ingredients are
> consumed`, while eight ingots and a dirt in the same grid make nothing, and the placed block breaks
> into exactly one of itself. The jar has no nugget-from-block and no dust-from-block row, so neither is
> invented. No Rust changed: this is the tier's content half — plain blocks, plain items and the engine's
> crafting. Package: **387 entries, 241,323 B**, sha256
> `4b5163cd96a7dcc53602f4de1ead2240e99534cd8fa182b37dd10317e2b77382`; `check` exit 0; `fits` `made for`
> at the pin and `fits` at `0b14f8a`; 131 tests, clippy `-D warnings` clean; in game `PASS` + `EXIT:0`,
> control `EXIT:1`, selftest `EXIT:1`, nocable `PASS` + `EXIT:0`, log gate 6/6.

## Slice 15 — the Chemical Dissolution Chamber (0.2.14, 2026-11-23)

### The scope authority, quoted

The gap line is this port's own, `FINDINGS.md`'s next-slice item 2 and the round-14 queue note:

> 2. **Ore-processing chain, remaining**: … the **Chemical Dissolution Chamber** (needs sulfuric acid
>    + an ore-shard family) and the **Chemical Oxidizer** (item → gas). The dissolution chamber is the
>    one the brief allowed as a stretch and is the next real machine; it needs `mekanism:sulfuric_acid`
>    (already a registered chemical) plus a per-material ore → slurry table.

**Chosen: that machine, and nothing else.** It closes the head of the ore chain: the washer,
crystallizer, injecting chamber, crusher and smelter already carry every step **after** the slurry,
and the chamber is the one machine that makes the slurry (and therefore the only thing that can feed
the washer from ore). It fits the ledger's **`deep`** row as the tier's **machine** shape that slices
5–9 already use: a block entity with saved state, a container, an insert-only energy buffer and two
chemical tanks in the block's own tick. No renderer, no GUI and no entity: the same shape as the
injection chamber (its closest sibling: `TileEntityAdvancedElectricMachine`'s constants, but the
chamber's own `BASE_TICKS_REQUIRED`).

### The upstream numbers, with the file that gives each

Read from upstream **tag `v1.21.1-10.7.19.85`** (commit `a00109e4856fd38b9c5b3dd7f22ce4a59cd65a80`,
the source of the installed jar) and from the jar's own data. Analysis only; the Rust is a clean-room
rewrite.

| value | source | port |
|---|---|---|
| **400 FE/t** | `common/config/UsageConfig.java:66` (`chemicalDissolutionChamber`, `400L`) | `DISSOLUTION_USAGE` |
| **160,000 FE** buffer | `common/config/StorageConfig.java:82-83` (`chemicalDissolutionChamber`, `160_000L, 1`) | `DISSOLUTION_CAPACITY` |
| **100 ticks** an operation (`5 * TICKS_PER_SECOND`), so **40,000 FE** each | `common/tile/machine/TileEntityChemicalDissolutionChamber.java:76` (`BASE_TICKS_REQUIRED`) | `DISSOLUTION_TICKS`, `DISSOLUTION_OPERATION` |
| **two 10,000-unit tanks** (acid in, slurry out) | `TileEntityChemicalDissolutionChamber.java:75` (`MAX_CHEMICAL = 10L * FluidType.BUCKET_VOLUME`) | `DISSOLUTION_TANK`, both handler slots |
| acid **per tick**, not per operation | the jar's `processing/<m>/slurry/dirty/from_ore.json`: `"per_tick_usage": true`, `"chemical_input": {"amount": 1, …}`; upstream reads it with `ItemStackConstantChemicalToObjectCachedRecipe.dissolution` (`TileEntityChemicalDissolutionChamber.createNewCachedRecipe`, `:176-183`) | 1 unit a tick → **100 units** an operation for an ore |
| output at the operation's **finish**: 1,000 units for an ore, 2,000 for 3 raw ore, 6,000 for a raw block | `from_ore.json`/`from_raw_ore.json`/`from_raw_block.json` (`"output": {"amount": …}`); `outputHandler.handleOutput` at `finishProcessing` | `DissolveRecipe::output_amount` |
| one item input slot; a 3.5/16 machine block | `getInitialInventory` (`inputSlot`), the `MachineBuilder.createMachine` family the other machines use | `dissolution_container` (1 slot), `mineable/pickaxe` |

The numbers are **not** the shared 200-tick machine's: this machine's operation is half as long, so
one operation is 40,000 FE and the 160,000 buffer holds exactly four (a fact the unit test pins).

### What the jar's recipe set actually is (read, not assumed)

`data/mekanism/recipe/**` holds **23** `mekanism:dissolution` recipes. Twelve are carried (9 files
expanded to 12 rows, because a vanilla ore tag has two 26.3 members) and eleven are not:

| family | files | rows | carried |
|---|---|---|---|
| `processing/{copper,gold,iron}/slurry/dirty/from_ore.json` | 3 | 6 (`c:ores/<m>` = stone + deepslate) | yes |
| `processing/{copper,gold,iron}/slurry/dirty/from_raw_ore.json` | 3 | 3 (`minecraft:raw_<m>`, 3 items) | yes |
| `processing/{copper,gold,iron}/slurry/dirty/from_raw_block.json` | 3 | 3 (`minecraft:raw_<m>_block`, 2 acid a tick) | yes |
| `processing/{lead,osmium,tin,uranium}/slurry/dirty/*.json` | 12 | 0 | **no**: 26.3 has no such ore, raw item or raw block, so the tag has no member |
| `processing/uranium/hydrofluoric_acid{,_from_block}.json` | 2 | 0 | **no**: its output is `mekanism:hydrofluoric_acid`, a gas, not a slurry this machine makes (upstream runs both through the same `ChemicalDissolutionRecipe` type) |

That is `tools/gen_dissolving.py`'s `23 recipes / 12 rows / 14 skipped` header;

### The slice in the port's layers

- **`tools/gen_dissolving.py`** (new): reads the jar's `mekanism:dissolution` files, expands the
  `c:` item tags to their 26.3 members (`TAGS`), drops a row whose slurry this port does not know,
  writes the Rust table between markers, and has `--check` (committed rows vs the jar, rustfmt-safe)
  and `--rows` (the table as JSON, which the in-game phase drives itself with, so scenario and table
  cannot drift).
- **`src/runtime.rs`** (pure, unit-tested): the constants above, `DissolveRecipe`,
  `dissolving::{recipe_for, rows, ROW_COUNT}`, `process_dissolve_tick` (energy + acid per tick, the
  item and the slurry at the finish, hold on no acid/energy/room, reset on an empty slot, an item
  with no row or too few items) and `dissolve_pull` (one tick's acid from a neighbour, never the
  operation's).
- **`src/support.rs`**: `DissolutionPart` (the tick), `DissolutionTanks` (two tanks answered through
  `mekanism:chemical`: tank 0 acid, fill only; tank 1 the dirty slurry, drain only), the one-slot
  container, the registration, the `/mekanism info` line, and **`pull_chemical` now asks every tank
  of a neighbour**, not just index 0 — the chamber's slurry is tank 1, and without that the washer
  beside it could never take the product (the washer/ crystallizer pulls had the same latent defect).
- **`tools/carry_dissolution.py`** (new): six files from the jar — four textures and the item model
  byte for byte, the block model **flattened** (a `neoforge:composite` of a cutout child and a
  translucent glass child, emitted as one `cutout` model, the crystallizer's recorded deviation) —
  with `--check`.
- **Content** (authored): the barrel-template block declaration (3.5 / 16, `requires_tool`, stone
  sounds), the self-drop loot table, a twelve-variant blockstate (the template's `facing`×`open`; the
  jar's block has `facing` only, the other machines' recorded deviation), eight lang keys, a creative
  tab entry, the shaped recipe in 26.3's dialect with the port's vanilla stand-ins (refined obsidian →
  obsidian, ultimate circuit → redstone; the two chemical tanks are this port's own), and the block
  added to `minecraft:mineable/pickaxe`.
- **`tools/check-block-tags.py`** (new): every declared block must be in `mineable/pickaxe` and have
  a loot table — see "Harness facts" for the defect it turns into a check.

### Red → green

**The family's Rust test, RED first.** Five `runtime::dissolution_tests` were written against an
empty generated table (`../_shared/evidence/mekanism/slice15-red.log`, verbatim):

```
---- runtime::dissolution_tests::every_carried_dissolution_row_is_the_jar_s stdout ----
thread '…' panicked at src/runtime.rs:6716:9:
assertion `left == right` failed: 6 ore rows (3 ores x 2 vanilla members) + 3 raw ore + 3 raw block
  left: 0
 right: 12
…
test result: FAILED. 132 passed; 5 failed; 0 ignored; 0 measured; 0 filtered out
error: test failed, to rerun pass `--lib`
```

Then `gen_dissolving.py` filled the table and the five passed: `140 passed; 0 failed`
(`sdk-test.log`). The table's other ten rows are pinned by the same test (`recipe_for` per item, the
count, the acid per tick, the slurry and its amount), so a generator change that drops or reshapes a
row fails the unit test even before the game.

**The in-game red** is the flip of the newest family's own assertion. Since slice 15 the flip has
**moved** to phase V (the notes' own slice-13 lesson: the flip moves with the newest family; phase U's
nine-ingot flip is no longer passed, and `craft_family.py`'s `SELFTEST` environment fallback was
removed so only an explicit `--selftest` inverts it). `SELFTEST=1` on the delivered package
(`../_shared/evidence/mekanism-e2e/e2e-selftest.log`):

```
FAIL: expected /mekanism info at 1,74,0 to say 'output empty 0/10000', got 'mekanism:chemical_dissolution_chamber: 120000/160000 FE, progress 0/100, input empty x0, acid empty 0/10000, output mekanism:dirty_iron 1000/10000'
EXIT:1
```

### Coverage — every family this slice ships

| family | status | proof |
|---|---|---|
| the chamber block: give, place, read back, unknown id refused | **tested** | A1 (20 blocks / 45 items), A2 `20 blocks place and read back; an unknown id is refused` |
| the block's loot table drops it (survival, correct tool) | **tested** | B2 `20 blocks each dropped their own item` |
| the carried shaped recipe (ITI/CXC/ITI over the port's items) | **tested** | B1 crafts 17/17 (`craft_check.py`), the new row quoted in the e2e log |
| its machine numbers (400 FE/t, 160,000 FE, 100 ticks, 40,000 FE an operation, two 10,000-unit tanks) | **tested** | unit tests + V1: `120000/160000 FE` after one operation |
| iron ore → 1,000 units of `dirty_iron` for 40,000 FE and **100** acid, the acid from a neighbour tank through `mekanism:chemical`, none kept in the machine | **tested** | V1 (transcript below): `output mekanism:dirty_iron 1000/10000`, `amount … 900` |
| the same saved state through `data get block` (`output_chemical`, `output_amount`, `acid_amount`) | **tested** | V1: `"mekanism:dirty_iron"`, `1000`, `0` |
| water in the machine's own acid tank: no progress, no FE spent, the readout unchanged | **tested** | V1 counterfactual: `160000/160000 FE, progress 0/100, … acid minecraft:water 1000/10000, output empty 0/10000` |
| an item with no row (dirt): nothing made, no FE spent, no acid siphoned | **tested** | V1 counterfactual: `160000/160000 FE … input minecraft:dirt x1`, neighbour still 1,000 |
| the product leaves through `mekanism:chemical` and the washer beside it washes it | **tested** | V2: washer `… output mekanism:clean_iron x1`, chamber tank 999 |
| **every carried recipe** (the other 11 rows: deepslate copper/gold/iron, raw ore ×3, raw block ×3) | **not swept in game yet** | carried and pinned by the unit test's exact table; the brief limited this slice to one phase and forbade a second full sweep, so the 12-row dissolution sweep is the recorded gap 1 below |
| the acid's own production (`mekanism:sulfuric_acid` as a gas, its item/bucket form, the Chemical Oxidizer/Infuser chain) | **not ported** | the chamber takes acid from a tank beside it; the port registers the id and this consumer, not the producers (gap 2) |
| upstream's acid-fill / chemical-drain / energy slots, its GUI, side config, upgrades, ejector, the `active` state and the composite model's translucent glass | **not ported** | the washer/crystallizer's recorded deviations (convenience slots, vanilla menu-less container), the model flattened to `cutout`, the template's unused `open` state stands in |

### The ladder (one lease per step, `CARGO_INCREMENTAL=0`, no `--target-dir`)

| Step | Command (through the slot runner) | Result |
|---|---|---|
| the family's tests, RED first | `cargo test --offline` on the empty table | **132 passed, 5 failed** (`slice15-red.log`) |
| tests | `cargo test --offline` | **140 passed**, 0 failed (`sdk-test.log`) |
| lints | `cargo clippy --all-targets --offline -- -D warnings` (local: the remote box formats its own copy) | exit 0, 0 warnings (`sdk-clippy.log`) |
| format | `cargo fmt` then `cargo fmt --check` (local) | clean (`sdk-fmt.log`) |
| recipe tables | the eight `gen_*.py --check` (`gen_smelting` with `--resources`) | 163 / 136 / 156 / 79 / 15 / 7 / 7 / **12** rows (`slice15-recipe-tables.log`) |
| carried art | `carry_dissolution.py` + the four earlier `carry_*.py --check` | 6 + 18 + 14 + 50 + 52 files match the jar (`slice15-carry.log`) |
| block tags | `python3 tools/check-block-tags.py` | `20 declared blocks are in mineable/pickaxe and have a loot table` (`slice15-block-tags.log`) |
| recipe types | `python3 ports/tools/check-recipe-types.py mekanism` | `mekanism: ok` (`slice15-recipe-types.log`) |
| package | `rm -f Cargo.lock && cargo horizon-mod build` | `Built ./target/horizon-mod/mekanism.hmod` (`sdk-build.log`) |
| same package twice | the same again | **`cmp` identical** (`sdk-build-second.log`, `sdk-reproducible.txt`) |
| registry check | `cargo horizon-mod check mekanism.hmod` | `mekanism 0.2.14 (native-mod, format native-1/0a875da…/e59da90…, for 26.3)`, **252,981 B, SHA-256 `2a755a80…70d3`**, exit 0 (`sdk-check.log`) |
| fits, the pin | `cargo horizon-mod fits mekanism.hmod --build 0a875da` | `0a875da  made for`, exit 0 (`sdk-fits.log`) |
| fits, **a different build** | `cargo horizon-mod fits mekanism.hmod --build 0b14f8a` | `0b14f8a  fits`, exit 0 (`sdk-fits.log`) |
| package gate | `python3 ports/tools/verify-sdk-package.py mekanism` | **1/1** (`397 entries`, no packed `Cargo.lock`, 140 tests) |
| archive shape | `unzip -l mekanism.hmod` | 397 files, no `Cargo.lock` |
| launcher build | `launcher-game.sh build mekanism` | **`Compiling mekanism (1 of 1)`**, `native-0a875da-2c6f9dbe7777` (`slice15-launcher-build.log`) |

**No `native-*` tag carried this mod before the final build**: the two earlier tags were deleted and
the check re-run (`for d in …/versions/native-*; do [ -d "$d/horizon-native-mods/mekanism" ] && echo
CARRIES; done` → no output), so `Compiling mekanism (1 of 1)` and the new tag cannot be a reused
binary. The four legs below therefore ran the **delivered bytes**: after the final `cargo
horizon-mod build`, `unzip -p mekanism.hmod <file>` and the exported
`~/.cache/horizon-e2e/0a875da/mekanism/horizon-native-mods/mekanism/<file>` are `sha256`-identical
for `src/runtime.rs`, `src/support.rs`, `src/lib.rs`, `horizon-mod.toml`, the pickaxe tag and the
chamber's loot table, and the exported manifest names 0.2.14.

### In-game evidence (`--offscreen`, the launcher build)

`ports/tools/launcher-game.sh run mekanism` → `PASS` + `EXIT:0`
(`../_shared/evidence/mekanism-e2e/e2e-package.log`), the new phases verbatim:

```
== V1: one iron ore dissolves into 1,000 units of dirty_iron for 40,000 FE and exactly 100 acid ==
  rows from the jar's mekanism:dissolution data: 12
  minecraft:iron_ore: 1 acid a tick x 100 ticks = 100, -> 1000 mekanism:dirty_iron
  chemical insert 1000 mekanism:sulfuric_acid 0 74 0: chemical: inserted 1000 mekanism:sulfuric_acid into mekanism:basic_chemical_tank (1000/64000)
  info(1,74,0): mekanism:chemical_dissolution_chamber: 0/160000 FE, progress 0/100, input minecraft:iron_ore x1, acid empty 0/10000, output empty 0/10000
  info(1,74,0): mekanism:chemical_dissolution_chamber: 120000/160000 FE, progress 0/100, input empty x0, acid empty 0/10000, output mekanism:dirty_iron 1000/10000
  energy(1,74,0): 120000
  data get block 1 74 0 output_chemical: 1, 74, 0 has the following block data: "mekanism:dirty_iron"
  data get block 1 74 0 output_amount: 1, 74, 0 has the following block data: 1000
  data get block 1 74 0 acid_amount: 1, 74, 0 has the following block data: 0
  chemical read 0 74 0: chemical: mekanism:basic_chemical_tank holds mekanism:sulfuric_acid 900/64000 (answered by mekanism)
  data get block 0 74 0 amount: 0, 74, 0 has the following block data: 900
  info(4,74,0): mekanism:chemical_dissolution_chamber: 160000/160000 FE, progress 0/100, input minecraft:iron_ore x1, acid minecraft:water 1000/10000, output empty 0/10000
  energy(4,74,0): 160000
  info(6,74,0): mekanism:chemical_dissolution_chamber: 160000/160000 FE, progress 0/100, input minecraft:dirt x1, acid empty 0/10000, output empty 0/10000
  energy(6,74,0): 160000
  chemical read 5 74 0: chemical: mekanism:basic_chemical_tank holds mekanism:sulfuric_acid 1000/64000 (answered by mekanism)
== V2: the washer beside the chamber takes the slurry the chamber made ==
  fluid insert 1000 2 74 0: fluid: inserted 1000 minecraft:water into mekanism:chemical_washer (1000/10000)
  info(2,74,0): mekanism:chemical_washer: 0/80000 FE, progress 0/200, water 995/10000 mB, input empty x0, output mekanism:clean_iron x1
  data get block 1 74 0 output_amount: 1, 74, 0 has the following block data: 999
```

What the numbers prove: one iron ore left the slot, the whole 100 ticks cost exactly 40,000 FE
(160,000 → 120,000), the neighbour tank fell by exactly the 100 units the per-tick recipe spends
(1,000 → 900), the chamber kept none of the acid, and its own second tank holds the jar's 1,000 units
of `dirty_iron`; **water** in that same tank makes no progress and spends no FE, and a **dirt** in
the slot makes nothing and does not even siphon the acid beside it; and the washer beside it took one
unit of the chamber's slurry **through `mekanism:chemical`** (from the chamber's second tank) and
finished one clean-slurry row.

| leg | result | evidence |
|---|---|---|
| package (default) | **`PASS` + `EXIT:0`** | `e2e-package.log` |
| unmodded game (`GAME=$CONTROL_GAME CONTROL=0`) | **`FAIL: give mekanism:energized_smelter failed` + `EXIT:1`** | `e2e-control.log` |
| fail-capable (`SELFTEST=1`) | **`FAIL: expected … at 1,74,0 to say 'output empty 0/10000', got '… output mekanism:dirty_iron 1000/10000'` + `EXIT:1`** | `e2e-selftest.log` |
| differential (`NOCABLE=1`) | **`PASS` + `EXIT:0`** (no energy reaches the smelter or chamber; phase V still dissolves and washes) | `e2e-nocable.log` |
| log gate | `python3 ports/tools/check-e2e-logs.py mekanism-e2e --strict` | `logs=6 ok=6 missing-exit=0 bad-exit=0` (`slice15-log-gate.log`) |

Slices 1–14 are unchanged and still green in the same package leg: 156/156 crushing, 163/163 + 7/7
smelting, 136/136 enriching, 79/79 injecting, 15/15 purifying, 7/7 washing, 7/7 crystallizing, the
five factories, the menus, the save + relaunch, and all 16 storage-block and nugget recipes.

### Harness facts this slice added

- **A `requires_tool` block missing from `mineable/pickaxe` breaks without dropping — and nothing
  else says so.** The new block dropped nothing in B2 while the injection chamber beside it dropped
  itself. The isolating probe (a throw-away script, removed after the finding) placed each block,
  switched to survival with an iron pickaxe and broke it: the new block `"drops":{}`, the neighbour
  `{"mekanism:chemical_injection_chamber":1}`; `/loot give @s mine <pos>` gave the dissolve chamber,
  so the **loot table was fine** and the drop gate was `Items::correct_for_drops` +
  `player_destroy_block`'s `harvest = !requires_tool || correct_for_drops(held, name)` — i.e. the
  pickaxe's `mineable/pickaxe` rule. The fix is the tag member; the class fix is
  `tools/check-block-tags.py`, which fails on a declared block that is not in the tag or has no loot
  table (run in the ladder, and proven able to fail by removing the member from a copy).
- **The selftest's flip has to move with the newest family.** `SELFTEST=1` still failed on phase U's
  nine-ingot row (slice 14's flip) and never reached phase V. `craft_family.py` read `SELFTEST` from
  the environment as a default; the e2e now passes `--selftest` only deliberately, and phase V owns
  the flip.
- **`/data merge block` puts a chemical the capability refuses (water) into a tank's saved data**, so
  the "water in the tank" counterfactual is real: the machine's own tank reads
  `acid minecraft:water 1000/10000` and the tick holds at `NoChemical`.
- **`pull_chemical` had to ask every tank.** The chamber's slurry is tank 1 of a two-tank handler; a
  pull that only asked index 0 could never take it. The washer's and crystallizer's pulls had the
  same latent gap (a washer can now feed a crystallizer beside it through the capability).

### Gaps after slice 15

1. **The 12-row dissolution sweep.** Only the iron-ore row is proven in game; the other eleven rows
   (deepslate copper/gold/iron, the three raw ores at 3 items, the three raw blocks at 2 acid a tick)
   are carried and pinned by the unit test, but a real-machine sweep is the parity debt this slice's
   brief deferred ("add only this family's phase … do not add a second full sweep").
2. **The acid chain.** `mekanism:sulfuric_acid` is a registered id and this machine consumes it, but
   nothing in the port *makes* it: upstream's Chemical Oxidizer (sulfur → sulfur dioxide) and
   Chemical Infuser are unported, and the chemical has no item/bucket form, so the e2e fills a tank
   through `/mekanism chemical insert`.
3. **Upstream's convenience slots and GUI** (the acid-fill slot, the chemical-drain slot, the energy
   slot, the real screen), the `active` state, side configuration, upgrades, the ejector and the
   translucent glass of the composite model are not carried (the washer/crystallizer's deviations).
4. The `c:` item tags, the raw storage blocks and ores, the composite client model and the remaining
   Mekanism machines stand as the earlier slices' gaps; everything in *Gaps / deviations* and the
   earlier slices' lists still stands.

### `## Upstream defects fixed`

None found in this slice: the jar's 21 slurry rows are consistent with its own slurry register and
the 26.3 items (the raw-block rows' 2-acid-a-tick is deliberate — a raw block makes 6,000 units for
200 acid, the same 1:10 ratio as an ore's 1,000 for 100), and the two `hydrofluoric_acid` rows are the
same recipe type producing a **gas**, which the chamber's two-tank slurry shape cannot express; they
are dropped and printed rather than forced into a slurry tank.

### Deviations this slice records

- **The acid is pulled from a neighbour, per tick.** Upstream fills the tank through automation and
  the machine runs from its buffer; the port ships no pipes, so the chamber draws one tick's acid
  from an adjacent `mekanism:chemical` handler — and only when it could complete an operation (item,
  room for the batch, energy). The gas machines' and washer's recorded deviation, and the e2e's
  `900` proves the draw is exactly the operation's spend.
- **The output tank is tank 1 of the handler** and reachable only by a drain (upstream's
  `BasicChemicalTank.output`); the acid tank is tank 0 and fill-only.
- **The block model is flattened** from the jar's composite to one `cutout` model (the glass draws
  cutout), and the blockstate is the barrel template's `facing`×`open` while the jar has `facing`
  only — the crystallizer's and the other machines' recorded deviations.
- **The shaped recipe uses vanilla stand-ins** (obsidian, redstone, iron block) for the three tags
  this port does not register, and the port's own `mekanism:basic_chemical_tank` for the jar's tank;
  the pattern `ITI/CXC/ITI` is the jar's.
- **`mineable/pickaxe` is declared for the new block**, because the engine's drop gate needs it
  (see "Harness facts"); `needs_stone_tool` is still not declared (slice 14's pin gap).

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

### Changelog (0.2.14) — supersedes 0.2.13

> **0.2.14 — the Chemical Dissolution Chamber.** The head of the ore chain exists:
> `mekanism:chemical_dissolution_chamber` turns an ore and sulfuric acid into dirty slurry. It is the
> jar's own machine — **400 FE/t, 100 ticks and 40,000 FE an operation, a 160,000 FE buffer and two
> 10,000-unit tanks**, one ore slot — and every one of the jar's dissolution rows spends its acid
> **per tick** (100 units an operation for an ore), drawn from a tank beside it through
> `mekanism:chemical` and kept nowhere. **Twelve** of the jar's 23 `mekanism:dissolution` recipes are
> carried (the three 26.3 ores in their stone and deepslate forms, their raw ores at three items and
> their raw blocks at 6,000 units); the nine lead/osmium/tin/uranium rows have no 26.3 ore and the
> two hydrofluoric-acid rows are a gas, so they are dropped and printed. In game: one iron ore
> becomes exactly 1,000 units of `dirty_iron` for 40,000 FE while the neighbour tank falls 1,000 →
> 900, water in the machine's own tank makes no progress and spends no FE, a dirt in the slot makes
> nothing and draws no acid, and the washer beside it takes one unit of that slurry through the
> capability and finishes one `clean_iron` row. `pull_chemical` now asks every tank of a neighbour,
> so a machine can take a product from a two-tank handler; `tools/check-block-tags.py` guards the
> `mineable/pickaxe` + loot-table pair whose absence made the first build's block drop nothing.
> Package: **397 entries, 252,981 B**, sha256
> `2a755a80b3945bb98db9fa8cd3ed9638401509c1722b427f353cab3b46d870d3`; `check` exit 0; `fits` `made
> for` at the pin and `fits` at `0b14f8a`; 140 tests, clippy `-D warnings` clean; in game `PASS` +
> `EXIT:0`, control `EXIT:1`, selftest `EXIT:1`, nocable `PASS` + `EXIT:0`, log gate 6/6.

## Slice 16 — the 12-row dissolution sweep (0.2.15, 2026-11-24)

### The scope authority, quoted

This is the parity debt the last slice recorded, verbatim from *Gaps after slice 15* item 1:

> **The 12-row dissolution sweep.** Only the iron-ore row is proven in game; the other eleven rows
> (deepslate copper/gold/iron, the three raw ores at 3 items, the three raw blocks at 2 acid a tick)
> are carried and pinned by the unit test, but a real-machine sweep is the parity debt this slice's
> brief deferred ("add only this family's phase … do not add a second full sweep").

**Chosen: that sweep, and nothing else.** It closes the last parity gap of the dissolution family
without a new code shape: it uses the sweep-tool pattern of `tools/crush_sweep.py` and
`tools/wash_sweep.py` over `gen_dissolving.py --rows`, one tank + chamber pair per row. It stays in
the ledger's **`deep`** tier as the machine-shape proof of the slice-15 chamber (no renderer, entity
or GUI), and it is one sweep of the 12 carried rows — not a second full sweep of any other family.

### The slice in the port's layers

- **`tools/dissolve_sweep.py`** (new): for each row, place a tank and insert `100 × acid_per_tick`
  sulfuric acid through `mekanism:chemical`; place the chamber, insert the row's item count, and
  assert its parsed `/mekanism info` **sees the input before charging** (an id that does not resolve
  is reported by name, never skipped); charge 160,000 FE, wait 120 ticks, then assert the parsed
  info says `input empty x0`, `output <slurry> <amount>/10000` and `120000/160000 FE`, and that the
  source tank holds `1000 − 100 × acid_per_tick`. The output chemical and amount are cross-read
  from the block entity's saved data. `SELFTEST` flips the deepslate-iron row's expected output;
  `--control` runs the dirt no-row case.
- **`tools/e2e.sh`** phase V3 runs the control and the 12-row sweep in the same game leg, with the
  rows read from the generator the Rust table is built from.
- **No Rust and no content change.** The product edits are the version strings in
  `horizon-mod.toml` and `Cargo.toml`; the sweep is harness/evidence, not shipped code.

### Red → green

TDD's assertion came first: the sweep tool's four per-row checks and its dirt control were written
before any game leg, with the pre-spend input resolution check guarding against a row that silently
fails to resolve. The fail-capable red is the counterfactual — `SELFTEST=1` flips the deepslate-iron
row's expected output to another real slurry (`mekanism:dirty_copper`), so the run must fail on the
`dirty_iron` the chamber really made. Verbatim red (`../_shared/evidence/mekanism-e2e/e2e-selftest.log`):

```
FAIL: minecraft:deepslate_iron_ore: expected 'output mekanism:dirty_copper 1000/10000', got 'mekanism:chemical_dissolution_chamber: 120000/160000 FE, progress 0/100, input empty x0, acid empty 0/10000, output mekanism:dirty_iron 1000/10000'
EXIT:1
```

The 12 observed rows are the table in `VALIDATION.md` §0.2.15 and the green transcript in
`e2e-package.log`.

### Coverage — every family this slice ships

| family | status | proof |
|---|---|---|
| **all 12 carried dissolution rows** (6 ore, 3 raw ore at 3 items, 3 raw block at 2 acid/tick) | **tested** | V3 `rows dissolved: 12 of 12`, each with its input consumed, output id and amount, 40,000 FE spent and the source tank short exactly its acid (`sweep PASS`) |
| the dirt no-row control | **tested** | V3 `control PASS`: `input minecraft:dirt x1`, `160000/160000 FE`, source tank unchanged at 1000 |
| the deepslate-iron row's assertion can fail | **tested** | `SELFTEST=1` flips its expected output and the leg fails on the real `dirty_iron`, `EXIT:1` |
| the other families (crushing, smelting, enriching, injecting, purifying, washing, crystallizing, factories, storage/nugget recipes, chain, persistence, capability) | **tested (unchanged)** | the same package leg still prints every earlier sweep's PASS line |
| acid production (Chemical Oxidizer/Infuser, acid item/bucket) | **not ported** | unchanged gap 2: the chamber consumes a registered acid id filled through the harness |

### The ladder

| Step | Command (through the slot runner) | Result |
|---|---|---|
| tests | `cargo test --offline` (forwarded) | **140 passed**, 0 failed (`sdk-test.log`) |
| lints | `cargo clippy --all-targets --offline -- -D warnings` (forwarded) | exit 0, 0 warnings (`sdk-clippy.log`) |
| format | `cargo fmt --check` (forwarded) | clean (`sdk-fmt.log`) |
| recipe tables + carries + tags | the eight `gen_*.py --check` (smelting with `--resources`), five `carry_*.py --check`, `check-block-tags.py`, `check-recipe-types.py mekanism` | 163 / 136 / 156 / 79 / 15 / 7 / 7 / 12 rows; 6+18+14+50+52 carried files; 20 blocks; `mekanism: ok` (`slice16-checks.log`) |
| package, twice | `rm -f Cargo.lock && cargo horizon-mod build` (forwarded) | **252,978 B**, `cmp` identical, sha256 `00dad1ba440a51a5a2a3d356b310d6859c5e2ae3c20470c925728506b1c40c96` (`sdk-build.log`, `sdk-build-second.log`, `sdk-reproducible.txt`) |
| registry check | `cargo horizon-mod check mekanism.hmod` (forwarded) | `mekanism 0.2.15 (native-mod, format native-1/0a875da…/e59da90…, for 26.3)`, 397 entries (`sdk-check.log`) |
| fits, the pin | `cargo horizon-mod fits … --build 0a875da` (forwarded) | `0a875da  made for`, exit 0 (`sdk-fits.log`) |
| fits, a different build | `cargo horizon-mod fits … --build 0b14f8a` (forwarded) | `0b14f8a  fits`, exit 0 (`sdk-fits.log`) |

E2E rows are filled from the final game leg in `VALIDATION.md` §0.2.15.

### Harness facts this slice added

- The first sweep run filled each source tank with only the **operation's** acid (100, or 200 for a
  raw block) but asserted the orchestrator's `1000 − 100 × acid_per_tick` remainder. The game reported
  `source tank 0, expected 900` for all twelve rows even though every chamber made its correct slurry:
  the tank must start at **1,000**, as slice 15's V1 does. The tool now inserts 1,000 and the same leg
  passed with 900 / 800 observed.
- A pre-spend `/mekanism info` read checks `input <item> x<count>` before energy is charged, so a row
  whose item id does not resolve is reported by name (`row silently failed to resolve`) rather than
  counted as a pass.
- On two full legs the game throttled the `[CHAT] chemical:` answer to V1's acid insert past the
  reply window while the insert itself landed (proved by a bounded probe: saved `amount: 1000` and the
  correct reply line). V1 now asserts the tank's saved `amount` with a retry only while it is still 0,
  and `chem_once`/`fluid_once` no longer return a stale line after a timeout.
- The full script's older timing assertions tripped twice under a loaded slot queue before phase V3
  (an enriching-sweep block read, a smelter's progress still at 91/200, a dropped ctl socket). The new
  family was therefore also proven in its own bounded leg, `tools/e2e-sweep.sh`, which launches the
  same game and runs only the control + 12 rows.

### Gaps after slice 16

1. The acid chain (slice 15's gap 2) is unchanged: `mekanism:sulfuric_acid` is a registered id the
   chamber consumes, but nothing in the port makes it (Chemical Oxidizer/Infuser, acid item/bucket
   unported).
2. Upstream's convenience slots and GUI, `active` state, side config, upgrades, ejector and the
   composite model's translucent glass remain the earlier slices' recorded deviations.
3. The remaining Mekanism machines and the earlier slices' gaps stand as recorded.

### `## Upstream defects fixed`

None found. The sweep added evidence only; the jar's 12 rows and the port's generated table agree.

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

### Changelog (0.2.15) — supersedes 0.2.14

> **0.2.15 — the 12-row dissolution sweep.** No Rust or content change: the product is 0.2.14's
> chamber and carried table, and the only product edit is the version string in the two manifests.
> The parity debt is closed in game: every one of the jar's twelve dissolution rows runs in a real
> chamber with its declared item count and per-tick acid, the input consumed, exactly 40,000 FE
> spent, the declared slurry and amount in the output tank, and the source tank short exactly the
> operation's acid; a dirt no-row control keeps its slot, spends nothing and draws no acid, and
> `SELFTEST=1` fails on the deepslate-iron row's real output. Package: **397 entries, 252,978 B**,
> sha256 `00dad1ba…0c96`; `check` exit 0; `fits` `made for` at the pin and `fits` at `0b14f8a`;
> 140 tests, clippy `-D warnings` clean; full game leg `PASS` + `EXIT:0`, control `EXIT:1`, bounded
> selftest `EXIT:1` on the deepslate flip, nocable `PASS` + `EXIT:0`, bounded sweep `PASS` + `EXIT:0`,
> log gate 7/7.

## Slice 17 — the acid chain head (0.2.15, 2026-11-24)

### The scope authority, quoted

This is gap 1 of *Gaps after slice 16*, itself slice 15's gap 2, verbatim:

> **The acid chain.** `mekanism:sulfuric_acid` is a registered id and this machine consumes it,
> but nothing in the port *makes* it: upstream's Chemical Oxidizer (sulfur → sulfur dioxide) and
> Chemical Infuser are unported, and the chemical has no item/bucket form, so the e2e fills a tank
> through `/mekanism chemical insert`.

**Chosen: the Chemical Oxidizer and the Chemical Infuser's two acid rows, and nothing else.** They
are the head of the chain the dissolution chamber already consumes, and they fit the ledger's
**deep** tier as the machine shape already proven in this port: a block entity with its own saved
state, an insert-only energy buffer, a chemical-capability handler, and its energy/chemistry
balance in its own tick — no entity, renderer, dimension or new vanilla hook. The surface the job
needs was verified in the source before any code: `mekanism:chemical` is a published
`CapabilityKey` (`src/chemical.rs:61`), the Basic Chemical Tank is 64,000 units
(`runtime::TANK_CAPACITY`, `src/runtime.rs:2063`), and the gas machines' neighbour-pull pattern is
in `support::pull_chemical`. None was missing, so this slice did not stop as `blocked(...)`.

### What the jar and the upstream source say (numbers with their files)

| value | source | port |
|---|---|---|
| oxidizer **200 FE/t** | `UsageConfig.java:67`, `chemicalOxidizer = 200L` | `OXIDIZER_USAGE = 200` |
| oxidizer **80,000 FE** | `StorageConfig.java:85-86`, `chemicalOxidizer = 80_000L, 1` | `OXIDIZER_CAPACITY = 80_000` |
| oxidizer **100 ticks** = 20,000 FE | `TileEntityChemicalOxidizer.BASE_TICKS_REQUIRED = 5 * TICKS_PER_SECOND` | `OXIDIZER_OPERATION = {100, 200}` |
| oxidizer **10,000-unit** gas tank | `TileEntityChemicalOxidizer.MAX_GAS = 10 * FluidType.BUCKET_VOLUME` | `OXIDIZER_TANK = 10_000` |
| sulfur row: 1 `c:dusts/sulfur` → **100 SO2** | jar `data/mekanism/recipe/oxidizing/sulfur_dioxide.json` | `gen_oxidizing.py` → `oxidizing::TABLE` (1 of 25 rows) |
| infuser **200 FE/t** | `UsageConfig.java:68`, `chemicalInfuser = 200L` | `INFUSER_USAGE = 200` |
| infuser **80,000 FE** | `StorageConfig.java:87-88`, `chemicalInfuser = 80_000L, 1` | `INFUSER_CAPACITY = 80_000` |
| infuser **one tick** per operation | `TileEntityChemicalInfuser` never calls `setRequiredTicks`; `CachedRecipe.java` defaults to 1 | `INFUSER_OPERATION = {1, 200}` |
| infuser **three 10,000-unit** tanks | `TileEntityChemicalInfuser.MAX_GAS = 10 * BUCKET_VOLUME` (left, right, centre) | `INFUSER_TANK = 10_000` ×3 |
| 1 O2 + 2 SO2 → 2 SO3 | jar `data/mekanism/recipe/chemical_infusing/sulfur_trioxide.json` | `gen_infusing.py` → row 1 |
| 1 SO3 + 1 water vapour → 1 H2SO4 | jar `data/mekanism/recipe/chemical_infusing/sulfuric_acid.json` | `gen_infusing.py` → row 2 |

The jar's other two infusing rows (`hydrogen_chloride`, the uranium `sulfuric_acid.json` that makes
`uranium_hexafluoride`) and its other 24 oxidizing rows name items or have no consumer in this
slice; they are dropped and printed by the generators rather than carried as dead data.

### Red → green

The five family tests were written first and ran red on the missing API
(`../_shared/evidence/mekanism/slice17-unit-red.log`):

```
error[E0425]: cannot find value `SULFUR_DIOXIDE` in this scope
...
error: could not compile `mekanism` (lib test) due to 68 previous errors
```

Then the two generators filled the tables and the runtime rules, the two Parts and their three
capability handlers made the whole crate green: **145 passed** (was 140; +5 `runtime::acid_tests`).

### The ladder

| Step | Command | Result |
|---|---|---|
| family tests RED | `cargo test --offline acid_tests` | **68 errors** (`slice17-unit-red.log`) |
| tests | `cargo test --offline` | **145 passed**, 0 failed (`sdk-test.log`) |
| lints | `cargo clippy --all-targets -- -D warnings` | exit 0, 0 warnings (`sdk-clippy.log`) |
| format | `cargo fmt --check` | clean (`sdk-fmt.log`) |
| recipe tables / art / tags | the ten `gen_*.py --check`, six `carry_*.py --check`, `check-block-tags.py`, `check-recipe-types.py mekanism` | 163 / 136 / 156 / 79 / 15 / 7 / 7 / 12 / **1** / **2** rows; 6+18+14+50+52+**11** carried files; **22** blocks; `mekanism: ok` |
| package, twice | `rm -f Cargo.lock && cargo horizon-mod build` | **269,801 B**, `cmp` identical, sha256 `d192d1529d48ec184ea1b244e3a612043841e7c89799ad4980e6c0fac704f25f` (`sdk-build.log`, `sdk-build-second.log`, `sdk-reproducible.txt`) |
| registry check | `cargo horizon-mod check mekanism.hmod` | `mekanism 0.2.15 (native-mod, format native-1/0a875da…/e59da90…, for 26.3)`, **415 entries** (`sdk-check-and-fits.log`) |
| fits, the pin | `cargo horizon-mod fits … --build 0a875da` | `0a875da  made for`, exit 0 (`sdk-check-and-fits.log`) |
| fits, a different build | `cargo horizon-mod fits … --build 0b14f8a` | `0b14f8a  fits`, exit 0 — the run that proves something |
| package gate | `python3 ports/tools/verify-sdk-package.py mekanism` | **1/1** (415 entries, no packed `Cargo.lock`, package matches the tree, 145 tests, clippy 0, R9 clean) |
| launcher build | `launcher-game.sh build mekanism` after removing the stale `native-*` tag (checked twice) | `Compiling mekanism (1 of 1)`, `native-0a875da-94ee0f0bd3f0` (`slice17-launcher-build.log`) |
| full package leg | `build-slot.sh run --step e2e -- bash tools/e2e.sh` | **`PASS` + `EXIT:0`** (`../_shared/evidence/mekanism-e2e/e2e-package.log`), every earlier sweep and phase W green |
| unmodded game | `GAME=$CONTROL_GAME CONTROL=0 tools/e2e.sh` | **`FAIL: give mekanism:energized_smelter failed` + `EXIT:1`** (`e2e-control.log`) |
| differential | `NOCABLE=1 tools/e2e.sh` | **`PASS` + `EXIT:0`** (`e2e-nocable.log`) |
| log gate | `python3 ports/tools/check-e2e-logs.py mekanism-e2e --strict` | `logs=9  ok=9  missing-exit=0  bad-exit=0` |

### In-game proof (`tools/acid_chain.py`, `--offscreen`, `E2E_TMP` on the scratch volume)

The bounded leg's four phases, quoted verbatim from `../_shared/evidence/mekanism-e2e/e2e-acid.log`:

```
== A: one sulfur dust oxidizes into 100 SO2 for 20,000 FE ==
  info(12, 76, 8): mekanism:chemical_oxidizer: 60000/80000 FE, progress 0/100, input empty x0, output empty 0/10000
  chemical read (12, 77, 8): chemical: mekanism:basic_chemical_tank holds mekanism:sulfur_dioxide 100/64000 (answered by mekanism)
== B: SO2 + oxygen infuses into SO3 for 200 FE a tick ==
  info(12, 78, 8): mekanism:chemical_infuser: 70000/80000 FE, progress 0/1, left mekanism:oxygen 1/10000, right empty 0/10000, output mekanism:sulfur_trioxide 100/10000
  data get block (12, 77, 8) amount: 0
== C: SO3 + water vapour infuses into sulfuric acid ==
  chemical read (11, 79, 8): chemical: mekanism:basic_chemical_tank holds mekanism:sulfuric_acid 100/64000 (answered by mekanism)
  data get block (11, 79, 8) amount: 100
  data get block (13, 79, 8) amount: 899
== D: the locally made acid dissolves an iron ore into dirty iron ==
  info(10, 79, 8): mekanism:chemical_dissolution_chamber: 120000/160000 FE, progress 0/100, input empty x0, acid empty 0/10000, output mekanism:dirty_iron 1000/10000
  data get block (11, 79, 8) amount: 0
PASS: sulfur dust oxidized to SO2, SO2 and oxygen infused to SO3, SO3 and water vapour infused to locally made sulfuric acid, and that acid dissolved an iron ore into 1000 units of dirty iron; the sulfurless control made no gas and spent no FE
EXIT:0
```

What the numbers prove: one dust spent exactly 20,000 FE (80,000 → 60,000) and put exactly 100 SO2
in the neighbour's 64,000-unit tank; the first infuser spent 50 × 200 FE and 100 SO2 (the source
tank 100 → 0) plus 51 oxygen (50 spent, one held in its own tank) to make 100 SO3; the second spent
100 × 200 FE and 100 vapour (one more held) to make 100 locally sourced acid in another 64,000
tank; and that acid — not a harness insert — fell 100 → 0 while the chamber spent 40,000 FE and
made 1,000 units of dirty iron. A dirt in an otherwise identical charged oxidizer made no gas and
spent no FE. `SELFTEST=acid` flips the acid tank's expected amount to 999 and the leg fails verbatim
(`e2e-acid-selftest.log`):

```
FAIL: acid tank: expected mekanism:sulfuric_acid 999/64000 in 'chemical: mekanism:basic_chemical_tank holds mekanism:sulfuric_acid 100/64000 (answered by mekanism)'
EXIT:1
```

### Coverage — every family this slice ships

| family | status | proof |
|---|---|---|
| the Chemical Oxidizer's block, 20,000 FE operation, 80,000 FE buffer, 10,000-unit gas tank | **tested** | A: `60000/80000 FE`, dust consumed, neighbour `sulfur_dioxide 100/64000` |
| one sulfur dust → 100 SO2 for 20,000 FE | **tested** | A, unit test `one_sulfur_dust_oxidizes_into_100_so2_for_20000_fe` |
| no sulfur (dirt) → nothing, no FE spent | **tested** | the control leg: `80000/80000 FE, input minecraft:dirt x1`, neighbour 0 |
| the Chemical Infuser's block, 1-tick operation, 80,000 FE buffer, three 10,000-unit tanks | **tested** | B + C: `70000/80000`, `60000/80000`, parsed tanks |
| O2 + 2 SO2 → 2 SO3 at 200 FE/t | **tested** | B: 100 SO2 spent, 100 SO3 made, 50 × 200 FE |
| SO3 + vapour → sulfuric acid at 200 FE/t | **tested** | C: 100 vapour spent, 100 acid in the neighbour's 64,000 tank |
| locally made acid runs the dissolution chamber | **tested** | D: acid 100 → 0, `120000/160000 FE`, `dirty_iron 1000/10000` |
| the two crafted blocks, their loot tables, `mineable/pickaxe`, sulfur dust item/carry | **tested** | `carry_acid.py --check`, `check-block-tags.py` (22 blocks), recipe-types gate |
| the acid assertion can fail | **tested** | `SELFTEST=acid` → `FAIL: acid tank … 999/64000` + `EXIT:1` |
| all earlier families (crushing, smelting, enriching, injecting, purifying, washing, crystallizing, factories, storage/nugget, dissolution sweep, chain, persistence, capability) | **tested (unchanged)** | the full package leg still prints every earlier sweep's PASS line |
| the other 24 oxidizing rows and 2 infusing rows | **not ported** | items/chemicals with no producer or consumer in this slice; generators print each skipped row |
| the acid item/bucket form and the Electrolytic Separator that could make O2 and vapour locally | **not ported** | gap 1 below |

### `## Upstream defects fixed`

None found. The jar's sulfur row, the two infusing rows and the infuser's one-tick default are
consistent with its own chemical register; the port's only change of shape is the recorded
neighbour-push for the final acid (upstream needs configured ejectors or pipes, which this port does
not ship) and the rule that an intermediate (SO3) stays in the centre tank for the next infuser to
pull rather than being pushed into an emptied SO2 tank.

### Deviations this slice records

- **The oxidizer pushes its product to a neighbour; the infuser pulls both inputs.** Upstream uses
  ejectors/transmitters for both; this port ships no pipes, so the producer pushes and the consumer
  pulls through `mekanism:chemical`, as the gas machines and the washer already do.
- **Only a final product is pushed.** The acid has no other consumer beside the infuser and must be
  pushed into a tank; SO3 is an input to the second row and therefore stays in the centre tank for
  the neighbour to pull, and infuser input tanks refuse a chemical no row consumes.
- **The two machine models are the jar's own cutout models** and the blockstates are the barrel
  template's `facing` × `open`, the other machines' recorded deviation.
- **The two crafting recipes use vanilla stand-ins** (obsidian/redstone/iron block, the port's own
  basic chemical tank) for the tags this port does not register.

### Gaps after slice 17

1. **The chain's inputs are still harness-filled.** Oxygen and water vapour go into tanks through
   `/mekanism chemical insert`; no machine in the port makes them. Upstream's Electrolytic Separator
   (water → hydrogen + oxygen) and the rotary Condensentrator (water ↔ steam / water vapour) are the
   next honest machines, and would let the acid chain run without any hand-inserted gas.
2. The other 24 oxidizing rows and the hydrogen-chloride / uranium-hexafluoride infusing rows are
   still unported (no producer or consumer in this slice).
3. Upstream's convenience slots and GUI, `active` state, side config, upgrades, ejector and the
   remaining machines stand as the earlier slices' gaps.

### `## Next slice`

**Family:** the Electrolytic Separator (the water → hydrogen + oxygen machine), from *Gaps after
slice 17* item 1. It fits the `deep` tier as another machines-shaped feature: a block entity, its
energy balance, a `horizon:fluids` water tank like the washer's, and two chemical output tanks — no
renderer, entity or dimension. **In-game assertion:** place a separator beside a Basic Chemical
Tank holding 1,000 mB of water through `horizon:fluids`, charge its buffer, and assert its parsed
`/mekanism info` spends exactly `2 × usage` FE while two neighbour tanks gain exactly the row's
hydrogen and oxygen amounts (`chemical read … <n>/64000`), with an empty-water control spending
nothing.

Skills: superpowers/using-superpowers,brainstorming,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

### Changelog (0.2.15) — real behaviour slice, supersedes the evidence-only 0.2.15 sweep

> **0.2.15 — the acid chain head.** The evidence-only dissolution sweep kept this version number
> because it was never published; this slice is the real behaviour change that earns it. The
> Chemical Oxidizer (200 FE/t, 100 ticks and 20,000 FE, an 80,000 FE buffer and a 10,000-unit gas
> tank) turns one sulfur dust into 100 units of SO2; the Chemical Infuser (200 FE/t, one tick an
> operation, an 80,000 FE buffer and three 10,000-unit tanks) runs the jar's two acid rows — O2 +
> 2 SO2 → 2 SO3 and SO3 + water vapour → sulfuric acid — with the final acid pushed through
> `mekanism:chemical` into a neighbouring tank, so the dissolution chamber now runs on locally made
> acid. Package: **415 entries, 269,801 B**, sha256 `d192d152…704f25f`; `check` exit 0; `fits`
> `made for` at the pin and `fits` at `0b14f8a`; 145 tests, clippy `-D warnings` clean; bounded
> game leg `PASS` + `EXIT:0`, sulfurless control makes nothing, `SELFTEST=acid` `EXIT:1` on the
> flipped acid amount.

## Slice 18 — the Electrolytic Separator (0.2.16, 2026-11-24)

### The scope authority, quoted

This is the previous slice's own `## Next slice` (`notes.md`, end of slice 17),
itself *Gaps after slice 17* item 1, verbatim:

> **Family:** the Electrolytic Separator (the water → hydrogen + oxygen machine), from *Gaps after
> slice 17* item 1. It fits the `deep` tier as another machines-shaped feature: a block entity, its
> energy balance, a `horizon:fluids` water tank like the washer's, and two chemical output tanks — no
> renderer, entity or dimension. **In-game assertion:** place a separator beside a Basic Chemical
> Tank holding 1,000 mB of water through `horizon:fluids`, charge its buffer, and assert its parsed
> `/mekanism info` spends exactly `2 × usage` FE while two neighbour tanks gain exactly the row's
> hydrogen and oxygen amounts (`chemical read … <n>/64000`), with an empty-water control spending
> nothing.

**Chosen: that machine and nothing else.** It closes the last hand-filled feed of the acid chain:
the infuser's oxygen and water vapour can now be made from water. It fits the ledger's
**content / deep** row as the machine shape proven throughout this port: one block entity, an
insert-only energy buffer, the game's own fluid capability for water, two `mekanism:chemical`
output tanks and its own tick — no entity, renderer, dimension or new vanilla hook.

### The surface check (done before any code)

None was missing, so the slice did not stop as `blocked(...)`:

| surface | measured where |
|---|---|
| `horizon:fluids` on a block entity, one fill-only tank | `support::washer_fluids` (`src/support.rs:530`); SDK `default_capabilities.rs:43` `block_fluids` |
| `mekanism:chemical` published and read through `LevelRef::capability` | `src/chemical.rs:61`, slice 4 |
| neighbour tank write, measured by `ResourceHandler::insert` | `support::push_chemical` (`src/support.rs:2051`), slice 17's acid push |
| `ResourceHandler::extract` + a two-tank handler shape | `Support::WasherTanks`, `InfuserTanks` |

### What the jar and the upstream source say (numbers with their files)

| value | source | port |
|---|---|---|
| **400 FE/t** | `MekanismBlockTypes.java:321` configures `2 × ChemicalUtil.hydrogenEnergyDensity()`; `ChemicalUtil.java:168` reads the hydrogen fuel data map; the jar's `data/mekanism/data_maps/mekanism/chemical/chemical_attribute_fuel.json` is `{burn_time: 1, energy: 200}` → 200 FE/mB | `SEPARATOR_USAGE = 400` |
| **160,000 FE** buffer | `StorageConfig.java:78`, `electrolyticSeparator = 160_000L, 1` | `SEPARATOR_CAPACITY` |
| **1 tick per operation** = 400 FE | the separator extends `TileEntityRecipeMachine` directly and never calls `setRequiredTicks`; `CachedRecipe.java:67` defaults `requiredTicks` to one | `SEPARATOR_TICKS = 1`, `SEPARATOR_OPERATION` |
| **24,000 mB** water tank | `TileEntityElectrolyticSeparator.java:95`, `MAX_FLUID = 24 * BUCKET_VOLUME`, `BasicFluidTank.input` (fill only) | `SEPARATOR_FLUID` |
| **2 × 2,400 units** gas tanks | `:94`, `MAX_GAS = 2_400`, `BasicChemicalTank.output` ×2 | `SEPARATOR_GAS` |
| 2 mB water → **2 hydrogen + 1 oxygen** | jar `data/mekanism/recipe/separator/water.json` (`left_chemical_output` hydrogen 2, `right_chemical_output` oxygen 1); `MekanismRecipeSerializer.java:171` defaults `energy_multiplier` to 1 | `tools/gen_separating.py` → `separating::TABLE` (1 of 2 rows) |
| brine → sodium + chlorine | jar `data/mekanism/recipe/separator/brine.json` names the `c:brine` fluid tag, which has no member in this game | skipped and printed by the generator |

The previous `## Next slice` guessed "2 × usage FE" for the operation; the source shows that was
the **per-tick** figure, and a separator is a one-tick machine, so the whole operation also costs
400 FE. The in-game assertion uses the measured figure and the game's own reply.

### Red → green

The five family tests were written first and ran red on the untouched tree
(`../_shared/evidence/mekanism/slice18-unit-red.log`):

```
error[E0425]: cannot find value `HYDROGEN` in this scope
    --> src/runtime.rs:7515:33
...
error[E0433]: cannot find module or crate `separating` in this scope
    --> src/runtime.rs:7512:22
...
error: could not compile `mekanism` (lib test) due to 38 previous errors
```

Then `tools/gen_separating.py`, the constants, `process_separate_tick`, the `SeparatorPart`, its
two-tank handler and its `/mekanism info` line made the whole crate green: **150 passed** (was 145;
+2 `runtime::separator_tests`, +3 `support::separator_glue_tests`).

### Coverage — every family this slice ships

| family | status | proof |
|---|---|---|
| the separator block, its block entity, 160,000 FE buffer, one 24,000 mB water tank, two 2,400-unit gas tanks | **tested** | `separator_fluids()`'s unit test (`[24000]`, all six faces, fill only); `S`: `info(12,76,8): mekanism:electrolytic_separator: 0/160000 FE, progress 0/1, water 998/24000 mB` |
| one water row: 2 mB → 2 hydrogen + 1 oxygen for 400 FE | **tested** | `S`: the buffer 400 → 0, water 1,000 → 998, neighbour tanks `hydrogen 2/64000` and `oxygen 1/64000`, both saved amounts read back; unit test `one_operation_splits_two_mb_of_water_into_two_hydrogen_and_one_oxygen` |
| no water → nothing, no FE spent (differential) | **tested** | the dry control at `(16,76,8)`: `400/160000 FE, water 0/24000 mB`, both neighbours `holds nothing 0/64000` |
| no energy, a fluid with no row, or a tank holding the wrong gas holds it | **tested** | unit test `a_separator_holds_without_water_energy_or_room_and_resets_without_a_row` |
| the two gas tanks save under the prefixes the neighbour handler reads | **tested** | `support::separator_glue_tests::the_separator_s_two_gas_tanks_save_and_read_back` |
| the block's model/textures, loot, `mineable/pickaxe`, crafted recipe | **tested** | `tools/carry_separator.py --check` (5 files), `check-block-tags.py` (23 blocks), `check-recipe-types.py mekanism` (`mekanism: ok`), and the new craft + wrong-ingredient control in the full package leg |
| the assertion can fail | **tested** | `SELFTEST=sep` → `FAIL: neighbour gases: expected [('mekanism:hydrogen', 3), ('mekanism:oxygen', 1)], got [('mekanism:hydrogen', 2), ('mekanism:oxygen', 1)]` + `EXIT:1` |
| all earlier families (smelting, enriching, crushing, injecting, purifying, washing, crystallizing, factories, storage/nugget, dissolution sweep, acid chain, persistence, capability) | **tested (unchanged)** | the full package leg still prints every earlier sweep's PASS line |
| the brine row (sodium + chlorine) | **not ported** | `c:brine` has no fluid member in 26.3; the generator prints the skipped file |
| a chemical item/bucket form for hydrogen or oxygen | **not ported** | the gases remain ids carried by tanks and the capability, as in slice 4 |
| upstream's ejectors, side config, GUI and `active` state | **not ported** | the recorded machine deviations; the barrel template's unused `open` state stands in |

### The ladder (one lease per step, `CARGO_INCREMENTAL=0`, no `--target-dir`)

| Step | Command | Result |
|---|---|---|
| family tests RED | `cargo test --offline separator` | **38 errors**, first `cannot find value HYDROGEN` (`slice18-unit-red.log`) |
| tests | `cargo test --offline` (forwarded) | **150 passed**, 0 failed (`sdk-test.log`, regenerated after the final build; its `test result:` line says 150) |
| lints | `cargo clippy --all-targets --offline -- -D warnings` (forwarded) | exit 0, 0 warnings (`sdk-clippy.log`) |
| format | `cargo fmt --check` (forwarded) | clean (`sdk-fmt.log`) |
| recipe tables / art / tags | the eleven `gen_*.py --check`, seven `carry_*.py --check`, `check-block-tags.py`, `check-recipe-types.py mekanism` | 163 / 136 / 156 / 79 / 15 / 7 / 7 / 12 / 1 / 2 / **1** rows; 50+14+18+52+6+11+**5** carried files; **23** blocks; `mekanism: ok` (`slice18-recipe-tables.log`) |
| package, twice | `rm -f Cargo.lock && cargo horizon-mod build` | **277,212 B**, `cmp` identical, sha256 `d439fd5d947fe9ad94ddd4621a4a39a9a28f59d00e1417b2c0e1acf58b206b28` (`slice18-build.log`, `slice18-build-second.log`, `slice18-reproducible.txt`) |
| registry check | `cargo horizon-mod check mekanism.hmod` | `mekanism 0.2.16 (native-mod, format native-1/0a875da…/e59da90…, for 26.3)`, **423 entries** (`slice18-check-and-fits.log`) |
| fits, the pin | `cargo horizon-mod fits … --build 0a875da` | `0a875da  made for`, exit 0 |
| fits, a different build | `cargo horizon-mod fits … --build 0b14f8a` | `0b14f8a  fits`, exit 0 — the run that proves something |
| package gate | `python3 ports/tools/verify-sdk-package.py mekanism` | **1/1** (423 entries, no packed `Cargo.lock`, package matches the tree, 150 tests, clippy 0, R9 clean) |
| launcher build | `launcher-game.sh build mekanism` after removing the one `native-*` tag that carried this mod | `Compiling mekanism (1 of 1)`, `native-0a875da-400091e0b248` (`slice18-launcher-build.log`) |
| full package leg | `build-slot.sh run --step e2e -- bash tools/e2e.sh` | **`PASS` + `EXIT:0`** (`e2e-package.log`): all 18 shaped recipes craft, all 156 crushing / 163+7 smelting / 136 enriching / 79 injecting / 15 purifying / 7 washing / 7 crystallizing / 12 dissolution rows and the 4-phase acid chain run, the separator's block and recipe included |
| log gate | `python3 ports/tools/check-e2e-logs.py mekanism-e2e --strict` | `logs=12 ok=12 missing-exit=0 bad-exit=0` (the 9 earlier logs plus `e2e-sep`, `e2e-sep-control`, `e2e-sep-selftest`) |

### In-game proof (`tools/e2e-sep.sh` + `tools/separator.py`, `--offscreen`, `E2E_TMP`)

The bounded leg's two phases, quoted verbatim from `../_shared/evidence/mekanism-e2e/e2e-sep.log`:

```
== control: an empty-water separator spends nothing and makes no gas ==
  info(16, 76, 8): mekanism:electrolytic_separator: 400/160000 FE, progress 0/1, water 0/24000 mB, left empty 0/2400, right empty 0/2400
  chemical read (15, 76, 8): chemical: mekanism:basic_chemical_tank holds nothing 0/64000 (answered by mekanism)
  chemical read (17, 76, 8): chemical: mekanism:basic_chemical_tank holds nothing 0/64000 (answered by mekanism)
  control PASS: no water, no gas and no energy spent
== the water row: 2 mB -> 2 hydrogen + 1 oxygen for exactly 400 FE ==
  fluid insert 1000 (12, 76, 8): fluid: inserted 1000 minecraft:water into mekanism:electrolytic_separator (1000/24000)
  info(12, 76, 8): mekanism:electrolytic_separator: 0/160000 FE, progress 0/1, water 998/24000 mB, left empty 0/2400, right empty 0/2400
  chemical read (11, 76, 8): chemical: mekanism:basic_chemical_tank holds mekanism:hydrogen 2/64000 (answered by mekanism)
  data get block (11, 76, 8) amount: 2
  chemical read (13, 76, 8): chemical: mekanism:basic_chemical_tank holds mekanism:oxygen 1/64000 (answered by mekanism)
  data get block (13, 76, 8) amount: 1
PASS: one separator operation spent exactly 400 FE and 2 mB of water, and the two neighbour tanks gained exactly 2 hydrogen and 1 oxygen; the dry control spent nothing
EXIT:0
```

What the numbers prove: the game's own `/mekanism info` read the buffer at 0/160000 after exactly
one 400 FE operation (the charge is deliberately one operation's worth, so the count cannot depend
on the leg's timing), the `horizon:fluids` tank lost exactly 2 mB, and the two neighbour
`mekanism:chemical` handlers gained exactly the jar's 2 hydrogen and 1 oxygen — both by their
parsed readout and by the saved `amount` int. The dry control at a *different* position spent no FE
and made no gas. `SELFTEST=sep` flips the hydrogen expectation to 3 and fails verbatim with
`EXIT:1` (`e2e-sep-selftest.log`).

### What the harness taught this slice

1. **A mutating command must be sent once.** The first leg used the read-only `answer()` helper
   (three attempts) for `/mekanism energy`, so a throttled chat line re-sent the charge and the
   machine ran two operations. `tools/separator.py` now has `mutate()` with one attempt for every
   state-changing command — the same class as slice 4's thrice-repeated drain.
2. **A control must use a different block entity.** `setblock` onto the main machine's position
   kept its saved 400 FE, so the control's unspent charge was added to the main phase's charge and
   produced two operations (water 996, hydrogen 4, oxygen 2). The control now stands at x+4.
3. Both failed attempts are kept as evidence (`e2e-sep-control.log`'s superseded run was replaced;
   the verbatim failures are recorded above), so the final assertions are demonstrated to bite.
4. **The full package leg is long and chat reads are flaky after its relaunch.** The first run
   failed at the *old* dissolution phase V1 with an empty `info(1,74,0)` line; the bounded acid leg
   on the same package passed every phase including D (the dissolution chamber), showing the port
   had not regressed. The full leg was re-run and passed `PASS` + `EXIT:0` with all earlier sweeps.
5. **A stale verdict string, not a stale assertion:** the full leg's final `PASS:` prose still says
   "seventeen shaped recipes" (hard-coded in an earlier slice); the `recipe PASS:` line in the same
   log reports the true **18**, including the new separator recipe, with its wrong-ingredient
   control.

### `## Upstream defects fixed`

None found. The separator's one-tick operation, its 400 FE/t and its two output tanks are the
jar's own numbers. The one deviation is the recorded push: upstream needs ejectors or transmitters
to move the gases out, this port's machine pushes them to a neighbour through `mekanism:chemical`.

### Deviations this slice records

- **The gases are pushed to any neighbour**, not to configured left/right faces; which neighbour
  receives hydrogen is the game's face order, so the assertion checks the pair across both tanks.
- **The model is the jar's own cutout model** and the blockstate is the barrel template's
  `facing` × `open`, the other machines' recorded deviation.
- **The crafted recipe uses vanilla stand-ins** (iron block for the electrolytic core, obsidian
  for the infused alloy), the precedent of the earlier machine recipes.
- **The brine row is not carried**: `c:brine` has no fluid member in this game.

### `## Next slice`

**Family:** the rotary Condensentrator (water ↔ steam / water vapour), from *Gaps after slice 17*
item 1 — the only remaining hand-filled input of the acid chain once this slice makes oxygen. It
fits the `deep` tier as the same machines shape: a block entity, energy buffer, one
`horizon:fluids` water tank and one chemical tank, no entity, renderer or dimension. Read
`TileEntityRotaryCondensentrator`/`RotaryCondensentratorConfig` and the jar's
`condensentrating`/`decondensentrating` recipes first for its exact FE/t, buffer, tank capacity and
ticks; then check the same three surfaces (the fluid declaration, `mekanism:chemical`, and the
neighbour tank write) before coding. **In-game assertion:** place a condensentrator beside a tank
holding water, charge its buffer, and assert its parsed `/mekanism info` spends exactly the row's
FE while a neighbour tank gains exactly the declared vapour units (`chemical read … <n>/64000`);
an empty-water control spends nothing, and `SELFTEST=condensentrator` flips one amount and ends
`EXIT:1`.

Skills: superpowers/using-superpowers,brainstorming,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

### Changelog (0.2.16) — supersedes 0.2.15

> **0.2.16 — the Electrolytic Separator.** The last hand-filled gas input of the acid chain is now
> made locally: 400 FE/t (2 × hydrogen energy density), one tick an operation, a 160,000 FE buffer,
> one 24,000 mB `horizon:fluids` water tank and two 2,400-unit output tanks through
> `mekanism:chemical`. The jar's water row splits 2 mB of water into 2 hydrogen and 1 oxygen, which
> the machine pushes to neighbouring tanks. Package: **423 entries, 277,212 B**, sha256
> `d439fd5d…8b206b28`; `check` exit 0; `fits` `made for` at the pin and `fits` at `0b14f8a`; 150
> tests, clippy `-D warnings` clean; bounded game leg `PASS` + `EXIT:0` with exactly 400 FE and 2
> mB spent and the two neighbour tanks holding 2 hydrogen and 1 oxygen, the dry control spending
> nothing, `SELFTEST=sep` `EXIT:1`.

## Slice 19 — the rotary Condensentrator (0.2.17, 2026-11-24)

### The scope authority, quoted

This is the previous slice's own `## Next slice` (`notes.md`, end of slice 18),
itself *Gaps after slice 17* item 1, verbatim:

> **Family:** the rotary Condensentrator (water ↔ steam / water vapour), from *Gaps after slice 17*
> item 1 — the only remaining hand-filled input of the acid chain once this slice makes oxygen. It
> fits the `deep` tier as the same machines shape: a block entity, energy buffer, one
> `horizon:fluids` water tank and one chemical tank, no entity, renderer or dimension. Read
> `TileEntityRotaryCondensentrator`/`RotaryCondensentratorConfig` and the jar's
> `condensentrating`/`decondensentrating` recipes first for its exact FE/t, buffer, tank capacity and
> ticks; then check the same three surfaces (the fluid declaration, `mekanism:chemical`, and the
> neighbour tank write) before coding. **In-game assertion:** place a condensentrator beside a tank
> holding water, charge its buffer, and assert its parsed `/mekanism info` spends exactly the row's
> FE while a neighbour tank gains exactly the declared vapour units (`chemical read … <n>/64000`);
> an empty-water control spends nothing, and `SELFTEST=condensentrator` flips one amount and ends
> `EXIT:1`.

**Chosen: that machine and nothing else.** It closes the acid chain's last hand-filled gas: the
infuser's oxygen now comes from the separator and its water vapour from this machine. It fits the
ledger's **content / deep** row as the machine shape proven throughout this port: one block entity,
an insert-only energy buffer, one game-owned fluid water tank, one `mekanism:chemical` gas tank and
its own tick — no entity, renderer, dimension or new vanilla hook.

### The surface check (done before any code)

None was missing, so the slice did not stop as `blocked(...)`:

| surface | measured where |
|---|---|
| `horizon:fluids` on a block entity, one fill-only tank | `support::washer_fluids` / `support::separator_fluids` (`src/support.rs:560`, `:575`); SDK `default_capabilities.rs:43` `block_fluids` |
| `mekanism:chemical` published and read through `LevelRef::capability` | `src/chemical.rs:61`, slice 4 |
| neighbour tank write, measured by `ResourceHandler::insert` | `support::push_chemical` (`src/support.rs:2129`), slice 17's acid push |
| `ResourceHandler::extract` + a one-tank handler shape | `Support::SeparatorTanks`, `OxidizerTank` |

### What the jar and the upstream source say (numbers with their files)

Read at tag `v1.21.1-10.7.19.85` (commit `a00109e4`), analysis only, no Java translated:

| value | source | port |
|---|---|---|
| **50 FE/t** | `UsageConfig.java:61`, `rotaryCondensentrator = CachedLongValue.definePositive(..., 50L)` | `CONDENSENTRATOR_USAGE = 50` |
| **20,000 FE** buffer | `StorageConfig.java:70-71`, `rotaryCondensentrator = ...(20_000L, 1)` | `CONDENSENTRATOR_CAPACITY` |
| **1 tick per operation** = 50 FE | `TileEntityRotaryCondensentrator` extends `TileEntityRecipeMachine` and never calls `setRequiredTicks`; `CachedRecipe.java:67` defaults to one | `CONDENSENTRATOR_TICKS = 1`, `CONDENSENTRATOR_OPERATION` |
| **10,000 mB / 10,000 units, both tanks** | `TileEntityRotaryCondensentrator.java:87`, `CAPACITY = 10 * FluidType.BUCKET_VOLUME`, used for both `gasTank` and `fluidTank` | `CONDENSENTRATOR_TANK = 10_000` |
| **1 mB water ↔ 1 unit water vapour** | jar `data/mekanism/recipe/rotary/water_vapor.json`: `chemical_input/chemical_output` `mekanism:water_vapor` ×1, `fluid_input`/`fluid_output` `minecraft:water` ×1 (amount 1 on every side) | `tools/gen_condensentrating.py` → `condensentrating::TABLE` (1 of 17 rows) |
| the other 16 rows | jar `data/mekanism/recipe/rotary/{brine,steam,hydrogen,…}.json` name `c:` fluid tags with no member in 26.3 | skipped and printed by the generator |
| mode (fluid → gas vs gas → fluid) | `TileEntityRotaryCondensentrator.java:95-100`, saved as the `mode` boolean (`:236-245`); `true` is fluid → gas | `CondensentratorMode` enum; the glue runs `Decondensentrating` (the acid chain's direction) |

The brief's prose said "one water tank and one chemical tank" without a number; the artefact's
`CAPACITY` is **10,000 for both**, which the port carries. Like the separator's 400 FE correction,
this slice reads the source rather than a guessed figure.

### Red → green

The four family tests were written first and ran red on the untouched tree
(`../_shared/evidence/mekanism/slice19-unit-red.log`):

```
error[E0425]: cannot find value `CONDENSENTRATOR_USAGE` in this scope
    --> src/runtime.rs:7777:20
 ...
error[E0433]: cannot find module or crate `condensentrating` in this scope
    --> src/runtime.rs:7783:22
 ...
error: could not compile `mekanism` (lib test) due to 45 previous errors
```

Then `tools/gen_condensentrating.py`, the constants, `process_condensentrate_tick`, the
`CondensentratorPart`, its one-tank handler and its `/mekanism info` line made the whole crate
green: **157 passed** (was 150; +4 `runtime::condensentrator_tests`, +3
`support::condensentrator_glue_tests`).

### Coverage — every family this slice ships

| family | status | proof |
|---|---|---|
| the block, its block entity, 20,000 FE buffer, one 10,000 mB water tank, one 10,000-unit gas tank | **tested** | `the_condensentrator_declares_one_10_000_mb_water_tank_a_fill_may_reach`; `S19`: `info(12,76,8): mekanism:rotary_condensentrator: 0/20000 FE, progress 0/1, water 999/10000 mB, gas empty 0/10000` |
| the water_vapor row: 1 mB → 1 unit for 50 FE | **tested** | `S19`: buffer 50 → 0, water 1,000 → 999, neighbour `holds mekanism:water_vapor 1/64000` and saved `amount: 1`; unit test `one_operation_turns_one_mb_of_water_into_one_unit_of_water_vapour` |
| no water → nothing, no FE spent (differential) | **tested** | the dry control at `(16,76,8)`: `50/20000 FE, water 0/10000 mB`, both neighbours `holds nothing 0/64000` |
| no energy, a full/foreign gas tank, or a fluid with no row holds/resets | **tested** | unit test `a_condensentrator_holds_without_energy_room_or_a_row` |
| the gas tank saves under the keys the neighbour handler reads | **tested** | `support::condensentrator_glue_tests::the_condensentrator_s_gas_tank_saves_and_reads_back` |
| the block's model/textures, loot, `mineable/pickaxe`, crafted recipe | **tested** | `tools/carry_condensentrator.py --check` (4 files), `check-block-tags.py` (24 blocks), `check-recipe-types.py mekanism` (`mekanism: ok`), and the 19th craft + wrong-ingredient control in the full package leg |
| the assertion can fail | **tested** | `SELFTEST=condensentrator` → `FAIL: neighbour vapour: expected [(mekanism:water_vapor, 2)], got [('mekanism:water_vapor', 1)]` + `EXIT:1` |
| all earlier families (smelting, enriching, crushing, injecting, purifying, washing, crystallizing, factories, storage/nugget, dissolution, acid chain, separator, persistence, capability) | **tested (unchanged)** | the full package leg still prints every earlier sweep's PASS line |
| the 16 other rotary rows (`c:brine`, `c:steam`, …) | **not ported** | no fluid member in 26.3; the generator prints each skipped file |
| the gas → fluid half driven by the machine's tick | **not ported** | the pure rule and its unit test exist, but the glue has no mode toggle or fluid-output path; upstream needs ejectors/transmitters too |
| upstream's ejectors, side config, GUI and `active` state | **not ported** | the recorded machine deviations; the barrel template's unused `open` state stands in |

### The ladder (one lease per step, `CARGO_INCREMENTAL=0`, no `--target-dir`)

| Step | Command | Result |
|---|---|---|
| family tests RED | `cargo test --offline` on the untouched tree | **45 errors**, first `cannot find value CONDENSENTRATOR_USAGE` (`slice19-unit-red.log`) |
| tests | `cargo test --offline` (forwarded, after the final build) | **157 passed**, 0 failed (`sdk-test.log`) |
| lints | `cargo clippy --all-targets --offline -- -D warnings` (forwarded) | exit 0, 0 warnings (`sdk-clippy.log`) |
| format | `cargo fmt --check` (forwarded) | clean (`sdk-fmt.log`) |
| recipe tables / art / tags | the twelve `gen_*.py --check`, eight `carry_*.py --check`, `check-block-tags.py`, `check-recipe-types.py mekanism` | 163 / 136 / 156 / 79 / 15 / 7 / 7 / 12 / 1 / 2 / 1 / **1** rows; 11+18+6+50+5+14+52+**4** carried files; **24** blocks; `mekanism: ok` (`slice19-recipe-tables.log`) |
| package, twice | `rm -f Cargo.lock && cargo horizon-mod build` | **284,129 B**, `cmp` identical, sha256 `8b95b174bea90040327edce3690d04022d15b1e400be0075eb4adfe98d3ec4d2` (`slice19-build.log`, `slice19-build-second.log`, `slice19-reproducible.txt`) |
| registry check | `cargo horizon-mod check mekanism.hmod` | `mekanism 0.2.17 (native-mod, format native-1/0a875da…/e59da90…, for 26.3)`, **430 entries** (`slice19-check-and-fits.log`) |
| fits, the pin | `cargo horizon-mod fits … --build 0a875da` | `0a875da  made for`, exit 0 |
| fits, a different build | `cargo horizon-mod fits … --build 0b14f8a` | `0b14f8a  fits`, exit 0 — the run that proves something |
| package gate | `python3 ports/tools/verify-sdk-package.py mekanism` | **1/1** (430 entries, no packed `Cargo.lock`, package matches the tree, 157 tests, clippy 0, R9 clean) |
| launcher build | `launcher-game.sh build mekanism` (no stale `native-*` tag carried this manifest) | `Compiling mekanism (1 of 1)`, `native-0a875da-9747e27e6227` (`slice19-launcher-build.log`) |
| bounded leg | `build-slot.sh run --step e2e -- bash tools/e2e-cond.sh` | **`PASS` + `EXIT:0`** (`e2e-cond.log`) |
| bounded selftest | `SELFTEST=condensentrator` on the same leg | **`FAIL` + `EXIT:1`** (`e2e-cond-selftest.log`) |
| full package leg | `build-slot.sh run --step e2e -- bash tools/e2e.sh` | **`PASS` + `EXIT:0`** (`e2e-package.log`): all 19 shaped recipes craft (the new condensentrator among them), all 156 crushing / 163+7 smelting / 136 enriching / 79 injecting / 15 purifying / 7 washing / 7 crystallizing / 12 dissolution rows and the 4-phase acid chain run, every earlier sweep unchanged |
| unmodded-game control | `GAME=$CONTROL_GAME` on the full leg | **`FAIL: give mekanism:energized_smelter failed` + `EXIT:1`** (`e2e-control.log`) |
| full selftest | `SELFTEST=1` on the full leg | **`FAIL` (the dissolution sweep's flipped row) + `EXIT:1`** (`e2e-selftest.log`) |
| log gate | `python3 ports/tools/check-e2e-logs.py mekanism-e2e --strict` | `logs=14 ok=14 missing-exit=0 bad-exit=0` (`slice19-log-gate.log`) |

### In-game proof (`tools/e2e-cond.sh` + `tools/condensentrator.py`, `--offscreen`, `E2E_TMP`)

The bounded leg's two phases, quoted verbatim from `../_shared/evidence/mekanism-e2e/e2e-cond.log`:

```
== control: an empty-water condensentrator spends nothing and makes no gas ==
  info(16, 76, 8): mekanism:rotary_condensentrator: 50/20000 FE, progress 0/1, water 0/10000 mB, gas empty 0/10000
  chemical read (15, 76, 8): chemical: mekanism:basic_chemical_tank holds nothing 0/64000 (answered by mekanism)
  chemical read (17, 76, 8): chemical: mekanism:basic_chemical_tank holds nothing 0/64000 (answered by mekanism)
  control PASS: no water, no gas and no energy spent
== the water row: 1 mB -> 1 water vapour for exactly 50 FE ==
  fluid insert 1000 (12, 76, 8): fluid: inserted 1000 minecraft:water into mekanism:rotary_condensentrator (1000/10000)
  info(12, 76, 8): mekanism:rotary_condensentrator: 0/20000 FE, progress 0/1, water 999/10000 mB, gas empty 0/10000
  chemical read (11, 76, 8): chemical: mekanism:basic_chemical_tank holds mekanism:water_vapor 1/64000 (answered by mekanism)
  data get block (11, 76, 8) amount: 1
  chemical read (13, 76, 8): chemical: mekanism:basic_chemical_tank holds nothing 0/64000 (answered by mekanism)
PASS: one condensentrator operation spent exactly 50 FE and 1 mB of water, and a neighbour tank gained exactly 1 unit of water vapour; the dry control spent nothing
EXIT:0
```

What the numbers prove: the game's own `/mekanism info` read the buffer at 0/20000 after exactly
one 50 FE operation (the charge is one operation's worth, so the count cannot depend on timing), the
`horizon:fluids` tank lost exactly 1 mB, and the neighbour `mekanism:chemical` handler gained exactly
the jar's 1 unit of water vapour — both by its parsed readout and by the saved `amount` int. The dry
control at a *different* block entity spent no FE and made no gas. `SELFTEST=condensentrator` flips
the vapour expectation to 2 and fails verbatim with `EXIT:1`.

### What the harness taught this slice

1. **A neighbour that receives nothing is not a failed assertion.** The first leg put tanks on both
   sides and treated the empty right-hand tank as a failure; the machine's single gas unit goes to
   whichever neighbour the game's face order reaches first. The assertion now skips empty tanks and
   checks the exact id and total across them.
2. **The mutating command is sent once** (`mutate()`, one attempt), inherited from the separator's
   and slice 4's defect — a re-sent charge would have run two operations.
3. `verify-sdk-package.py` pulls the remote evidence directory back after every forwarded step, so
   refreshed `sdk-test.log`/`sdk-clippy.log` are copied into evidence **after** the last lease, not
   written during it.

### `## Upstream defects fixed`

None found. The 50 FE/t, 20,000 FE buffer, 10,000-unit tanks, one-tick operation and 1↔1 amounts
are the jar's and the source's own numbers. The one deviation is the recorded push: upstream needs
ejectors or transmitters to move the gas out, this port's machine pushes it to a neighbour through
`mekanism:chemical`.

### Deviations this slice records

- **The crafted recipe uses vanilla stand-ins** (iron block for the electrolytic core, glass for
  cheap glass, iron ingot/redstone for the circuit and tablet), the precedent of the earlier machine
  recipes; the jar's `mekanism:mek_data` recipe needs items this port does not register.
- **The gas is pushed to any neighbour**, not to configured left/right faces; which neighbour
  receives it is the game's face order, so the assertion checks the id and total across both tanks.
- **The machine runs in fluid → gas mode only.** The pure rule handles both directions and both are
  unit-tested, but there is no mode toggle or fluid-output path in the glue: the acid chain only
  needs water vapour, and upstream needs ejectors for the reverse.
- **The model is the jar's own cutout model** and the blockstate is the barrel template's
  `facing` × `open`, the other machines' recorded deviation.

### `## Next slice`

**Family:** complete the rotary Condensentrator's gas → fluid (condensentrating) half, from *Gaps
after slice 19* item 2 and the jar's same `water_vapor` row. The pure rule already passes
`a_charged_vapour_tank_decondensentrates_back_into_water`; what is missing is the machine shape that
drives it. It fits the `deep` tier as the same machine: add a mode toggle (`/mekanism mode`, saved
as upstream's `mode` boolean), let the chemical handler accept a gas insert in that mode, and give
the fluid tank an output path for the water it makes. **In-game assertion:** place a condensentrator
beside a tank, insert a known amount of `mekanism:water_vapor` into its gas tank, toggle to
condensentrating, charge exactly 50 FE, and assert its parsed `/mekanism info` shows the gas tank
down by 1 and `water +1/10000 mB`, with a no-gas control spending nothing and `SELFTEST` flipping
the water amount to `EXIT:1`.

Skills: superpowers/using-superpowers,brainstorming,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

### Changelog (0.2.17) — supersedes 0.2.16

> **0.2.17 — the rotary Condensentrator.** The acid chain's last hand-filled gas is now made from
> water: **50 FE/t**, one tick an operation, a **20,000 FE** buffer, one **10,000 mB**
> `horizon:fluids` water tank and one **10,000-unit** `mekanism:chemical` gas tank (the jar's
> `CAPACITY = 10 * BUCKET_VOLUME` for both). The jar's `water_vapor` row turns **1 mB of water into 1
> unit of water vapour**, pushed to a neighbouring tank. Package: **430 entries, 284,129 B**, sha256
> `8b95b174bea90040327edce3690d04022d15b1e400be0075eb4adfe98d3ec4d2`; `check` exit 0; `fits`
> `made for` at the pin and `fits` at `0b14f8a`; 157 tests, clippy `-D warnings` clean; bounded game
> leg `PASS` + `EXIT:0` with exactly 50 FE and 1 mB spent and the neighbour tank holding exactly 1
> water vapour, the dry control spending nothing, `SELFTEST=condensentrator` `EXIT:1`.

## Slice 20 — the condensentrating (gas → fluid) half (0.2.18, 2026-11-24)

### The scope authority, quoted

This is the previous slice's own `## Next slice` (`notes.md`, end of slice 19), itself *Gaps after
slice 19* item 2 and the jar's same `water_vapor` row, verbatim:

> **Family:** complete the rotary Condensentrator's gas → fluid (condensentrating) half, from *Gaps
> after slice 19* item 2 and the jar's same `water_vapor` row. The pure rule already passes
> `a_charged_vapour_tank_decondensentrates_back_into_water`; what is missing is the machine shape that
> drives it. It fits the `deep` tier as the same machine: add a mode toggle (`/mekanism mode`, saved
> as upstream's `mode` boolean), let the chemical handler accept a gas insert in that mode, and give
> the fluid tank an output path for the water it makes. **In-game assertion:** place a condensentrator
> beside a tank, insert a known amount of `mekanism:water_vapor` into its gas tank, toggle to
> condensentrating, charge exactly 50 FE, and assert its parsed `/mekanism info` shows the gas tank
> down by 1 and `water +1/10000 mB`, with a no-gas control spending nothing and `SELFTEST` flipping
> the water amount to `EXIT:1`.

**Chosen: that half and nothing else.** It closes the machine's second direction without a new
block, renderer, entity, dimension or capability: the same block entity, energy buffer, one
`horizon:fluids` water tank and one `mekanism:chemical` gas tank, now with a persisted direction and
a mode-gated pair of handlers. It fits the ledger's **content / deep** row in the machines shape
proven throughout this port.

### The surface gate, before any code

No surface was missing, so the slice did not stop as `blocked(...)`:

| surface | measured where |
|---|---|
| the `mode` boolean persists on the block entity | `Tag::Byte` under the saved key `mode`, written by `merge_data` exactly as `/mekanism energy` writes `energy` (`src/support.rs:set_energy`); the SDK's NBT `Tag::Byte` is the game's boolean (`horizon-core/src/nbt.rs`) |
| a chemical insert in gas → fluid mode | `ResourceHandler<Chemical>::insert` on the declared `mekanism:chemical` handler (`src/chemical.rs`, slice 4), gated by the saved mode read through `BlockEntityRef::data` |
| a fluid output from the water tank | `ModFluidTanks.outputs` (`horizon-mod-vocab/src/item/containers.rs:224`) — the tank's contents live in the `fluids` list of the entity's saved compound, so the game's own `horizon:fluids` reads and drains it |

### The artefact rules, read before coding (tag `v1.21.1-10.7.19.85`, `a00109e4`)

Analysis only, no Java translated. `TileEntityRotaryCondensentrator.java`:

| value | source | port |
|---|---|---|
| `private boolean mode`, `true` = fluid → chemical | field comment and `getMode()` (`:78-83`) | `CondensentratorMode::{Decondensentrating,Condensentrating}` |
| `nextMode()` flips it and calls `setChanged()` | `IHasMode` override (`:183-190`) | `/mekanism mode <pos>` flips the saved byte through `merge_data` |
| saved under `SerializationConstants.MODE = "mode"` | `readSustainedData`/`writeSustainedData` (`:236-245`), `SerializationConstants.java` (`MODE = "mode"`) | saved `Tag::Byte(1)` for fluid → gas, `0` for gas → fluid; `/data get block … mode` reads it |
| gas tank `canInsert = INTERNAL || !mode`, `canExtract = MANUAL || mode`; `isValidGas` needs a row | `getInitialChemicalTanks` (`:124-133`) | `may_insert_condensentrator_gas` / `may_extract_condensentrator_gas`, with `condensentrating::recipe_for_chemical` as `isValidGas` |
| fluid tank `canInsert = INTERNAL || mode`, `canExtract = MANUAL || !mode` | `getInitialFluidTanks` (`:139-146`) | the tank is declared both fillable and drainable (a declaration cannot change per block entity — recorded deviation) |
| gas is ejected only in fluid → gas mode | `ejectorComponent.setCanEject` (`:103-113`) | `push_chemical` is gated to `Decondensentrating`; the water made in the reverse mode stays in the tank |
| both tanks `CAPACITY = 10 * BUCKET_VOLUME`, one operation = one tick | `:87`, `CachedRecipe.java:67` | 10,000 units/mB, 50 FE, unchanged from slice 19 |

### Red → green

The four new glue tests plus the changed info-line test were written first and ran red on the
untouched tree (`../_shared/evidence/mekanism/slice20-unit-red.log`):

```
error[E0425]: cannot find function `read_condensentrator_mode` in this scope
    --> src/support.rs:4884:13
 ...
error: could not compile `mekanism` (lib test) due to 11 previous errors
```

Then the mode helpers, the mode-aware tick, the two handler gates, the drainable tank declaration and
the `/mekanism mode` command made the whole crate green: **160 tests** (was 157; +3 new glue tests),
clippy `-D warnings` clean, `cargo fmt --check` clean.

### Coverage — every family this slice ships

| family | status | proof |
|---|---|---|
| the saved `mode` boolean: default fluid → gas, toggled gas → fluid, survives `/data get block` | **tested** | unit `the_mode_saved_boolean_round_trips_upstream_s_true_and_false` / `a_mode_toggle_flips_between_the_two_directions`; S20 `info … mode decondensentrating` before, `Mode set to condensentrating.` and `data get block … mode: 0` after |
| the gas handler's mode gate (insert refused in fluid → gas, accepted for a rowed chemical in gas → fluid) | **tested** | unit `the_gas_handler_gates_follow_upstream_s_mode_boolean`; S20 `chemical insert before toggle: … inserted 0 … (0/10000)` then `inserted 5 … (5/10000)` |
| one gas unit → 1 mB water for exactly 50 FE, gas down 5 → 4, water 0 → 1 | **tested** | S20 `info(12,76,8): … 0/20000 FE, … water 1/10000 mB, gas mekanism:water_vapor 4/10000, mode condensentrating`, saved `amount: 4`, `fluids[0].Amount: 1` |
| the fluid output path is readable through the game's capability | **tested** | S20 `fluid read (12,76,8): fluid: … holds minecraft:water 1/10000 (answered by the game)`; unit `the_condensentrator_declares_one_10_000_mb_water_tank_a_fill_may_reach` asserts `outputs == [0]` |
| no gas → nothing spent or made (differential) | **tested** | the gasless control at `(16,76,8)`: `50/20000 FE, water 0/10000 mB, gas empty 0/10000`, saved amount 0 |
| the assertion can fail | **tested** | `SELFTEST=condensentrating` → `FAIL: condensentrating: expected 'water 2/10000 mB' …` + `EXIT:1` (`e2e-cond-rev-selftest.log`) |
| all earlier families (19 shaped recipes, 156 crushing, 163+7 smelting, 136 enriching, 79 injecting, 15 purifying, 7 washing, 7 crystallizing, 12 dissolution, factories, the four-phase acid chain, separator, slice-19 forward direction, persistence, capability) | **tested (unchanged)** | the full package leg's `PASS` + `EXIT:0` (`e2e-package.log`) prints every earlier sweep's verdict |
| the 16 other rotary rows (`c:brine`, `c:steam`, …) | **not ported** | no fluid member in 26.3; `tools/gen_condensentrating.py --check` prints each skipped file |
| upstream's ejector that would push the made water into a configured face | **not ported** | the tank is drainable through `horizon:fluids` instead; recorded deviation below |
| side config, GUI, `active` state, upgrades | **not ported** | the recorded machine deviations; the barrel template's unused `open` state stands in |

### The ladder (one lease per step, `CARGO_INCREMENTAL=0`, no `--target-dir`)

| Step | Command | Result |
|---|---|---|
| glue tests RED | `cargo test --offline condensentrator_glue_tests` on the untouched tree | **11 errors**, first `cannot find function read_condensentrator_mode` (`slice20-unit-red.log`) |
| tests | `cargo test --offline` (forwarded, after the final build) | **160 passed**, 0 failed (`sdk-test.log`) |
| lints | `cargo clippy --all-targets --offline -- -D warnings` (forwarded) | exit 0, 0 warnings (`sdk-clippy.log`) |
| format | `cargo fmt --check` (forwarded) | clean (`slice20-fmt.log`) |
| recipe tables / art / tags | the twelve `gen_*.py --check`, eight `carry_*.py --check`, `check-block-tags.py`, `check-recipe-types.py mekanism` | 163 / 136 / 156 / 79 / 15 / 7 / 7 / 12 / 1 / 2 / 1 / **1** rows; 11+18+6+50+5+14+52+**4** carried files; **24** blocks; `mekanism: ok` (`slice20-recipe-tables.log`) |
| package, twice | `rm -f Cargo.lock && cargo horizon-mod build` | **286,578 B**, `cmp` identical, sha256 `4a21b34897895797db27f8f15ae1d54174d3a33a01d35347fb8002938fec5c04` (`slice20-build.log`, `slice20-build-second.log`, `slice20-reproducible.txt`) |
| registry check | `cargo horizon-mod check mekanism.hmod` | exit 0, `mekanism 0.2.18 (native-mod, format native-1/0a875da…/e59da90…, for 26.3)`, **430 entries** (`slice20-check-and-fits.log`) |
| fits, the pin | `cargo horizon-mod fits … --build 0a875da` | `0a875da  made for`, exit 0 |
| fits, a different build | `cargo horizon-mod fits … --build 0b14f8a` | `0b14f8a  fits`, exit 0 — the run that proves something |
| package gate | `python3 ports/tools/verify-sdk-package.py mekanism` | **1/1** (286,578 B, 430 entries, no packed `Cargo.lock`, package matches the tree, 160 tests, clippy 0, R9 clean) (`slice20-verify-package.log`) |
| launcher build | `launcher-game.sh build mekanism` (no `native-*` tag carried this manifest — checked, none needed removal) | `Compiling mekanism (1 of 1)`, `native-0a875da-51467aa1f12c` (`slice20-launcher-build.log`) |
| bounded leg | `build-slot.sh run --step e2e -- bash tools/e2e-cond-rev.sh` | **`PASS` + `EXIT:0`** (`e2e-cond-rev.log`) |
| bounded selftest | `SELFTEST=condensentrating` on the same leg | **`FAIL` + `EXIT:1`** (`e2e-cond-rev-selftest.log`) |
| full package leg | `build-slot.sh run --step e2e -- bash tools/e2e.sh` | **`PASS` + `EXIT:0`** (`e2e-package.log`) — all 19 shaped recipes, every sweep and the four-phase acid chain green, unchanged |
| unmodded-game control | `GAME=$CONTROL_GAME CONTROL=0 tools/e2e.sh` | **`FAIL: give mekanism:energized_smelter failed` + `EXIT:1`** (`e2e-control.log`) |
| log gate | `python3 ports/tools/check-e2e-logs.py mekanism-e2e --strict` | `logs=16 ok=16 missing-exit=0 bad-exit=0` (`slice20-log-gate.log`) |

### In-game proof (`tools/e2e-cond-rev.sh` + `tools/condensentrating.py`, `--offscreen`, `E2E_TMP`)

The bounded leg's two phases, quoted verbatim from `../_shared/evidence/mekanism-e2e/e2e-cond-rev.log`:

```
== control: no gas, so a condensentrating machine spends nothing ==
  mode(16, 76, 8): Mode set to condensentrating.
  info(16, 76, 8): mekanism:rotary_condensentrator: 50/20000 FE, progress 0/1, water 0/10000 mB, gas empty 0/10000, mode condensentrating
  control PASS: no gas, no water and no energy spent
== S20: the gas → fluid row: 1 water vapour -> 1 mB water for exactly 50 FE ==
  chemical insert before toggle: chemical: inserted 0 mekanism:water_vapor into mekanism:rotary_condensentrator (0/10000)
  info(12, 76, 8) before toggle: mekanism:rotary_condensentrator: 0/20000 FE, progress 0/1, water 0/10000 mB, gas empty 0/10000, mode decondensentrating
  mode(12, 76, 8): Mode set to condensentrating.
  data get block (12, 76, 8) mode: 0
  chemical insert 5 (12, 76, 8): chemical: inserted 5 mekanism:water_vapor into mekanism:rotary_condensentrator (5/10000)
  info(12, 76, 8): mekanism:rotary_condensentrator: 0/20000 FE, progress 0/1, water 1/10000 mB, gas mekanism:water_vapor 4/10000, mode condensentrating
  data get block (12, 76, 8) amount (gas): 4
  data get block (12, 76, 8) fluids[0].Amount (water): 1
  fluid read (12, 76, 8): fluid: mekanism:rotary_condensentrator holds minecraft:water 1/10000 (answered by the game)
PASS: one condensentrating operation spent exactly 50 FE and one mekanism:water_vapor unit and made 1 mB of water, saved and readable through the fluid capability; the insert was refused before the mode toggle
EXIT:0
```

What the numbers prove: the first insert moved **0** while the machine was in its default
fluid → gas mode, so the handler's mode gate is the product; after the toggle the saved `mode` byte
is **0** (upstream's `false`), and the same insert moved **5**; one operation's **50 FE** bought
exactly one gas unit → 1 mB, with the gas tank reading **4/10000** and the water tank **1/10000**
both in the parsed info line and in the saved `amount`/`fluids[0].Amount` ints. The gasless control
at a different block entity kept all 50 FE and made neither water nor gas. `SELFTEST=condensentrating`
flips the water expectation to 2 and fails verbatim with `EXIT:1`.

### `## Upstream defects fixed`

None found. The mode byte, the mode-gated insert/extract predicates, the one-tick 50 FE operation
and the 1 unit ↔ 1 mB amounts are the artefact's own numbers, carried as read.

### Deviations this slice records

- **The initial mode is fluid → gas** (slice 19's recorded choice), which is upstream's `mode = true`
  even though a Java field with no initializer would start `false`; it keeps the acid chain and the
  14 earlier e2e logs working, and `/mekanism mode` reaches the other direction.
- **The water tank is declared both fillable and drainable on every face.** Upstream switches the
  extract predicate with `mode`; a `ModFluidTanks` declaration is static per block, so the mode is
  enforced by which tank the machine's own tick writes, and a neighbour may insert or drain at any
  time. The made water is **not** pushed out (upstream's ejector is not ported); it stays in the tank
  and is read by `/mekanism info` and the game's `horizon:fluids` handler.
- **`/mekanism mode` is the Configurator stand-in** (op 2), since this port draws no GUI and ships no
  Configurator item; it writes the same saved `mode` key upstream's `nextMode()` does.
- The modelled blockstate is still the barrel template's `facing` × `open`; the jar's `active` state
  and the machine GUI remain unported.

### `## Next slice`

**Family:** the advanced/elite/ultimate energy cubes and cables, from `FINDINGS.md` *Next slices*
item 4, verbatim:

> **Tiers**: advanced/elite/ultimate energy cubes and cables (same code, different constants — a tier
> table).

It fits the `deep` tier as the same machines shape (one block entity, one buffer, only new constants
and carried art — no new capability, entity or renderer), and it is the smallest remaining family
whose every behaviour the pin can express. **In-game assertion:** place an Advanced Energy Cube at a
known position, put an Advanced Universal Cable between it and an uncharged smelter, and assert the
parsed `/mekanism info` reports the cube's **8,000,000 FE** capacity and the cable's **24,000 FE**
buffer; charge the cube with exactly 24,000 FE and, after one tick, assert the smelter holds exactly
24,000 FE while a basic-cable differential (same charge, 8,000 FE buffer) moves only 8,000 FE, and a
no-cable control moves nothing.

Skills: superpowers/using-superpowers,brainstorming,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices,rust-port

### Changelog (0.2.18) — supersedes 0.2.17

> **0.2.18 — the condensentrating (gas → fluid) half of the rotary Condensentrator.** `/mekanism mode`
> flips a saved `mode` byte (upstream's `SerializationConstants.MODE`), the chemical handler refuses
> a gas insert until that mode is set and then accepts a rowed chemical, and the water tank is a
> drainable output that reports the water it makes. One unit of `mekanism:water_vapor` + 50 FE →
> 1 mB of water in one tick, proven in game with a gasless control, the before-toggle refusal and a
> `SELFTEST=condensentrating` flip. Package: **430 entries, 286,578 B**, sha256
> `4a21b34897895797db27f8f15ae1d54174d3a33a01d35347fb8002938fec5c04`; `check` exit 0; `fits` `made
> for` at the pin and `fits` at `0b14f8a`; 160 tests, clippy `-D warnings` clean; bounded game leg
> `PASS` + `EXIT:0`, the unmodded game `EXIT:1`, `SELFTEST=condensentrating` `EXIT:1`, the full package
> leg `PASS` + `EXIT:0`, and 16/16 e2e logs green under `--strict`.

## Reconciliation — 0.2.19/0.2.20 at pin 11cd443 (2026-12-11)

### Provenance `.18 → .20` (measured from the artefacts)

- **0.2.18** (slice 20 above): documented, 286,578 B, sha256
  `4a21b34897895797db27f8f15ae1d54174d3a33a01d35347fb8002938fec5c04`, 430 entries, pin
  `0a875da`. This is the head recorded on the retained PR.
- **0.2.19**: mechanical repin re-cut at `11cd4438f756aa5ed1fb90802dfde0cf7a9e38be` by the
  orchestrator — 286,577 B, sha256 `38dfdf57…`, manifest-only change (per
  `../_shared/evidence/mekanism/repin-11cd443/LOG.md`). The same log records a version
  drift found on the way (`horizon-mod.toml` 0.2.19 vs `Cargo.toml` 0.2.18), set to
  0.2.20 in both files by the next agent.
- **0.2.20**: 0.2.19 plus a tier implementation added 2026-12-09 by a prior agent
  (`ses_e5da5ae7`, tail of the same LOG.md): the six advanced/elite/ultimate cube and
  cable blocks with carried art, the `CubeTier`/`CABLE_TIERS` tables, and e2e phase X.
  Entry diff against the 0.2.17 evidence package is exactly those 30 content files.
  Rebuilt package at dispatch: 297,741 B, sha256 `9875669a…`. **Undocumented at
  dispatch:** no notes section, the repin ladder logs (11:53–11:57) predate the 12:34
  build, and no counterfactual log existed at this pin — `check-slice --strict` exited 1
  ("counterfactual missing", "notes.md never names the 11cd443 pin"). A full-leg PASS log
  on those bytes did exist (`repin-11cd443/e2e-0.2.20-default.log`, PASS + EXIT:0).

### Defects found by the reconcile ladder, fixed in the tree

1. **`cargo fmt --check` red** on the draft (import order in `support.rs`, one assert
   line in `runtime.rs`). Fixed with the fmt diff; forwarded apply does not pull files
   back, so the exact diff was applied by edit and re-checked clean.
2. **Six tier blocks missing from `minecraft:mineable/pickaxe`**
   (`tools/check-block-tags.py`: 6 problems over 30 declared blocks) — a survival break
   would have dropped nothing. Added to `data/minecraft/tags/block/mineable/pickaxe.json`;
   the check is green (30 blocks).

### The ladder on the reconciled 0.2.20 tree (pin `11cd443`, one lease per step)

| Step | Command | Result |
|---|---|---|
| tests | `cargo test --offline` (forwarded) | **164 passed** (160 at 0.2.18 + 4 tier tests), 0 failed (`repin-11cd443/recon-test.log`) |
| lints | `cargo clippy --all-targets --offline -- -D warnings` (forwarded) | exit 0 (`recon-clippy.log`) |
| format | `cargo fmt --check` (forwarded) | exit 0 after the fix above (`recon-fmt.log`) |
| recipe tables / art / tags | `tools/slice20-checks.sh` (forwarded) | 163/136/156/79/15/7/7/12/1/2/1/1 rows; 30 blocks tagged; `mekanism: ok` (`recon-recipe-tables.log`) |
| package, twice | `rm -f Cargo.lock && cargo horizon-mod build` (forwarded) | **297,785 B**, byte-identical twice, sha256 `4bc7e4182e2ae335c4b8b40a4ba6e98f9b114ce51cce4cdaf62b3abd5a9c2da1` (`recon-build.log`, `recon-build-second.log`) |
| registry check | `cargo horizon-mod check mekanism.hmod` (scoped `BUILD_LOCAL=1`, `HORIZON_SDK_BASE=…/sdk/11cd443/channel`) | exit 0, `mekanism 0.2.20 (native-mod, format native-1/11cd443…/e59da90…, for 26.3)`, 460 entries (`recon-check-fits.log`) |
| fits, the pin | `cargo horizon-mod fits … --build 11cd4438…` | `11cd443  made for`, exit 0 |
| fits, a different build | `cargo horizon-mod fits … --build 0b14f8a` (default SDK index) | `0b14f8a  fits`, exit 0 |
| package gate | `python3 ports/tools/verify-sdk-package.py mekanism` | **1/1** (`recon-verify-package.log`) |
| launcher build | `launcher-game.sh build mekanism --rebuild` | `native-11cd443-4e9b3d9f4e04`, mekanism 0.2.20 (`recon-launcher-build.log`) |

Scoped `BUILD_LOCAL=1` steps this reconcile: the recipe-table checks' first local attempt
read the wrong prepared-resources default and was rerun forwarded; `check`/`fits` ran
scoped-local as above (the remote lacks the wasm32 SDK channel for them; the pin leg ran
with `HORIZON_SDK_BASE` exported, the different-build leg with the default index, which
is the only one carrying `0b14f8a`).

Stale logs rename-preserved (never hand-edited): `e2e-attempt-idle-timeout.log` →
`e2e-attempt-idle-timeout.log.stale-noexit` (no EXIT line; it failed
`check-e2e-logs --strict`), and the five 0-byte fmt logs → `*.log.stale-0byte`
(`fmt-helper`, `fmt`, `slice6-fmt`, `slice18-fmt`, `sdk-fmt`). Fresh fmt evidence is
`repin-11cd443/recon-fmt.log`.

### Step 1 checkpoint (2026-12-11)

The bounded legs at this pin on the reconciled 0.2.20 bytes: condensentrator forward
PASS + `EXIT:0` (`repin-11cd443/e2e-recon-cond.log`), its `SELFTEST=condensentrator`
counterfactual FAIL + `EXIT:1` (`e2e-recon-cond-selftest.log`: "neighbour vapour:
expected [(mekanism:water_vapor, 2)], got [(mekanism:water_vapor, 1)]"), and the reverse
condensentrating leg PASS + `EXIT:0` (`e2e-recon-cond-rev.log`), alongside the pre-existing
full-leg PASS on the draft bytes (`e2e-0.2.20-default.log`). Gates on this tree, before
any Step 2 byte change:

```
$ python3 ports/tools/check-slice.py mekanism --strict
ok mekanism: pin, ladder, both verdicts, notes        (exit 0)
$ python3 ports/tools/check-e2e-logs.py mekanism --strict
logs=11 ok=11 missing-exit=0 bad-exit=0                (exit 0)
```

## Slice 21 — energy cube and universal cable tiers (0.2.21, 2026-12-11)

### The scope authority, quoted — and corrected by the jar

`FINDINGS.md` *Next slices* item 4 (verbatim):

> **Tiers**: advanced/elite/ultimate energy cubes and cables (same code, different constants — a tier
> table).

and slice 20's *Next slice* assertion, which named an Advanced cube of **8,000,000 FE**, an Advanced
cable buffer of **24,000 FE** and a basic-cable differential of 8,000. **Those draft numbers are
wrong against the jar** (they are a ×2 cube / ×3 cable ladder that no upstream table has). Read from
the pack jar `Mekanism-1.21.1-10.7.19.85.jar` (SHA-1 `b78945c40cfe7640408f3fd1e44da385a8c8b805`,
`javap` on the static initializers; `../_shared/evidence/mekanism/slice21-javap-energycubetier.log`,
`slice21-javap-cabletier.log`, re-verified this session):

| tier | `EnergyCubeTier` (capacity; per-call rate) | `CableTier` (buffer) |
|---|---|---|
| BASIC | 4,000,000; 4,000 | 8,000 |
| ADVANCED | **16,000,000; 16,000** | **128,000** |
| ELITE | **64,000,000; 64,000** | **1,024,000** |
| ULTIMATE | **256,000,000; 256,000** | **8,192,000** |

Cubes quadruple per tier, cables multiply by sixteen. (Upstream also has a `CREATIVE` cube tier at
`Long.MAX_VALUE`; not ported — see gaps.) The prior agent's draft implementation on the reconciled
0.2.20 tree carried the ×2/×3 numbers; step 2 replaced them with the jar table, red first.

### Red → green

`../_shared/evidence/mekanism/slice21-unit-red.log`: the four tier tests fail on the draft constants
(`left: 8000000, right: 16000000`; `left: 24000, right: 128000` — 160 passed, those 4 failed).
`CUBE_TIERS`/`CABLE_TIERS` in `src/runtime.rs` and the manifest/e2e numbers then moved to the jar
values: **164 passed** (`slice21-unit-green.log`, re-run as `slice21-final-test.log`).

### What ships

- Four cube tiers and four cable tiers as the basic tier's own shape with its own constants:
  `tier_battery(capacity, rate)` declarations per block in `src/support.rs` — a cube's rate is its
  tier rate, a cable's rate is its buffer (as basic already was).
- Content: the six higher-tier blocks (blockstate, model, item model, horizon block declaration,
  loot table each — 30 files, carried art), in `minecraft:mineable/pickaxe` (the reconcile fix).
  **No recipes for the higher tiers ship** (the jar's tier recipes need alloy/circuit tiers this
  port does not register; the blocks are give-placed in the check — recorded gap, not a silent one).

### Coverage — every family this slice ships

| family | status | proof |
|---|---|---|
| six tier blocks give-able, place and read back; unknown id refused | **tested** | X0/X1/A2 of the full leg and `tools/e2e-cubes.sh` (bounded) |
| tier capacities in `/mekanism info` (16M/64M/256M cubes; 128k/1,024k/8,192k cables) | **tested** | X1: `0/16000000 FE`, `0/64000000 FE`, `0/256000000 FE`, `0/128000 FE`, `0/1024000 FE`, `0/8192000 FE` |
| overcharge clamps to the tier capacity | **tested** | X2: advanced cube reads exactly 16,000,000 after a 20,000,000 write; ultimate 256,000,000 |
| advanced cube → cable → consumer, stepped one tick at a time | **tested** | X3: +16,000 FE a step (the advanced cube's per-call rate), 128,000 in eight steps, cube 0 |
| advanced cable's own buffer in one tick | **tested** | X3b: charged 128,000, one stepped tick → consumer exactly 128,000, cable 0 |
| basic differential: full path and one-tick buffer | **tested** | X4: +4,000 a step (basic cube rate, under the 8,000 buffer) to 24,000 in six steps; X4b: cable charged 24,000 (clamped to its buffer) delivers exactly **8,000** in one tick |
| no-cable control | **tested** | X5: three stepped ticks, consumer 0, cube still 128,000 |
| counterfactual (cable omitted) | **tested** | bounded `SELFTEST=cubes`: FAIL `advanced cube->cable step 1 delivered 0 FE in total, expected 16000` + `EXIT:1` (`e2e-slice21-cubes-selftest.log`) |
| creative cube tier | **not ported** | upstream `CREATIVE(Long.MAX_VALUE, Long.MAX_VALUE)`; no tier block, no declaration |
| higher-tier crafting recipes | **not ported** | need unregistered alloy/circuit tiers; blocks are give-placed (see above) |
| cube/cable GUI, side configuration, configurator | **not ported** | the pre-existing recorded deviations for the basic tier, unchanged |

### Measured semantics (where the brief's wording met the artefact)

- **Per-tick delivery from a cube is capped by the cube tier's per-call rate** (4,000 basic,
  16,000 advanced — the slice-1 recorded deviation, now measured per tier under stepped ticks), so
  "charge the cube with one cable buffer and hold it all after one tick" is not this port's full-path
  behaviour; the cable's *buffer* is what leaves in one tick (X3b/X4b, charged directly). Upstream
  automation extract from a cube is unlimited; the cap is ours and is recorded.
- **The consumer is the Chemical Injection Chamber** (160,000 FE buffer), not the smelter the
  slice-20 assertion named: a smelter's 20,000 FE buffer cannot hold a 128,000 transfer, so at a
  smelter the assertion would have measured the receiver's ceiling, not the cable.
- One-tick transfers are measured under `/tick freeze` + `/tick step 1` with `data get block …
  energy` reads (no wait): an unfrozen shell round-trip spans several real-time ticks — the first
  slice-21 full attempt measured 16,000 FE delivered by a basic cable that only ever moves 4,000 a
  tick from its cube and 8,000 from its own buffer, and failed on the harness's tick count, not the
  cable (probes: `slice21-probe-tickfreeze.log`, `slice21-probe-cable-direct.log`).

### Harness defects fixed this slice (assertions unchanged)

1. **X4's "after one tick" sample** counted shell round-trips as ticks (above). Fixed by stepping
   the frozen game; the differential is now exact per step.
2. **The V1 first info read after relaunch** came back empty in full-leg attempts 1/3/4/5
   (`e2e-slice21-package-attempt{1,3-v1flake,4-v1flake,5-v1flake}.log`) at 5 and then 15 polls,
   while attempt 2 and bounded relaunch probes (`slice21-probe-v1relaunch.log`: identical
   save/quit/relaunch/place sequence, both read paths answer on poll 1 at ~20 TPS) pass — a
   load-dependent reply lag in the saturated slot queue, not a port defect (console `data get`
   reads of the same block entity answered throughout; a far-block probe proved the ctl player is
   operator, so the inspect-reach rule is not involved: `slice21-probe-reach.log`). Fixed in the
   harness only: a block-entity readiness poll at V1, `info_once` falls back to `ctl messages`
   when the log line has not flushed, and the read polls widen 5 → 30 (`chem_once` already polled
   30 for the same reason). Attempt 6 then passed end to end. The stale no-EXIT log
   `e2e-attempt-idle-timeout.log` was rename-preserved (`.stale-noexit`), never hand-edited.

### The ladder on the final 0.2.21 tree (pin `11cd443`)

| Step | Command | Result |
|---|---|---|
| tests (RED→GREEN) | `cargo test --offline` (forwarded) | red: 4 tier failures on draft constants; green: **164 passed** (`slice21-unit-red.log`, `slice21-final-test.log`) |
| lints | `cargo clippy --all-targets --offline -- -D warnings` (forwarded) | exit 0 (`slice21-final-clippy.log`) |
| format | `cargo fmt --check` (forwarded) | exit 0 (`slice21-final-fmt.log`) |
| recipe tables / art / tags | `tools/slice20-checks.sh` (forwarded) | green; 30 blocks in mineable/pickaxe (`slice21-final-recipe-tables.log`) |
| package, twice | `rm -f Cargo.lock && cargo horizon-mod build` | **298,107 B**, byte-identical twice, sha256 `eade8576d7cdc54d349ed2e2f1615a86311c3de962d22e8c66c2260f547e5d9b` (`slice21-build.log`, `slice21-build-second.log`) |
| registry check | `cargo horizon-mod check mekanism.hmod` (scoped-local env, `HORIZON_SDK_BASE=…/sdk/11cd443/channel`) | exit 0, `mekanism 0.2.21 (native-mod, format native-1/11cd443…/e59da90…, for 26.3)`, 460 entries (`slice21-final-check.log`) |
| fits, the pin / another build | `cargo horizon-mod fits … --build 11cd4438…` / `--build 0b14f8a` | `made for` / `fits`, both exit 0 |
| package gate | `python3 ports/tools/verify-sdk-package.py mekanism` | **1/1**, exit 0 |
| launcher build | `launcher-game.sh build mekanism --rebuild` | `native-11cd443-db374ea4ab23`, mekanism 0.2.21 (`slice21-launcher-build.log`) |
| full e2e | `build-slot.sh run --step e2e -- bash tools/e2e.sh` | **PASS + EXIT:0** (`e2e-slice21-package.log`) — X0–X5 above plus every prior family and the acid chain |
| bounded cubes | `bash tools/e2e-cubes.sh` | **PASS + EXIT:0** (`e2e-slice21-cubes.log`); `SELFTEST=cubes` **FAIL + EXIT:1** (`e2e-slice21-cubes-selftest.log`) |
| condensentrator legs | `tools/e2e-cond.sh`, `tools/e2e-cond-rev.sh` | both modes **PASS + EXIT:0**, both `SELFTEST` flips **FAIL + EXIT:1**, on the 0.2.21 bytes (`e2e-slice21-cond*.log`, `slice21-bounded-legs.log`) |

Scoped-local steps this slice: `check`/`fits` ran with `BUILD_LOCAL=1` in the environment (the
port's recorded precedent — the remote runner lacks the wasm32 SDK channel for them in some
ports; this run still forwarded and passed); unit/clippy/fmt/tables forwarded with `BUILD_LOCAL`
unset; e2e legs ran through `build-slot.sh` e2e steps on the launcher-built game.

### `## Upstream defects fixed`

None in the upstream artefact. One defect of ours was fixed before publication: the draft tier
constants (×2 cubes, ×3 cables, inherited from the slice-20 assertion text into the 0.2.20 draft)
contradicted the jar's ×4/×16 tables — the port now ships the jar's numbers, and the fixed
behaviour is proven by the red→green tier tests and X1's parsed capacities.

### Version arithmetic

0.2.18 (PR #1829 head, pin `0a875da`) → **0.2.19** mechanical repin re-cut at `11cd443`
(orchestrator, manifest-only) → **0.2.20** reconciled draft (tier content added, step-1 checkpoint
above; its fmt/pickaxe fixes land in these bytes) → **0.2.21**: one patch bump for the jar-constant
correction and final proof. The step-1 gate checkpoint (both gates exit 0 on the reconciled .20
tree) is recorded in the reconciliation section above; product code did not change after the
step-2 constant fix, so the package is the slice-21 build byte for byte.

### Changelog (0.2.21) — supersedes 0.2.20 (draft) and the 0.2.18 PR head

> **0.2.21 — the energy cube and universal cable tiers at the jar's constants, reconciled at pin
> `11cd443`.** Advanced/elite/ultimate energy cubes (16,000,000 / 64,000,000 / 256,000,000 FE) and
> universal cables (128,000 / 1,024,000 / 8,192,000 FE buffers) join the basic tier (4,000,000 FE,
> 8,000 FE) as one tier table on the existing block entities — cubes quadruple and cables grow
> sixteenfold per tier, read from the jar's `EnergyCubeTier`/`CableTier` initializers (the draft
> ×2/×3 numbers in the 0.2.20 draft were wrong and are corrected here). Proven in game with the
> game tick-stepped one tick at a time: every tier reports its capacity through `/mekanism info`
> and clamps overcharges to it; an advanced cube feeds a 160,000 FE consumer 16,000 FE a tick
> (its per-call rate) for 128,000 in eight ticks; the advanced cable itself delivers its whole
> 128,000 buffer in one tick against the basic cable's exactly 8,000; a no-cable control moves
> nothing; omit the cable and the first step assertion fails. Package: **460 entries, 298,107 B**,
> sha256 `eade8576d7cdc54d349ed2e2f1615a86311c3de962d22e8c66c2260f547e5d9b`; at pin `11cd443`;
> 164 tests, clippy `-D warnings` clean; full e2e `PASS + EXIT:0` with the condensentrator legs
> green in both modes.

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

### `## Next slice`

**Family:** config and upgrades — `FINDINGS.md` *Next slices* item 5, verbatim:

> **Config and upgrades**: `config/mekanism/…` usage/storage values, speed/energy upgrades
> (`ticksRequired`, `energyPerTick` multipliers), redstone control, side configuration, the
> Configurator, ejector.

Scoped to its first provable core — **speed and energy upgrades on the recipe machines** (the
upgrade items, one upgrade slot per machine, and the `ticksRequired`/`energyPerTick` multipliers
read from the jar's `Upgrade`/`UsageConfig` defaults first): it fits the `deep` tier as the same
machines shape (one more slot and two multipliers on the shared core — no new capability, entity
or renderer). **In-game assertion:** a charged Energized Smelter with one iron ore and a Speed
Upgrade installed completes the operation in the jar's reduced tick count (parsed `/mekanism
info` progress reaches the finish before the no-upgrade control's 200th tick, with the FE spent
asserted exactly), while an Energy Upgrade raises the accepted charge toward the multiplied
buffer and a no-upgrade differential smelter spends the plain 10,000 FE over 200 ticks.

## Slice 22 — speed and energy upgrades (0.2.22, 2026-12-11)

### The scope authority, quoted

Slice 21's *Next slice* above, from `FINDINGS.md` *Next slices* item 5. Scoped there to its first
provable core: speed and energy upgrades on the recipe machines, multipliers read from the jar
first. This slice is that core (`config/…` values, redstone control, side configuration, the
Configurator and the ejector stay gaps).

### What the jar says (numbers with their files)

Read from the pack jar `Mekanism-1.21.1-10.7.19.85.jar` (SHA-1
`b78945c40cfe7640408f3fd1e44da385a8c8b805`) with `javap` (analysis only; evidence
`../_shared/evidence/mekanism/slice22-javap-Upgrade.log`,
`slice22-javap-MekanismUtils.log`, `slice22-javap-GeneralConfig.log`):

| value | source | port |
|---|---|---|
| SPEED and ENERGY maxStack **8** each, ordinals **0 and 1** | `mekanism/api/Upgrade.class` static init (`bipush 8` twice; `$values` order SPEED, ENERGY, FILTER, CHEMICAL, MUFFLING, ANCHOR, STONE_GENERATOR) | `UpgradeKind::max` = 8, `ordinal()` 0/1 |
| saved shape: `upgrades` list of `{type: ordinal, amount}` | `Upgrade.saveMap`/`buildMap`/`getTag` | `read_upgrades`/`upgrades_patch` |
| `maxUpgradeMultiplier` default **10** | `GeneralConfig` (`defineInRange(..., 10, 1, ...)`) | `MAX_UPGRADE_MULTIPLIER = 10.0` |
| ticks `base * 10^(-speed/8)` truncated, min 1 | `MekanismUtils.getTicksD`/`getTicks` + `MathUtils.clampToInt` (`d2i`) | `UpgradeCounts::upgraded_ticks` |
| FE/tick `ceil(base * 10^(2*speed/8 - energy/8))` | `MekanismUtils.getEnergyPerTick` (`ceilToLong`) | `upgraded_usage` |
| buffer `base * 10^(energy/8)` truncated | `MekanismUtils.getMaxEnergy` (`clampToLong`) | `upgraded_capacity` |
| install installs at most the room to the cap, through a slot over 20 ticks | `TileComponentUpgrade.tickServer`/`addUpgrades` (`UPGRADE_TICKS_REQUIRED` 20) | `UpgradeCounts::install`; the slot and its delay are the recorded deviation below |

For the Energized Smelter (200 ticks, 50 FE/t, 20,000 FE — the port's measured baseline, below)
one Speed Upgrade is `200 * 10^(-1/8)` = 149.97.. → **149 ticks** at
`ceil(50 * 10^(1/4))` = **89 FE/t**, **13,261 FE** an operation; one Energy
Upgrade is `20,000 * 10^(1/8)` = 26,670.42.. → **26,670 FE** of buffer at
`ceil(50 * 10^(-1/8))` = 38 FE/t when it is the only kind installed.

### The surface gate, before any code

| surface | verdict |
|---|---|
| item registration (two plain items, jar art) | **present** — the gunpowder-template item shape every item here uses |
| install surface | **command harness** (`/mekanism upgrade speed\|energy [remove] <pos>`, op 2): the machines draw the vanilla furnace menu (no upgrade slot) and the factories draw none, so upstream's upgrade inventory slot is `blocked(vanilla-furnace-menu-slot)` here; the command consumes one item from the caller's main hand in the same transaction as the count write (the Configurator/mode precedent) |
| saved per-machine state | **present** — the upstream `upgrades` list in the block entity's compound, read back by `/data get block` and surviving relaunch (U7) |
| tick/FE effects on the shared core | **present** for the ten machines on `process_tick`/`process_gas_tick`/`process_factory_tick`/`process_gas_factory_tick` (3 item machines, 2 gas machines, 5 basic factories) |
| parsed info readout | **present** — add `, speed x/8, energy y/8`, effective capacity and upgraded tick denominator (U2–U4) |
| fluid/chemical-tank machines (washer, crystallizer, dissolution, oxidizer, infuser, separator, condensentrator) | `blocked(process_*_tick upgrade semantics)`: their ticks spend fluid/chemical per operation and the 1-tick machines would need operations-per-tick; the install command refuses them by name (`supports_upgrades`), no package behaviour faked |
| cubes and cables | take no upgrades here (storage/transmitters, not recipe machines) |

### Red → green

`../_shared/evidence/mekanism/slice22-unit-red.log`: **44 errors** on the untouched tree, first
`cannot find type UpgradeKind`. Then the pure counts/formulas, the saved-shape glue and the four
Part wirings made the crate green: **173 passed** (was 164; +7 `runtime::upgrade_tests`,
+2 `support::upgrade_glue_tests`), clippy `-D warnings` clean, fmt clean.

### Coverage — every family this slice ships

| family | status | proof |
|---|---|---|
| the two upgrade items (registration, jar art, lang, tab) and their recipes | **tested** | U0 give-able; U8 crafts both (`tools/carry_upgrades.py --check`: 4 carried files) beside every other carried recipe |
| install consumes one held item; an empty hand is refused by name | **tested** | U1: `installed 1 speed upgrade ... (speed 1/8, energy 0/8)`, hand count 0 after; second attempt answers `no mekanism:upgrade_speed in the main hand` |
| the cap is eight and a ninth is refused | **tested** | U3: eight installs on a fresh smelter, ninth answers `already holds the maximum of 8 speed upgrades`, hand keeps the ninth; unit `eight_each_is_the_jar_maximum_and_install_stops_there` |
| speed: 149 ticks at 89 FE/t (13,261 FE); the plain differential's measured 200 ticks / 10,000 FE in the same run | **tested** | U4 under `/tick freeze` + batched steps: at 148 ticks A reads progress 148 with 89 FE left (148×89 spent), B progress 148 with 2,600 left (148×50 spent); at 149 A has produced and spent 13,261 while B is at 149 unproduced; at 200 B produces having spent 10,000 |
| energy: the buffer is 26,670 FE and fills clamp to it through the capability | **tested** | U2 parsed `0/26670 FE`; U5 an advanced cube→cable fill stops at exactly 26,670 and a third tick moves nothing (the dynamic handler, not the harness clamp) |
| removal returns the item and restores the baseline | **tested** | U6: `removed 1 speed upgrade ... (speed 0/8, energy 0/8)`, item back in inventory, info denominator 200 again, next operation 199 ticks unfinished + 1 tick finished for exactly 10,000 FE; unit `removal_restores_the_baseline` |
| saved state survives relaunch | **tested** | U7: after save/quit/relaunch C still reads `26670/26670 FE ... energy 1/8` and `data get block ... upgrades` shows the `{amount: 1, type: 1}` entry |
| the counterfactual can fail | **tested** | `SELFTEST=upgrades` → `FAIL: selftest: the upgraded smelter was expected to still be working at tick 149...` + `EXIT:1` (`e2e-upgrades-selftest.log`) |
| gas machines/factories honour the same counts in their ticks | **tested (unit)** | the derivation is the one `upgraded_machine` helper all four Parts share; no separate in-game leg this slice (the smelter is the brief's proof machine) |
| CHEMICAL, FILTER, MUFFLING, ANCHOR, STONE_GENERATOR upgrades | **not ported** | kinds beyond this slice's scope; only SPEED/ENERGY items register |
| washer/crystallizer/dissolution/oxidizer/infuser/separator/condensentrator upgrades | **blocked(process_*_tick upgrade semantics)** | see the gate table; the command refuses them by name and their ticks are untouched |
| upstream's upgrade GUI slot and its 20-tick install delay | **blocked(vanilla-furnace-menu-slot)** | the command harness stands in (above); the delay is not modelled |
| `config/mekanism/…` usage/storage values, redstone control, side config, Configurator, ejector | **not ported** | the rest of FINDINGS item 5, unchanged gaps |

### The ladder (pin `11cd443`; one lease per step, `CARGO_INCREMENTAL=0`, no `--target-dir`)

| Step | Command | Result |
|---|---|---|
| tests RED | `cargo test --offline` on the untouched tree (forwarded, `BUILD_LOCAL` unset) | **44 errors**, `UpgradeKind` missing (`slice22-unit-red.log`) |
| tests | `cargo test --offline` (forwarded) | **173 passed** (`slice22-unit-final.log`, also refreshed into `sdk-test.log` for the package gate) |
| lints | `cargo clippy --all-targets --offline -- -D warnings` (forwarded) | exit 0 (`slice22-clippy-final.log`, refreshed into `sdk-clippy.log`) |
| format | `cargo fmt --check` (forwarded) | exit 0 after applying its nine hunks by hand (`slice22-fmt-final.log`; forwarded apply does not pull files back) |
| recipe tables / art / tags | `tools/slice20-checks.sh` (forwarded; carry list gains `upgrades`) | green, `4 carried files match the jar` for upgrades, 30 blocks (`slice22-recipe-tables.log`) |
| package, twice | `cargo horizon-mod build` (forwarded) | **308,185 B**, `cmp` identical twice, sha256 in the changelog (`slice22-build.log`, `slice22-build-second.log`) |
| registry check | `cargo horizon-mod check mekanism.hmod` (scoped-local env, `BUILD_LOCAL=1`, `HORIZON_SDK_BASE=…/sdk/11cd443/channel`) | exit 0 (`slice22-check.log`) |
| fits, the pin / another build | `cargo horizon-mod fits ... --build 11cd4438...` / `--build 0b14f8a` (scoped-local `BUILD_LOCAL=1`) | `made for` / `fits`, both exit 0 |
| package gate | `python3 ports/tools/verify-sdk-package.py mekanism` | **1/1**, exit 0 |
| launcher build | `launcher-game.sh build mekanism --rebuild` (slot step, `BUILD_LOCAL=1`: the launcher itself cannot run on the remote box) | `Compiling mekanism (1 of 1)`, `native-11cd443-4ffed4444f5c` (`slice22-launcher-build.log`) |
| bounded upgrades leg | `tools/e2e-upgrades.sh` (slot e2e step, `BUILD_LOCAL=1`) | **PASS + EXIT:0** (`e2e-upgrades.log`) |
| counterfactual | `SELFTEST=upgrades` on the same leg | **FAIL + EXIT:1** (`e2e-upgrades-selftest.log`) |
| cubes / condensentrator / acid legs | `tools/e2e-cubes.sh`, `e2e-cond.sh`, `e2e-cond-rev.sh`, `e2e-acid.sh` + their SELFTEST flips | all green on the 0.2.22 bytes (`slice22-bounded-legs.log`) |
| full package leg | `tools/e2e.sh` (slot e2e step, `BUILD_LOCAL=1`) | **PASS + EXIT:0** on attempt 3 (`e2e-slice22-package.log`) — B1 crafts twenty-one recipes, A1 gives forty-seven items; attempts 1–2 timed out at V2's fluid poll under load and are rename-preserved (`e2e-slice22-package-attempt{1,2}-fluidlag.log`) |

Scoped-local steps this slice: `check`/`fits` and the launcher build and the
e2e legs ran with `BUILD_LOCAL=1` in the environment (the port's recorded
precedent: the registry check wants the SDK channel the remote runner lacks
cleanly, and the launcher binary needs libraries the remote box does not
have); unit/clippy/fmt/tables/package-build forwarded with `BUILD_LOCAL`
unset.

### Harness defects found and fixed this slice (assertions unchanged)

1. **`say "mekanism upgrade $@"`** in the bounded leg sent only the first word
   (`/mekanism upgrade speed`, no position): inside double quotes `$@` is
   per-word. Attempt 1 died silently because the poll's `fail` ran inside a
   command substitution. Fixed to `$*` (the chemical family's shape) and the
   timeout now reports on stderr before returning; a standalone probe
   (`slice22-probe-upgrade.log`) proved the product path itself was sound.
2. **`tick step 148` steps nothing here**: the multi-tick form is refused
   (silently, since `ctl command` answers `ok:true` anyway), measured as
   progress 3 after a supposed 148 steps. The leg loops single `tick step 1`
   commands, and freezes the game *before* charging (attempt 2 leaked 4–6
   ticks between charge and freeze).
3. **`fluid_once`'s 30-poll window** timed out at V2 twice under the loaded
   queue, its "last" line being the persistence phase's identical insert.
   Widened to 150 passes (slice 21's info-poll widening, same class); attempt
   3 then passed. The stale no-EXIT log a forwarded sync pulled back
   (`e2e-attempt-idle-timeout.log`) was rename-preserved again
   (`.stale-noexit3`), restoring the bare-form gate.

### `## Upstream defects fixed`

None found in the artefact. The formulas, caps and saved shape above are the
jar's own; the one wrong number found this slice was in this port's own
first draft of the eight-of-each unit test (it expected five times the draw
the formula gives at full speed *and* full energy), corrected before any
production code existed.

### Deviations this slice records

- **Install/remove are commands, not the GUI slot.** Upstream installs from an
  upgrade inventory slot over 20 ticks and uninstalls from its GUI window;
  this port draws no machine GUI of its own (the vanilla furnace menu, and no
  menu for the factories), so `/mekanism upgrade speed|energy [remove]` is
  the surface, consuming/returning one main-hand item transactionally. The
  20-tick install delay is not modelled.
- **A creative hand installs without consuming** (and a removal into a
  creative hand duplicates the item), the SDK's creative-exchange rule the
  gauge dropper already records; the in-game proof switches to survival for
  the consume/return assertions.
- **Capacity lives in a per-entity handler.** The declared buffer's capacity
  is fixed per block, so the ten upgradeable machines answer `horizon:energy`
  themselves (`MachineEnergy`), insert-only as before, clamping every fill to
  `base * 10^(energy/8)` in the saved `energy` int. Removing energy upgrades
  while over the shrunken buffer clamps on the next read, as a shrink must.
- **Gas totals scale with the shorter operation.** A speed-upgraded gas
  machine spends its deterministic per-tick gas for fewer ticks; upstream's
  randomized-consumption mean multiplier is the slice-5 recorded deviation,
  unchanged.
- **Recipes use iron for the infused alloy** (alloy tiers are not registered);
  the dusts and glass are the jar's own ingredients. The other five upgrade
  kinds' items and recipes are not carried.

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

### Changelog (0.2.22) — supersedes 0.2.21

> **0.2.22 — speed and energy upgrades on the shared recipe-machine core.**
> The Speed and Energy Upgrade items (the jar's art, names, tab entries and
> stand-in recipes over the registered osmium/gold dusts) install into a
> machine's saved `upgrades` counts — at most eight of each kind, upstream's
> `Upgrade` caps, saved in upstream's `{type, amount}` list shape — through
> `/mekanism upgrade speed|energy [remove]`, consuming one held item in the
> same transaction. The jar's `MekanismUtils` formulas follow on all ten
> shared-core machines (the three item machines, the two gas machines, the
> five basic factories): ticks `base x 10^(-speed/8)`, FE per tick
> `base x 10^(2*speed/8 - energy/8)`, buffer `base x 10^(energy/8)`, with
> `maxUpgradeMultiplier` 10. Proven in game under a frozen, tick-stepped
> game: one Speed Upgrade smelts in **149 ticks at 89 FE/t (13,261 FE)**
> against the plain differential's measured **200 ticks / 10,000 FE** in the
> same run; one Energy Upgrade raises the accepted charge to exactly
> **26,670 FE** through the energy capability itself and no tick pushes past
> it; the ninth upgrade is refused at the cap; removal returns the item and
> restores the plain baseline; the counts survive a save and relaunch in the
> saved list; and both new recipes craft. Package: **468 entries, 308,185 B**,
> sha256 `bc2cb07f55e1d88f4dda6a5abcb7d181105746d6b1b4ddaa9a23823dafbc9c73`;
> at pin `11cd443`; 173 tests, clippy `-D warnings` clean.

### `## Next slice`

**Family:** the advanced/elite/ultimate factory tiers — `FINDINGS.md` *Next slices* item 3
("advanced/elite/ultimate factories"), the factory half of the tier table slice 21 did for
cubes and cables. Measured from the jar this session (`FactoryTier` static init):
BASIC 3 processes, ADVANCED **5**, ELITE **7**, ULTIMATE **9** processes, with each factory's
buffer at the slice-7 rule (`max(base storage / 2, base usage) x processes`) and gas factories'
shared tank at 210 per process. It fits the `deep` tier as the same machines shape (the
five basic factories' Part over a wider process count — no new capability, entity or
renderer), and upgrades now compose with it (the counts above derive each process's
operation). **In-game assertion:** an Advanced Smelting Factory (5 processes) with five ore
in its five input slots finishes five ingots for 5 x 10,000 FE and reports
`0/50000 FE (5 processes), progress 0/200` through `/mekanism info` before the run, while a
basic factory with the same five ore inputs finishes only three inputs' worth in the same
ticks and an Ultimate Purifying Factory (9 processes) draws exactly 9 x 200 oxygen for nine
ore into 27 clumps; `SELFTEST=factory-tiers` omitting one input slot flips the count.

## Slice 23 — advanced/elite/ultimate factory tiers (0.2.23, 2026-12-11)

### The scope authority, quoted

Slice 22's *Next slice* above, from `FINDINGS.md` *Next slices* item 3. This slice is that
item's factory half: the same five factory Parts over wider process counts, upgrades composing.

### What the jar says (numbers with their files)

Read from the pack jar `Mekanism-1.21.1-10.7.19.85.jar` (SHA-1
`b78945c40cfe7640408f3fd1e44da385a8c8b805`; evidence
`../_shared/evidence/mekanism/slice23-javap-FactoryTier.log`,
`slice23-javap-Factory-buffer.log`, `slice23-jar-factory-recipes.log`):

| value | source | port |
|---|---|---|
| `FactoryTier` processes BASIC **3**, ADVANCED **5**, ELITE **7**, ULTIMATE **9** | `mekanism/common/tier/FactoryTier` static init (`iconst_3`/`iconst_5`/`bipush 7`/`bipush 9` beside `BaseTier.BASIC/ADVANCED/ELITE/ULTIMATE`) | `FactoryTier::processes()` widened; `ADVANCED/ELITE/ULTIMATE_FACTORY_PROCESSES` |
| buffer = `clamp(max(storage x 0.5, usage) x processes)` | `mekanism/common/blocktype/Factory.setMachineData` energy lambda (`slice23-javap-Factory-buffer.log`) — the slice-7 rule | `factory_capacity(base, usage, processes)` per tier (table below) |
| gas factories' shared tank at **210 per process** | the slice-7 `factory_tank` rule at the new counts | 630 basic, **1,050** advanced, **1,470** elite, **1,890** ultimate |
| tier crafting recipes `ACA/IPI/ACA` over the tier's alloy + circuit tags, `c:ingots/{iron,osmium,…}`, centre = previous tier's factory (basic over the base machine) | jar `data/mekanism/recipe/factory/<tier>/<kind>.json` (`slice23-jar-factory-recipes.log`) | **not carried** — see Deviations |

Buffers by tier (item factories / injecting / purifying): BASIC 30,000 / 240,000 / 120,000;
ADVANCED **50,000 / 400,000 / 200,000**; ELITE **70,000 / 560,000 / 280,000**; ULTIMATE
**90,000 / 720,000 / 360,000** FE. Per-process operation cost is unchanged from slice 7
(10,000 FE item machines, 40,000 purifying, 80,000 injecting; gas 200 units a process).

### The surface gate, before any code

| surface | verdict |
|---|---|
| 15 new blocks (5 kinds x 3 tiers), settings/loot/lang from the basic factories | **present** — `tools/carry_factories.py` (77 carried files, `--check` green in the tables log) |
| the shared factory Part widened to 5/7/9 processes (slots, saved progress int array, shared buffer/tank) | **present** — slice 7's `FactoryDecl`/`GasFactoryDecl` tables gain the tier rows; the container is hand-driven (`item replace block … container.N`), so no menu shape gates it |
| parsed `/mekanism info` process readout | **present** — already prints `(N processes)` from the declaration |
| upgrades composing over the wider counts | **present** — slice 22's counts derive each process's operation; F4 below |
| tier crafting recipes | `blocked(alloy/circuit tiers not registered)` — the jar's alloy (`mekanism:alloys/<tier>`) and circuit (`c:circuits/<tier>`) tags name items this port does not register, the slice-21 higher-cube/cable reason copied; the blocks are give-placed and no stand-in recipe is faked |

### Red → green

`../_shared/evidence/mekanism/slice23-unit-red.log`: compile errors on the untouched tree,
first `cannot find value ADVANCED_SMELTING_FACTORY`. Then the tier table, the widened
declarations and the content made the crate green: **181 passed** (was 173), clippy
`-D warnings` clean, fmt clean after the forwarded diff was applied by hand.

### Coverage — every family this slice ships

| family | status | proof |
|---|---|---|
| the 15 blocks give-able, placeable, reporting jar buffer + process count | **tested** | F0: all fifteen read `0/<buffer> FE (5\|7\|9 processes), progress 0/200` (`e2e-slice23-factories.log`) |
| Advanced Smelting Factory: 5 ore → 5 ingots for exactly 50,000 FE; pre-run `0/50000 FE (5 processes), progress 0/200` | **tested** | F1 (frozen, stepped): progress 100 at 25,000 FE spent after 100 ticks, exactly 0 FE after 200, `output minecraft:iron_ingot x5` |
| Basic differential: same ticks finish only its 3 inputs (30,000 FE) | **tested** | F1/F2 beside the advanced run: `x3` ingots, 0 FE |
| Ultimate Purifying Factory: 9 ore → 27 clumps, exactly 1,800 oxygen (9 x 200) | **tested** | F3: `output mekanism:clump_iron x27`, neighbour tank `2200/64000` after a 4,000 insert, 360,000 FE spent exactly |
| Elite tier operations | **tested (info + unit)** | F0 reports the 7-process buffers for all five elite kinds; the operation core is the same Part the advanced/ultimate legs run, and the tier math is unit-tested (`factory_capacity`/`factory_tank` at 5/7/9) |
| gas factories' shared tanks at 210/process (1,050/1,470/1,890) | **tested (unit + ultimate leg)** | `factory_tank` rows in runtime tests; the ultimate purifying leg draws through the widened tank |
| the widened progress arrays survive save + relaunch mid-operation | **tested** | F1b: stalled at progress 100 with 0 FE, saved, relaunched, both arrays read 100, then recharged and finished exactly |
| a Speed Upgrade composes over the advanced processes | **tested** | F4: `progress 0/149`, buffer unchanged at 50,000 |
| the counterfactual can fail | **tested** | `SELFTEST=factory-tiers` omits the fifth input slot → `FAIL: selftest: with one input slot omitted the advanced factory made 4 ingots…` + `EXIT:1` (`e2e-slice23-factories-selftest.log`) |
| tier crafting recipes (`ACA/IPI/ACA` over alloy/circuit tiers) | **not ported** | `blocked(alloy/circuit tiers not registered)` — gate table above; no stand-in recipe faked |
| higher-tier loot/tags | **carried** | 45 declared blocks in `mineable/pickaxe` with loot tables (tables log); the factories leg gives/places/reads each block but does not break one for its drop |
| creative factory tier, factory GUI/side-config/ejector | **not ported** | unchanged gaps (FINDINGS items 3 remainder, 5, 6) |

### The ladder (pin `11cd443`; one lease per step, `CARGO_INCREMENTAL=0`, no `--target-dir`)

| Step | Command | Result |
|---|---|---|
| tests RED | `cargo test --offline` on the untouched tree (forwarded, `BUILD_LOCAL` unset) | compile errors, `ADVANCED_SMELTING_FACTORY` missing (`slice23-unit-red.log`) |
| tests | `cargo test --offline` (forwarded) | **181 passed** (`slice23-unit.log`, refreshed into `sdk-test.log` for the package gate) |
| lints / format | `cargo clippy --all-targets --offline -- -D warnings`, `cargo fmt --check` (forwarded) | exit 0 (`slice23-clippy.log`, `slice23-fmt-final.log`) |
| recipe tables / art / tags | `tools/slice20-checks.sh` (forwarded; carry list gains `factories`) | green: `77 carried files match the jar`, 45 blocks in `mineable/pickaxe` (`slice23-recipe-tables.log`) |
| package, twice | `cargo horizon-mod build` (forwarded) | **337,695 B** twice, sha256 in the changelog (`slice23-build.log`, `slice23-build-second.log`) |
| registry check / fits | `cargo horizon-mod check` / `fits --build 11cd4438…` and `--build 0b14f8a` (scoped-local `BUILD_LOCAL=1`, per the slice-22 precedent: the logs show local slot execution with no forwarding line) | exit 0, `made for` / `fits` (`slice23-check.log`, `slice23-fits-pin.log`, `slice23-fits-other.log`) |
| package gate | `python3 ports/tools/verify-sdk-package.py mekanism` | **1/1**, exit 0, 181 tests (`slice23-verify-package.log`) |
| launcher build | `launcher-game.sh build mekanism --rebuild` (slot step, `BUILD_LOCAL=1`) | `Compiling mekanism (1 of 1)`, `native-11cd443-34f0a8607def`, mekanism 0.2.23 (`slice23-launcher-build.log`) |
| bounded factories leg | `tools/e2e-factories.sh` (slot e2e step, `BUILD_LOCAL=1`) | **PASS + EXIT:0** (`e2e-slice23-factories.log`, attempts 1–2 preserved) |
| counterfactual | `SELFTEST=factory-tiers` on the same leg | **FAIL + EXIT:1** on the flipped count (`e2e-slice23-factories-selftest.log`) |
| upgrades / cubes / acid legs | `tools/e2e-upgrades.sh`, `e2e-cubes.sh`, `e2e-acid.sh` + their SELFTEST flips (slot e2e step, `BUILD_LOCAL=1`) | all green on the 0.2.23 bytes (`slice23-bounded-legs.log`) |
| full package leg | `tools/e2e.sh` (slot e2e step, `BUILD_LOCAL=1`) | **PASS + EXIT:0** (`e2e-slice23-package.log`) — attempts 1–2 rename-preserved (V2 fluid-reply lag), attempt 3 (storage give lag), attempt 4 (machine restart SIGTERM, no product failure) |

Scoped-local steps this slice: `check`/`fits`, the launcher build and the e2e legs ran with
`BUILD_LOCAL=1` (predecessor precedent for check/fits; the launcher binary needs libraries the
remote box does not have); unit/clippy/fmt/tables/package-build forwarded with `BUILD_LOCAL`
unset. The package bytes did not change after the predecessor's build (source mtimes precede
the `.hmod`; sha256 re-verified this session), so the package was not rebuilt.

### Harness defects found and fixed this slice (assertions unchanged)

1. **The factories leg's progress parser read the x coordinate.** `progress1_at` took the
   first integer of the `data get` chat line — `0, 64, 0 has…` — so attempt 1 read 0/4/0 at
   x=0/4/0 while the FE spend (25,000 = 100 ticks x 250) proved the processes advancing. It
   now takes the first entry after `block data:` (the last entry is the empty fifth process
   in the selftest, whose progress is 0 by construction).
2. **The relaunch check leaked ~96 ticks.** A relaunched game ticks before the freeze lands
   (attempt 2 read progress 196, not 100). F1b now stalls all three factories at 0 FE before
   saving — the full e2e's established persistence pattern — then recharges exactly the FE
   the second hundred ticks spend.
3. **The selftest failed on FE before the count flip.** With four processes the spend
   differs by construction, so the exact-FE assertions now run after the counterfactual
   check; the PASS run asserts the same FE values.
4. **V2's fluid reply was throttled past the poll window** (full attempts 1–2; a bounded
   probe of the identical placement answered on pass 1, `slice23-probe-v2.log`). V2 now
   fills the washer through `washer_water_1000`, the saved-data pattern of the existing
   `acid_tank_1000`: retry only while the saved amount is 0 (cannot double-insert), amount
   compared as a number, fluid checked in the saved `fluids[0]`. The exact chat wording
   stays asserted at the leg's other fluid inserts.
5. **A give can land after the craft scripts' fixed wait** (full attempt 3: `missing
   ingredient mekanism:nugget_uranium`, with the give visible in the game log moments
   later). `craft_family.load` and `craft_check.setup` now poll the inventory (read-only,
   bounded) until the given stacks land; `place`/`find` still fail if they never do.
6. **The stale no-EXIT log was rename-preserved** (`e2e-attempt-idle-timeout.log` →
   `.stale-noexit4`, bytes untouched), restoring the bare-form e2e gate.

### `## Upstream defects fixed`

None found in the artefact. The tier table, buffer rule and tank rule above are the jar's
own; the wrong numbers this slice were in this port's own first harness draft (items 1–3).

### Deviations this slice records

- **No crafting recipes for the higher tiers.** The jar's recipes need the alloy and circuit
  tiers (`mekanism:alloys/<tier>`, `c:circuits/<tier>`) this port does not register — slice
  21's recorded reason for the higher cubes/cables, copied. The fifteen blocks are
  give-placed; registering those tiers is the recorded follow-on (Next slice).
- **Block models are the basic kind's**, per tier: upstream's per-tier composite differs only
  in its front-LED colour, which the port's simplified machine model does not draw at any
  tier (slice 7's recorded shape).
- **The `facing` x `open` blockstate deviation** of every machine here applies unchanged.

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

### Changelog (0.2.23) — supersedes 0.2.22

> **0.2.23 — the advanced/elite/ultimate factory tiers.**
> The fifteen higher factory blocks (smelting, enriching, crushing, injecting, purifying at
> ADVANCED/ELITE/ULTIMATE) join the basic factories on the same Part at the jar's
> `FactoryTier` process counts — **5, 7 and 9 processes** against basic's 3 — with each
> buffer at the slice-7 rule `max(storage/2, usage) x processes` (item factories 50,000 /
> 70,000 / 90,000 FE, injecting 400,000 / 560,000 / 720,000, purifying 200,000 / 280,000 /
> 360,000) and the gas factories' shared tank at 210 a process (1,050 / 1,470 / 1,890).
> Speed/energy upgrades compose over the wider counts exactly as slice 22 derived them.
> Proven in game under a frozen, tick-stepped game: an Advanced Smelting Factory turns five
> ore into five ingots for exactly 50,000 FE while a basic factory beside it finishes only
> its three inputs' worth in the same 200 ticks; an Ultimate Purifying Factory draws exactly
> 1,800 oxygen for nine ore into 27 clumps; the five- and nine-wide progress arrays survive
> a save and relaunch; one Speed Upgrade takes the advanced processes to the jar's 149
> ticks; and omitting the fifth input slot flips the count to four. No tier recipes ship —
> they need the alloy and circuit tiers this port does not register yet. Package:
> **543 entries, 337,695 B**, sha256
> `5628908ae3aca756e21641983420831b855ed860f9dd9e42cb2d81967dfc07a8`; at pin `11cd443`;
> 181 tests, clippy `-D warnings` clean.

### `## Next slice`

**Family:** the Metallurgic Infuser and the alloy family — `FINDINGS.md` *Next slices*
item 7, with item 3's remainder riding on it. The infuser is the machine that makes the
alloys (`mekanism:alloys/basic|infused|reinforced|atomic`) from a dust and an ingot-type
input at the jar's FE/tick figures, and the alloys (with the circuit tiers) are exactly what
every higher-tier recipe this port currently stand-ins or omits needs: slice 21's cubes/
cables, slice 23's factories and slice 22's upgrade recipes (iron standing in for infused
alloy) all name them. It fits the `machines` tier as the now-standard shape (one more
two-input recipe machine on the shared chemical/item cores over the registered dusts and
ingots — no new capability, entity or renderer; the alloy items are plain content).
**In-game assertion:** a charged Metallurgic Infuser with the jar's basic-alloy inputs
(iron dust + osmium ingot family, counts re-derived from the jar this session) finishes the
jar's tick count for exactly the jar's FE, read through `/mekanism info` progress before and
after, the alloy stack asserted in the output slot and both inputs consumed, while a
wrong-input control spends nothing; then one basic alloy crafts into the next recipe tier up.
`SELFTEST=infuser` flipping the expected output count must fail. (Exact FE/tick numbers to
be measured from the jar first, as every slice here has done.)

## Slice 24 — the Metallurgic Infuser and the alloy family (0.2.24, 2026-12-12)

### The scope authority, quoted

Slice 23's *Next slice* above, from `FINDINGS.md` *Next slices* item 7 (with item 3's
remainder riding on it). The brief re-derived the family from the jar first, and the jar
corrected the slice-23 guess in two places, recorded here rather than silently: the
infuser takes an item **plus an infuse chemical**, not two items, and there is **no basic
alloy item** — the family is infused, reinforced and atomic, chained by the
`mekanism:alloys/<tier>` tags over `c:alloys/<advanced|elite|ultimate>`.

### What the jar says (numbers with their files)

Read from the pack jar `Mekanism-1.21.1-10.7.19.85.jar` (SHA-1
`b78945c40cfe7640408f3fd1e44da385a8c8b805`; evidence
`../_shared/evidence/mekanism/slice24-jar-infuser.log`):

| value | source | port |
|---|---|---|
| 200 ticks per operation | `TileEntityMetallurgicInfuser.BASE_TICKS_REQUIRED` (`javap -constants`) | `METALLURGIC_TICKS = 200` |
| infusion tank **1,000** units | `MAX_INFUSE = 1000l`, the tank's `BasicChemicalTank` capacity in `getInitialChemicalTanks` | `METALLURGIC_TANK = 1_000` |
| usage **50 FE/t**, storage **20,000 FE** | `UsageConfig.metallurgicInfuser` (`50l`), `StorageConfig.metallurgicInfuser` (`20_000l, 1`) | `METALLURGIC_USAGE`, `METALLURGIC_CAPACITY`; one operation 10,000 FE |
| both inputs consumed **at the finish** | every jar row carries `per_tick_usage: false`; `createNewCachedRecipe` then builds `TwoInputCachedRecipe.itemChemicalToItem`, not the constant-usage cache | `process_infusing_tick` spends item + chemical on the 200th tick |
| alloy rows: copper + **10 redstone** -> infused; infused + **20 diamond** -> reinforced; reinforced + **40 refined obsidian** -> atomic | jar `recipe/metallurgic_infusing/alloy/{infused,reinforced,atomic}.json` | generated rows (`tools/gen_metallurgic.py`) |
| block `facing` only, no `active`; self-drop loot; shaped `IFI/ROR/IFI` over iron/furnace/redstone/osmium | jar `blockstates/metallurgic_infuser.json`, `loot_table/blocks/metallurgic_infuser.json`, `recipe/metallurgic_infuser.json` | barrel template (`facing` x `open`, the machines' recorded deviation) over the jar's own element model; the recipe in 26.3 shape over this port's osmium ingot |

### The surface gate, before any code

| surface | verdict |
|---|---|
| energy buffer (insert-only, declared) | **present** — `machine_battery(20_000)`, the washer's shape; the dynamic upgradeable handler is **not** used |
| item slots in/out (3-slot furnace container) | **present** — `container()`, input 0 / output 2 |
| chemical tank (1,000 units, saved `chemical` + `amount`) | **present** — the port's own `mekanism:chemical` capability (`ChemicalTank` at `METALLURGIC_TANK`), the gas machines' shape; upstream's tank predicate (only a chemical with a row for the *current input item*) is not modelled on the handler — the machine itself resets on a wrong pair, so a foreign insert of a useless chemical is stored but never spent (the gas machines' recorded shape) |
| tick conversion | **present** — a `BlockEntityPart` tick over `process_infusing_tick`; the neighbour pull (`infusing_pull` / `metallurgic_draw`) asks for one operation's chemical only when the machine could work, the crystallizer's recorded deviation (no pipes) |
| info readout | **present** — `metallurgic_info_text`: buffer, progress, input, `infuse <chemical> <amount>/1000`, output |
| saved state | **present** — FE/progress in the BE compound, the tank in `chemical`/`amount` (`read_tank`/`write_tank`), slots in the container |
| upstream's infusion fill slot (converts an infuse-material item into tank units) | **not modelled** — a container convenience, recorded as a deviation like the washer's and crystallizer's fill slots; the tank is filled through `mekanism:chemical` (neighbour pull / harness insert) |
| upgrades on the infuser | `blocked(process_*_tick upgrade semantics)` — slice 22's shipped verdict, unchanged: `supports_upgrades` still refuses it by name (pinned by `only_the_shared_core_machines_take_upgrades`) |
| upstream's upgrade GUI slot and 20-tick install delay | `blocked(vanilla-furnace-menu-slot)` — slice 22's shipped verdict, unchanged |

### Red → green

`../_shared/evidence/mekanism/slice24-unit-red.log`: **31 errors** on the untouched tree,
first `cannot find type InfusingRecipe`. Then the pure rules, the generated table and the
glue made the crate green: **190 passed** (was 181; +7 `runtime::metallurgic_tests`,
+2 `support::metallurgic_glue_tests`), clippy `-D warnings` clean, fmt clean.

### Coverage — every family this slice ships

| family | status | proof |
|---|---|---|
| the infuser block, its 20,000 FE buffer, 200 ticks, three slots, 1,000-unit tank | **tested** | I0/I2: `0/20000 FE, progress 0/200, input empty x0, infuse empty 0/1000, output empty x0`, then progress 199/200 at 50 FE left after 199 stepped ticks |
| infused alloy: copper ingot + 10 redstone -> `alloy_infused`, exactly 10,000 FE, both inputs consumed, chemical spent at the finish | **tested** | I1–I3: neighbour tank reads 0 after the pull, machine tank reads `infuse mekanism:redstone 10/1000` mid-operation and empty at the finish, output `mekanism:alloy_infused x1`, FE 0 |
| reinforced alloy: infused + 20 diamond -> `alloy_reinforced` | **tested** | I3 in the same stepped run, neighbour diamond tank loses exactly 20 |
| atomic alloy: reinforced + 40 refined obsidian -> `alloy_atomic` | **tested** | I3, neighbour tank loses exactly 40 |
| the pair is the recipe key (dirt + bio -> podzol, beside dirt + fungi -> mycelium in the table) | **tested** | I3 dirt differential makes podzol for 10 bio; unit `the_alloy_rows` pins both dirt rows and the copper+diamond non-row |
| wrong input (diamond + redstone) spends no FE and draws no chemical | **tested** | I2/I3 control: FE reads 10,000 after 199 ticks and progress 0/200 at the end, its neighbour tank still reads 10 |
| the counterfactual can fail | **tested** | `SELFTEST=infuser` leaves the main tank empty → `FAIL: selftest: …` + `EXIT:1` (`e2e-slice24-infuser-selftest.log`) |
| the infuser block's own crafting recipe (jar pattern over this port's osmium ingot) | **tested** | B1 in the full leg: `metallurgic infuser: 4 iron + 2 furnaces + 2 redstone + osmium -> mekanism:metallurgic_infuser`, osmium consumed (22nd shaped recipe) |
| the infuser's loot table; the block and three alloys give-able | **tested** | B2 (full leg, the block joins A1/A2/B2's lists) and I0 gives |
| the other 17 carried metallurgic rows (blackstone, clay, mossy, sand, ...) in a real infuser | **tested (unit)** | table generated from the jar (`tools/gen_metallurgic.py --check`: 20 rows from 37 recipes, 18 skipped with reasons); the tick core is the one the alloy legs run |
| control circuits, bronze, enriched iron/steel, netherite and refined-obsidian dusts, the Biomes We've Gone compat rows | **not ported** | their outputs/inputs are not registered (`tools/gen_metallurgic.py` prints each skip); registering the circuit tiers is a later slice |
| upgrades, side configuration, the Configurator, ejector, machine GUI, `active` front | `blocked(process_*_tick upgrade semantics)` / `blocked(vanilla-furnace-menu-slot)` / not ported | gate table above; the barrel template's unused `open` state stands in for upstream's (absent) `active` |

### The ladder (pin `11cd443`; one lease per step, `CARGO_INCREMENTAL=0`, no `--target-dir`)

| Step | Command | Result |
|---|---|---|
| tests RED | `cargo test --offline metallurgic_tests` on the untouched tree (forwarded, `BUILD_LOCAL` unset) | **31 errors**, `InfusingRecipe` missing (`slice24-unit-red.log`) |
| tests | `cargo test --offline` (forwarded; re-run on the post-fmt tree) | **190 passed** (`slice24-unit-final.log`, refreshed into `sdk-test.log` for the package gate) |
| lints / format | `cargo clippy --all-targets --offline -- -D warnings`, `cargo fmt --check` (forwarded) | exit 0 (`slice24-clippy-final.log`, `slice24-fmt-final.log`) |
| recipe tables / art / tags | `tools/slice20-checks.sh` (forwarded; gen gains `metallurgic`, carry gains `infuser`) | green: `20 rows from 37 recipes, 18 skipped`, `12 carried files match the jar`, 46 blocks (`slice24-recipe-tables.log`) |
| package, twice | `cargo horizon-mod build` (forwarded) | **352,454 B**, `cmp` identical twice, sha256 in the changelog (`slice24-build.log`, `slice24-build-second.log`) |
| registry check / fits | `cargo horizon-mod check` / `fits` (scoped-local `BUILD_LOCAL=1` with `HORIZON_SDK_BASE=…/sdk/11cd443/channel`, per the slice-22/23 precedent) | exit 0 (`slice24-check.log`, `slice24-fits.log`) |
| package gate | `python3 ports/tools/verify-sdk-package.py mekanism` | **1/1**, exit 0 |
| launcher build | `launcher-game.sh build mekanism --rebuild` (slot step, `BUILD_LOCAL=1`) | `native-11cd443-6f02613483c7`, mekanism 0.2.24 (`slice24-launcher-build.log`) |
| bounded infuser leg | `tools/e2e-infuser.sh` (slot e2e step, `BUILD_LOCAL=1`) | **PASS + EXIT:0** (`e2e-slice24-infuser.log`; attempt 1 rename-preserved — the harness's own control-line substring missed the infuse segment, the product state in that log is the asserted one) |
| counterfactual | `SELFTEST=infuser` on the same leg | **FAIL + EXIT:1** on the flipped output (`e2e-slice24-infuser-selftest.log`) |
| factories / upgrades / cubes / acid legs | their bounded legs + SELFTEST flips (slot e2e step, `BUILD_LOCAL=1`) | all green on the 0.2.24 bytes (`slice24-bounded-legs.log`) |
| full package leg | `tools/e2e.sh` (slot e2e step, `BUILD_LOCAL=1`) | **PASS + EXIT:0** (`e2e-slice24-package.log`) — B1 crafts twenty-two recipes, A1 gives forty-nine items and twenty-one blocks; attempt 1 rename-preserved (V2 washer timing, the slices 21–23 flake class; the washer is untouched by this slice) |

Scoped-local steps this slice: `check`/`fits`, the launcher build and the e2e legs ran with
`BUILD_LOCAL=1` (the slice-22/23 precedent); unit/clippy/fmt/tables/package-build forwarded
with `BUILD_LOCAL` unset.

### `## Upstream defects fixed`

None found in the artefact. The jar's numbers, rows and block recipe above are its own;
the two corrections this slice makes are to this port's own earlier guesses (slice 23's
*Next slice* described a two-item infuser and a basic alloy item; the jar has neither),
recorded in the scope note rather than as upstream defects.

### Deviations this slice records

- **No infusion fill slot.** Upstream converts an infuse-material item placed in the
  infusion slot into tank units; this port draws no such slot (the washer's and
  crystallizer's fill-slot deviation), so the tank is filled through
  `mekanism:chemical`: a neighbour pull for the operation about to run, or the harness
  insert. The tank predicate (only a chemical with a row for the current input item) is
  likewise not enforced on insert; the machine resets on a wrong pair instead.
- **The block model is the jar's element model over the barrel template**, whose
  `facing` x `open` blockstate stands in for upstream's `facing`-only one; `open` is
  never set. The jar model has no `active` variant to lose.
- **No upgrades, no tier recipes for the alloys' consumers.** The alloy items register
  now, but the higher-tier cube/cable/factory recipes that name them still ship without
  recipes (their other ingredients — the circuit tiers — are not registered), and the
  infuser itself takes no upgrades per the blocked verdicts above.

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices,rust-review,rust-port

### Changelog (0.2.24) — supersedes 0.2.23

> **0.2.24 — the Metallurgic Infuser and the alloy family.**
> The infuser joins the machine family: an item plus an infuse chemical over 200 ticks at
> 50 FE/t (10,000 FE an operation) in a 20,000 FE insert-only buffer, its chemical held in
> a 1,000-unit tank answered through `mekanism:chemical` and spent when the operation
> finishes, not per tick. The alloy chain runs copper ingot + 10 redstone -> infused
> alloy, infused + 20 diamond -> reinforced, reinforced + 40 refined obsidian -> atomic —
> three new plain items in the jar's art — beside the jar's vanilla conversion rows
> (gilded blackstone, slime from clay, mossy stone and stone brick, podzol and mycelium
> from dirt, sand to dirt): 20 rows of the jar's 37 metallurgic_infusing recipes, the
> other 17 naming outputs this port does not register. The infuser block crafts from the
> jar's own pattern over this port's osmium ingot. Proven in game under a frozen,
> tick-stepped game: each tier finishes at tick 200 for exactly 10,000 FE with its
> chemical drawn from the neighbour tank and spent at the finish and both inputs
> consumed, a wrong-input control spends nothing and draws nothing, and omitting the
> chemical flips the output. Package: **561 entries, 352,454 B**, sha256
> `91aa5ce81e9e759f12632a8dd1838cd88871a46d87afe2d24e59a98240f7c99c`; at pin `11cd443`;
> 190 tests, clippy `-D warnings` clean.

### `## Next slice`

**Family:** the control-circuit tiers — `FINDINGS.md` *Next slices* item 3's remainder
(the circuits slice 21–23's recipes stand in for): `mekanism:basic_control_circuit`
(osmium ingot + 20 redstone in the infuser this slice built) and the advanced/elite/
ultimate circuits chained through it (infused rows in the jar). They fit the same
`machines` shape — plain items plus four generated infusing rows, no new capability —
and they are what the higher-tier cube, cable, factory and upgrade recipes name.
**In-game assertion:** a charged infuser with an osmium ingot and 20 redstone infuse
finishes a `basic_control_circuit` in 200 ticks for exactly 10,000 FE with both inputs
consumed, and one advanced circuit crafts/finishes the next tier up; a wrong-input
control spends nothing and `SELFTEST=circuits` flipping the output fails.

## Slice 25 — the control-circuit tiers (0.2.25, 2026-12-12)

### The scope authority, quoted

Slice 24's *Next slice* above, from `FINDINGS.md` *Next slices* item 3's remainder (the
circuits slice 21–23's recipes stand in for). The jar-first reading corrected nothing this
time: the four rows are exactly as the brief stated, and the shaped crafting paths beside
them were left out of scope and are recorded under coverage instead.

### What the jar says (numbers with their files)

Read from the pack jar `Mekanism-1.21.1-10.7.19.85.jar` (SHA-1
`b78945c40cfe7640408f3fd1e44da385a8c8b805`; evidence
`../_shared/evidence/mekanism/slice25-jar-circuits.log`):

| value | source | port |
|---|---|---|
| osmium ingot + **20 redstone** -> `basic_control_circuit` | jar `recipe/control_circuit/basic.json` (`c:ingots/osmium` x1, `mekanism:redstone` 20, `per_tick_usage: false`) | generated row (`tools/gen_metallurgic.py`: `c:ingots/osmium` expands to this port's `mekanism:ingot_osmium`) |
| basic circuit + **60 redstone** -> `advanced_control_circuit` | jar `recipe/control_circuit/infused_advanced.json` (`c:circuits/basic` x1, redstone 60) | generated row (`c:circuits/basic` expands to `mekanism:basic_control_circuit`) |
| advanced circuit + **120 diamond** -> `elite_control_circuit` | jar `recipe/control_circuit/infused_elite.json` (`c:circuits/advanced` x1, diamond 120) | generated row |
| elite circuit + **240 refined obsidian** -> `ultimate_control_circuit` | jar `recipe/control_circuit/infused_ultimate.json` (`c:circuits/elite` x1, refined obsidian 240) | generated row |
| the four items' art and names | jar `assets/mekanism/{models/item,textures/item}/<tier>_control_circuit.*`, lang `item.mekanism.<tier>_control_circuit` | carried by `tools/carry_circuits.py` (8 files); plain items on the `minecraft:gunpowder` template, the alloys' shape |
| `c:circuits/<tier>` tags (one circuit each) and `c:circuits` (the four tier tags) | jar `data/c/tags/item/circuits*.json` | declared in `data/c/tags/item/circuits/` with each tier's own item |
| operation 200 ticks at 50 FE/t = 10,000 FE, both inputs spent at the finish | slice 24's infuser numbers (`TileEntityMetallurgicInfuser`, every jar row `per_tick_usage: false`) | unchanged — the new rows run on the same Part and tick |

The infusing table goes from 20 rows of the jar's 37 metallurgic_infusing recipes to **24**;
the 14 skipped are carried forward with their printed reasons: the seven Biomes We've Gone
compat rows (their inputs/outputs are not registered), bronze dust and ingot, enriched iron
(from the ingot and from the dust), netherite dust, refined-obsidian dust (no 26.3 member of
`c:dusts/obsidian`), and steel dust (its input `mekanism:enriched_iron` is not registered).

### The surface gate, before any code

| surface | verdict |
|---|---|
| four plain circuit items (declaration, model, texture, lang, tab, `c:circuits` tags) | **present** — the alloy items' shape, no code |
| infusing rows on the existing infuser Part (item + chemical, spent at the finish) | **present** — the jar's rows are `per_tick_usage: false` like the alloys'; the generator gains the `c:circuits/<tier>` expansions and the four outputs |
| energy, tank, slots, info, saved state | **present** — slice 24's infuser, unchanged |
| upgrades on the infuser | `blocked(process_*_tick upgrade semantics)` — slice 22's shipped verdict, unchanged |
| upgrade GUI install | `blocked(vanilla-furnace-menu-slot)` — slice 22's shipped verdict, unchanged |

### Red → green

`../_shared/evidence/mekanism/slice25-unit-red.log`: **3 failed, 6 passed** on the untouched
rows (`the_circuit_rows` unwraps `None`, `the_alloy_rows` counts 20 against the new 24, and
`a_charged_infuser_finishes_a_basic_circuit` gets `Idle(NoRecipe)`). Then the generator
changes and the item registration made the crate green: **192 passed** (was 190; +2
`runtime::metallurgic_tests`), clippy `-D warnings` clean, fmt clean.

### Coverage — every family this slice ships

| family | status | proof |
|---|---|---|
| the four circuit items give-able; the infuser reports its jar numbers | **tested** | I0: infuser + four circuits give, info reads `0/20000 FE, progress 0/200, input empty x0, infuse empty 0/1000, output empty x0` |
| basic circuit: osmium ingot + 20 redstone, 200 ticks, exactly 10,000 FE, both inputs consumed, chemical spent at the finish | **tested** | I2/I3: at 199 ticks `50/20000 FE, progress 199/200, infuse mekanism:redstone 20/1000` with the neighbour tank at 0; at 200 `output mekanism:basic_control_circuit x1`, FE 0, tank empty |
| advanced circuit: basic + 60 redstone | **tested** | I3: `output mekanism:advanced_control_circuit x1`, neighbour redstone tank loses exactly 60 |
| elite circuit: advanced + 120 diamond | **tested** | I3: `output mekanism:elite_control_circuit x1`, neighbour diamond tank loses exactly 120 |
| ultimate circuit: elite + 240 refined obsidian | **tested** | I3: `output mekanism:ultimate_control_circuit x1`, neighbour tank loses exactly 240 |
| wrong pair (osmium + diamond) spends no FE and draws no chemical | **tested** | I2/I3 control: FE still 10,000, progress 0/200, neighbour diamond tank still 120; unit `the_circuit_rows` pins both non-rows |
| the other 20 carried metallurgic rows still run (alloys included) | **tested** | infuser leg on the 0.2.25 bytes (`e2e-slice25-infuser.log`, PASS) and the unit table tests |
| the counterfactual can fail | **tested** | `SELFTEST=circuits` leaves the main neighbour tank empty → `FAIL: selftest: … made 0 basic control circuits …` + `EXIT:1` (`e2e-slice25-circuits-selftest.log`) |
| the four circuits in the full package leg (give-able, in the tab) | **tested** | A1: 53 items give-able; the creative tab carries the four (`data/mekanism/horizon/creative_tab/main.json`) |
| the shaped crafting paths to advanced/elite/ultimate (`ACA` over the alloy and the previous circuit) | **not ported** | jar `recipe/control_circuit/{advanced,elite,ultimate}.json`; this slice's scope is the four infusing rows, so no shaped circuit recipe ships and none is faked with stand-ins |
| bronze, enriched iron/steel, netherite and refined-obsidian dusts, the Biomes We've Gone compat rows | **not ported** | their outputs/inputs are not registered (`tools/gen_metallurgic.py` prints each skip, 14 now) |
| upgrades, side configuration, the Configurator, ejector, machine GUI | `blocked(process_*_tick upgrade semantics)` / `blocked(vanilla-furnace-menu-slot)` / not ported | gate table above — the shipped verdicts stand |

### The ladder (pin `11cd443`; one lease per step, `CARGO_INCREMENTAL=0`, no `--target-dir`)

| Step | Command | Result |
|---|---|---|
| tests RED | `cargo test --offline metallurgic_tests` on the untouched rows (forwarded, `BUILD_LOCAL` unset) | **3 failed** (`slice25-unit-red.log`: rows `None`, count 20≠24, `NoRecipe`) |
| tests | `cargo test --offline` (forwarded; re-run on the post-fmt tree) | **192 passed** (`slice25-unit-final.log`, refreshed into `sdk-test.log`) |
| lints / format | `cargo clippy --all-targets --offline -- -D warnings`, `cargo fmt --check` (forwarded) | exit 0 (`slice25-clippy.log`, `slice25-fmt-final.log`; the first fmt run failed on the new test and the fresh generated rows, wrapped by the local rustfmt, then clean) |
| recipe tables / art / tags | `tools/slice20-checks.sh` (scoped-local `BUILD_LOCAL=1` with `HORIZON_RES` at the prepared 26.3 root) | green: `24 rows from 37 recipes, 14 skipped`, `8 carried files match the jar`, 46 blocks (`slice25-recipe-tables.log`). The forwarded attempt failed first (exit 1: the remote slot has no prepared 26.3 root, so `gen_smelting` saw 0 recipes) — an environment miss, recorded rather than retried |
| package, twice | `cargo horizon-mod build` (forwarded) | **357,903 B**, `cmp` identical twice, sha256 in the changelog (`slice25-build.log`, `slice25-build-second.log`) |
| registry check / fits | `cargo horizon-mod check` / `fits` (scoped-local `BUILD_LOCAL=1` with `HORIZON_SDK_BASE=…/sdk/11cd443/channel`, per the slice-22/23/24 precedent) | exit 0 (`slice25-check.log`, `slice25-fits-pin.log` made for, `slice25-fits-other.log` fits at `0b14f8a`) |
| package gate | `python3 ports/tools/verify-sdk-package.py mekanism` | **1/1**, exit 0 (`slice25-verify-package.log`) |
| launcher build | `launcher-game.sh build mekanism --rebuild` (slot step, `BUILD_LOCAL=1`) | `native-11cd443-132509dc2b6c`, mekanism 0.2.25 (`slice25-launcher-build.log`) |
| bounded circuits leg | `tools/e2e-circuits.sh` (slot e2e step, `BUILD_LOCAL=1`) | **PASS + EXIT:0** (`e2e-slice25-circuits.log`) |
| counterfactual | `SELFTEST=circuits` on the same leg | **FAIL + EXIT:1** on the flipped output (`e2e-slice25-circuits-selftest.log`) |
| infuser / factories legs | `tools/e2e-infuser.sh`, `tools/e2e-factories.sh` (slot e2e steps, `BUILD_LOCAL=1`) | both **PASS + EXIT:0** on the 0.2.25 bytes (`e2e-slice25-infuser.log`, `e2e-slice25-factories.log`) |
| full package leg | `tools/e2e.sh` (slot e2e step, `BUILD_LOCAL=1`) | **PASS + EXIT:0** (`e2e-slice25-package.log`) — A1 gives fifty-three items; attempt 1 rename-preserved (`e2e-slice25-package-attempt1-v2washer.log`, the slices 21–24 V2 washer timing flake; the washer is untouched by this slice) |

Scoped-local steps this slice: the recipe tables, `check`/`fits`, the launcher build and the
e2e legs ran with `BUILD_LOCAL=1` (the slice-22/23/24 precedent, the tables for the reason
in their row); unit/clippy/fmt/package-build forwarded with `BUILD_LOCAL` unset.

### `## Upstream defects fixed`

None found in the artefact. The jar's four rows, amounts and circuit tags above are its own.

### Deviations this slice records

- **No shaped circuit recipes.** The jar also crafts advanced, elite and ultimate circuits
  in a table (`ACA`, alloy + previous circuit); those three recipes are not carried, so the
  infuser's infused rows are the one way up the circuit chain here. Recorded under coverage,
  not faked with stand-ins.
- **The circuits are plain items** (the `minecraft:gunpowder` template, stack 64), the same
  deviation every item in this port records; the `c:circuits` tags are declared, so other
  mods can ask for a tier by tag.

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices,rust-review,rust-port

### Changelog (0.2.25) — supersedes 0.2.24

> **0.2.25 — the control-circuit tiers.**
> The infuser's table gains the jar's four circuit rows: osmium ingot + 20 redstone makes a
> basic control circuit, a basic circuit + 60 redstone makes advanced, advanced + 120
> diamond makes elite and elite + 240 refined obsidian makes ultimate — the infusing table
> now holds 24 rows, and the 14 skipped recipes name outputs or inputs this port does not
> register (the generator prints each skip). Four new plain items in the jar's art, with their lang,
> tab entries and the four `c:circuits` tags. Proven in game under a frozen, tick-stepped
> game: each tier finishes at tick 200 for exactly 10,000 FE with its chemical drawn from
> the neighbour tank and spent at the finish and both inputs consumed, and a wrong-pair
> control (osmium with diamond) spends nothing and draws nothing. Package: **578 entries,
> 357,903 B**, sha256
> `ae0bc8ecdc68c1c93955acc03540df769553a2cdc0ac150f25f0ae6761e8c1c7`; at pin `11cd443`;
> 192 tests, clippy `-D warnings` clean.

### `## Next slice`

**Family:** the tier crafting recipes the alloys and circuits were the missing ingredients
for — slice 23's coverage row `blocked(alloy/circuit tiers not registered)` (the advanced/
elite/ultimate factories) and slice 21's higher cube and cable recipes name exactly those
tags. With both registered, the factory tier recipes (`ACA/IPI/ACA` over the alloy, the
circuit, the tier ingot or gem and the previous tier's factory) and the three shaped
circuit recipes (`ACA` over the alloy and the previous circuit) can ship as they are
written. They fit the same plain-content shape — no new capability. **In-game assertion:**
craft an advanced smelting factory in a real table from a basic smelting factory, infused
alloy, an advanced circuit and osmium (ingredients consumed, result counted), craft an
advanced control circuit the shaped way (alloy + basic circuit), and a wrong-grid control
(alloy for circuit) leaves the result empty.

## Slice 26 — the tier crafting recipes (0.2.26, 2026-12-12)

### The scope authority, quoted

Slice 25's *Next slice* above: slice 23's coverage row
`blocked(alloy/circuit tiers not registered)` is unblocked on both sides — the alloy tiers
(slice 24) and the circuit tiers (slice 25) are registered — so the advanced/elite/ultimate
factory recipes for the five factory kinds this port ships and the three shaped circuit
recipes deferred in slice 25 can ship as the jar writes them. Plain content, no new
capability.

### What the jar says (grids with their files)

Read from the pack jar `Mekanism-1.21.1-10.7.19.85.jar` (SHA-1
`b78945c40cfe7640408f3fd1e44da385a8c8b805`; evidence
`../_shared/evidence/mekanism/slice26-jar-tiercrafting.log`). 30 jar rows scanned: the 27
`recipe/factory/<tier>/<kind>.json` rows (9 kinds x 3 tiers, type
`mekanism:mek_data`, pattern `ACA/IPI/ACA`) and the 3 shaped
`recipe/control_circuit/{advanced,elite,ultimate}.json` rows (type
`minecraft:crafting_shaped`, pattern `ACA`).

| tier | A (corners) | C (top/bottom centre) | I (mid-left/right) | P (centre) |
|---|---|---|---|---|
| advanced factory | `mekanism:alloys/infused` | `c:circuits/advanced` | `c:ingots/osmium` | `basic_<kind>_factory` |
| elite factory | `mekanism:alloys/reinforced` | `c:circuits/elite` | `c:ingots/gold` | `advanced_<kind>_factory` |
| ultimate factory | `mekanism:alloys/atomic` | `c:circuits/ultimate` | `c:gems/diamond` | `elite_<kind>_factory` |
| shaped circuit | the tier alloy (ends) | previous circuit (centre) | — | — |

### The ingredient-registration census, before any file

`tools/gen_tierrecipes.py` resolves every tag through the jar's own tag chain to the one
member this game has and requires the result and every resolved ingredient to be
registered (a `data/mekanism/horizon/{block,item}/<id>.json` declaration, or a vanilla id).
Verdict: **18 carried, 12 blocked**, each blocked row printed with its reason
(`slice26-tierrecipes-gen.log`):

- carried — the 15 tier factory recipes for smelting, enriching, crushing, injecting and
  purifying (alloys since slice 24, circuits since slice 25, osmium ingot and the
  previous-tier factories all registered) and the 3 shaped circuit recipes;
- blocked — combining, compressing, infusing and sawing at all three tiers: their factory
  blocks are not registered, so both the result and the previous-tier ingredient name an
  absent id (`result mekanism:advanced_combining_factory is not registered in this port;
  P: ingredient mekanism:basic_combining_factory is not registered in this port`, and
  likewise for the other eleven).

### Red → green

`../_shared/evidence/mekanism/slice26-tierrecipes-red.log`: **exit 1** on the untouched tree
(18 tier-recipe files missing). Then the generator wrote the 18 files and `--check` went
green. No Rust changed: the unit count stays **192 passed**.

### Coverage — every family this slice ships

| family | status | proof |
|---|---|---|
| 15 tier factory recipes (5 kinds x advanced/elite/ultimate), jar grids `ACA/IPI/ACA` | **tested** | T1/B1 in a real table: e.g. `advanced smelting factory: 4 mekanism:alloy_infused + 2 mekanism:advanced_control_circuit + 2 mekanism:ingot_osmium + a mekanism:basic_smelting_factory -> {"count": 1, "item": "mekanism:advanced_smelting_factory"}` with the previous factory consumed (`e2e-slice26-tiercrafting.log`, `e2e-slice26-package.log`) |
| 3 shaped circuit recipes (`ACA`, alloy + previous circuit) | **tested** | `advanced control circuit (shaped): 2 mekanism:alloy_infused + mekanism:basic_control_circuit -> {"count": 1, "item": "mekanism:advanced_control_circuit"}`; elite and ultimate likewise |
| circuits, infuser and factories legs on the 0.2.26 bytes | **tested** | bounded legs `e2e-slice26-circuits.log`, `e2e-slice26-infuser.log`, `e2e-slice26-factories.log`, all PASS + EXIT:0 |
| wrong-grid control (alloy where the circuit goes, `AAA`) | **tested** | `advanced control circuit with alloy where the basic circuit goes -> null` in both T1 and the full leg's B1 |
| the counterfactual can fail | **tested** | `SELFTEST=tiercrafting` (a stick where the basic smelting factory goes) → `FAIL: advanced smelting factory: … expected 1 mekanism:advanced_smelting_factory, got None` + `EXIT:1` (`e2e-slice26-tiercrafting-selftest.log`) |
| slice 23's row `blocked(alloy/circuit tiers not registered)` | **closed** | the 15 recipes above are that row's family, crafted in game |
| combining/compressing/infusing/sawing factory tier rows (12) | **not ported** | `blocked(result and previous-tier factory not registered)` — census above, reasons printed by the generator |
| upgrades on the infuser and other process machines; upgrade GUI install | `blocked(process_*_tick upgrade semantics)` / `blocked(vanilla-furnace-menu-slot)` | the shipped slice-22/24/25 verdicts stand, unchanged |

### The ladder (pin `11cd443`; one lease per step, `CARGO_INCREMENTAL=0`, no `--target-dir`)

| Step | Command | Result |
|---|---|---|
| census RED | `tools/gen_tierrecipes.py --check` on the untouched tree | **exit 1**, 18 files missing (`slice26-tierrecipes-red.log`) |
| tests | `cargo test --offline` (forwarded, `BUILD_LOCAL` unset) | **192 passed** (`slice26-unit.log`, refreshed into `sdk-test.log`) |
| lints / format | `cargo clippy --all-targets --offline -- -D warnings`, `cargo fmt --check` (forwarded) | exit 0 (`slice26-clippy.log`, `slice26-fmt.log`) |
| recipe tables / census | `tools/slice20-checks.sh` (scoped-local `BUILD_LOCAL=1` with `HORIZON_RES` at the prepared 26.3 root) | green: `18 tier-recipe files match the jar (18 carried of 30 jar rows, 12 blocked)`, recipe types ok (`slice26-recipe-tables.log`) |
| package, twice | `cargo horizon-mod build` (forwarded) | **364,727 B**, `cmp` identical twice, sha256 in the changelog (`slice26-build.log`, `slice26-build-second.log`) |
| registry check / fits | `cargo horizon-mod check` / `fits` (scoped-local `BUILD_LOCAL=1` with `HORIZON_SDK_BASE=…/sdk/11cd443/channel`, per the slice-22–25 precedent) | exit 0 (`slice26-check.log`, `slice26-fits-pin.log` made for, `slice26-fits-other.log` fits at `0b14f8a`) |
| package gate | `python3 ports/tools/verify-sdk-package.py mekanism` | **1/1**, exit 0 (`slice26-verify-package.log`) |
| launcher build | `launcher-game.sh build mekanism --rebuild` (slot step, `BUILD_LOCAL=1`) | `native-11cd443-895cdc74d785`, mekanism 0.2.26 (`slice26-launcher-build.log`) |
| bounded tiercrafting leg | `tools/e2e-tiercrafting.sh` (slot e2e step, `BUILD_LOCAL=1`) | **PASS + EXIT:0** (`e2e-slice26-tiercrafting.log`) — attempt 1 rename-preserved (`e2e-slice26-tiercrafting-attempt1-nogameenv.log`: the runner omitted the launcher env block, so the leg never launched; harness defect, product untouched) |
| counterfactual | `SELFTEST=tiercrafting` on the same leg | **FAIL + EXIT:1** on the flipped centre slot (`e2e-slice26-tiercrafting-selftest.log`) |
| circuits / infuser / factories legs | `tools/e2e-circuits.sh`, `tools/e2e-infuser.sh`, `tools/e2e-factories.sh` (slot e2e steps, `BUILD_LOCAL=1`) | all **PASS + EXIT:0** on the 0.2.26 bytes (`e2e-slice26-circuits.log`, `e2e-slice26-infuser.log`, `e2e-slice26-factories.log`) |
| full package leg | `tools/e2e.sh` (slot e2e step, `BUILD_LOCAL=1`) | **PASS + EXIT:0** (`e2e-slice26-package.log`) — B1 now crafts forty shaped recipes |
| full counterfactual | `SELFTEST=1` on the full leg | **FAIL + EXIT:1** (`e2e-slice26-package-selftest.log`) |

Scoped-local steps this slice: the recipe tables, `check`/`fits`, the launcher build and the
e2e legs ran with `BUILD_LOCAL=1` (the slice-22–25 precedent; the tables for the prepared
26.3 root the forwarded box lacks); unit/clippy/fmt/package-build forwarded with
`BUILD_LOCAL` unset.

### `## Upstream defects fixed`

None found in the artefact. The jar's grids, tags and counts above are its own.

### Deviations this slice records

- **`mek_data` becomes `minecraft:crafting_shaped`, and a tag becomes its one registered
  member.** The jar types the factory rows `mekanism:mek_data` (the shaped recipe carrying
  data components, which a factory upgrade does not use); the port writes the 26.3 shaped
  shape with bare ids, the basic factories' and upgrade recipes' established form. Each
  jar tag resolves to exactly one item this game has (`alloys/infused` ->
  `alloy_infused`, `c:circuits/advanced` -> `advanced_control_circuit`,
  `c:ingots/osmium` -> `ingot_osmium`, `c:ingots/gold` -> `minecraft:gold_ingot`,
  `c:gems/diamond` -> `minecraft:diamond`).
- **Both circuit paths now ship.** Slice 25 carried the infuser's infused circuit rows;
  this slice adds the jar's shaped table paths beside them, as upstream has both.
- **The basic factory recipes are untouched.** Their slice-7 stand-in ingredients
  (gold/redstone/iron for the jar's basic alloy/circuit/iron tags) stay as they are; this
  slice carries only the advanced/elite/ultimate tiers named in the brief.

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices,rust-review,rust-port

### Changelog (0.2.26) — supersedes 0.2.25

> **0.2.26 — the tier crafting recipes.**
> The fifteen advanced/elite/ultimate factory recipes for the five factory kinds this port
> ships (smelting, enriching, crushing, injecting, purifying), each `ACA/IPI/ACA` over the
> tier alloy, the tier circuit, the tier ingot or gem and the previous tier's factory, and
> the three shaped control-circuit recipes (`ACA` over the tier alloy and the previous
> circuit), carried from the jar by `tools/gen_tierrecipes.py` with an
> ingredient-registration census: 18 of the jar's 30 tier rows carried, the 12
> combining/compressing/infusing/sawing rows blocked with their reasons printed (those
> factory blocks are not registered). Slice 23's `blocked(alloy/circuit tiers not
> registered)` row is closed. Proven in game: all eighteen recipes craft in a real table
> with their declared result and ingredients consumed (advanced smelting factory from a
> basic smelting factory + infused alloy + advanced circuit + osmium; advanced control
> circuit the shaped way), a wrong-grid control leaves the result empty, and
> `SELFTEST=tiercrafting` fails as required. Package: **596 entries, 364,727 B**, sha256
> `53b234463b0f8cd19d46ca691dfad49db1095267ab40fcfce7f6e55ea9ecf317`; at pin `11cd443`;
> 192 tests, clippy `-D warnings` clean.

### `## Next slice`

**Family:** the universal-cable tier recipes — slice 21's higher-cable row, blocked then on
the alloy tiers (now registered). The jar's `recipe/transmitter/universal_cable/<tier>.json`
rows are `PPP/PAP/PPP` over eight of the previous tier's cable around the tier alloy
(infused/reinforced/atomic), result count **8**, for advanced, elite and ultimate — every
ingredient registered here, the factories' shape. The energy-cube tier rows in the sibling
jar folder (`recipe/energy_cube/<tier>.json`, `AEA/IPI/AEA`) census-block on
`mekanism:energy_tablet`, which this port does not register (FINDINGS item 9), and stay
blocked with their reason printed. Plain content, no new capability. **In-game assertion:**
craft eight advanced universal cables in a real table from eight basic universal cables +
one infused alloy (result counted x8, ingredients consumed), and a wrong-grid control
(alloy where a cable goes) leaves the result empty; `SELFTEST=cable-tiers` flipping the
centre slot must fail.

## Review fix — the smelting runtime table (0.2.27, 2026-12-12, PR #1829 item 4)

### The finding, quoted

The brief's context line: "`smelting::TABLE` (runtime.rs, 163 rows generated from prepared
26.3 vanilla smelting via tools/gen_smelting.py) bundled in 0.2.21+ archives = Mojang data.
Fix per reviewer + MI precedent (0.2.15: host.recipes_of_type("minecraft:smelting") runtime
load, only MI-authored rows shipped): Energized Smelter + Basic Smelting Factory read vanilla
recipes from live registry, keep mekanism-authored rows from generators."

### Verified current state before touching anything

The tiercrafting slice (0.2.26) had not touched the smelting code. `runtime::smelting::TABLE`
still held the 163-row bundled vanilla table (73 recipes expanded over tags), `lookup`
binary-searched it before falling back to the jar's seven `MEKANISM_ROWS`, and four consumers
read it through that fn pointer: the Energized Smelter (`MachineDecl`/`MachinePart`) and the
basic/advanced/elite/ultimate smelting factories (`FactoryDecl`/`FactoryPart`). Nothing was
runtime-loaded, so this was a real fix, not an audit-only slice.

### What changed

- **`src/runtime.rs`** — the bundled TABLE and its generator markers are deleted. What ships
  in `smelting` is now only the jar's seven authored dust -> ingot rows (`MEKANISM_ROWS`,
  via `authored_rows()`), plus the pure runtime-resolution API, modelled on MI 0.2.15's
  `LoadedSmelting`/`furnace_rows_to_add` but widened in one place MI did not need: MI converts
  only plain-item ingredients (its shipped table never carried tag rows), while this port's
  bundled table expanded tags (logs -> charcoal, leaves -> leaf litter), so a loaded record
  here converts **once per candidate item** — the registry hands the ingredient over already
  expanded, and every member becomes a row, preserving the old 163-row coverage.
- **Resolution rules** (`smelting::loaded_rows_to_add`, pinned by fixture tests first): a
  record converts only as `minecraft:smelting` with an enumerable ingredient and a non-empty
  counted result; an authored (jar) row wins over a loaded row for the same input (a datapack
  row for a dust never shadows the jar's row); among loaded rows the first for an input wins,
  mirroring the game's first-match lookup. A record's furnace cooking time neither admits nor
  refuses it — unlike MI's furnace, this machine's 200 ticks are upstream's smelter operation
  ticks, not the recipe's cooking time.
- **`src/support.rs`** — the glue converts each `mod_api::Recipe` from
  `host.recipes_of_type(SMELTING_KIND)` into a `LoadedSmelting` (candidate set taken whole and
  sorted; an ingredient with a custom predicate, a built-in rule or children has no exact
  candidate set and converts to no items), merges it under the authored rows once per session
  (`smelting_table`, leaked `'static`; an empty load is not cached, so the first in-world use
  loads the real table), and both tick paths — the smelter's `MachinePart` and the smelting
  factories' `FactoryPart`, selected by a new `smelting: bool` on the decls — look up in that
  merged table. Enriching/crushing lookups are untouched.
- **`tools/gen_smelting.py`** — no longer writes the package at all (its write mode is gone).
  It stays as the sweep's oracle (`--rows` still expands the prepared 26.3 data to 163 rows,
  read-only, never shipped) and its `--check` now proves the shipped module carries only the
  jar's seven authored rows and no vanilla (`minecraft:`-input) row.
- **Version** 0.2.27 in both manifests; description records the fix.

### Red → green

Tests first (`slice27-unit-red.log`): the four new fixture-registry tests (tag expansion,
kind/result gates, authored precedence + first-loaded-wins, shipped-lookup-answers-only-dusts)
failed on the untouched tree with **22 compile errors** (the API did not exist), forwarded
`cargo test` exit 101. After the runtime change: **196 passed** (was 192), including the
smelter/factory/upgrade tests repointed from the deleted bundled lookup to fixture merged
tables. Clippy `-D warnings` clean, fmt clean.

### Coverage — every family this fix ships or touches

| family | status | proof |
|---|---|---|
| no bundled vanilla smelting row in the package | **tested** | unit `the_shipped_lookup_answers_only_the_jars_dust_rows` + `the_shipped_smelting_table_is_only_the_jars_dust_rows` (authored lookup answers `mekanism:dust_tin`, not `minecraft:iron_ore`; all 7 shipped inputs are `mekanism:`); `gen_smelting.py --check` scoped-local exit 0; packaged-code grep (`slice27-package-grep.log`): 0 `acacia_leaves`, 0 `leaf_litter`, 0 generated-table markers in the shipped `src/runtime.rs` |
| a vanilla row crafts in the Energized Smelter from the live registry, output parsed + input consumed | **tested** | phase S: `info(0,64,-10): ... 10000/20000 FE, progress 0/200, input empty x0, output minecraft:coal x1` (coal ore), clay -> terracotta likewise, dirt control stays put (`e2e-slice27-package.log`) |
| tag-expanded vanilla rows (the coverage the bundled table had and a plain-item-only conversion would lose) | **tested** | phase T sweep against the prepared-26.3 oracle: `rows from the 26.3 data's minecraft:smelting recipes: 163`, `rows smelted: 163 of 163` — every log/leaf/ore tag member smelts in a real smelter |
| a Mekanism-authored row still crafts (the only smelting rows shipped) | **tested** | phase S tin dust: `output mekanism:ingot_tin x1` for 10,000 FE; phase T jar sweep `rows smelted: 7 of 7` |
| the smelting factories read the same runtime table | **tested** | phase K: `info(0,70,12): mekanism:basic_smelting_factory: 0/30000 FE (3 processes), progress 0/200, input empty x0, output minecraft:iron_ingot x3` |
| resolution rules (kind gate, empty result/count, authored precedence, first-loaded-wins, candidate expansion) | **tested** | unit tests `a_loaded_vanilla_row_converts_each_candidate_item`, `a_loaded_row_of_another_kind_or_without_a_result_is_skipped`, `an_authored_row_wins_and_the_first_loaded_row_wins` |
| all prior legs (phases A–X) on the 0.2.27 bytes | **tested** | full `tools/e2e.sh` PASS + EXIT:0 (`e2e-slice27-package.log`) |

### The ladder (pin `11cd443`; one lease per step, `CARGO_INCREMENTAL=0`, no `--target-dir`)

| Step | Command | Result |
|---|---|---|
| runtime resolution tests (RED) | `cargo test --offline` on the untouched tree (forwarded) | **exit 101, 22 errors** — new API missing (`slice27-unit-red.log`) |
| tests | `cargo test --offline` (forwarded, `BUILD_LOCAL` unset) | **196 passed** (`slice27-unit2.log`, refreshed into `sdk-test.log`) |
| lints / format | `cargo clippy --all-targets --offline -- -D warnings`, `cargo fmt --check` (forwarded) | exit 0 both (`slice27-clippy.log`, `slice27-fmt.log`; one fmt hunk in a new test helper fixed and re-checked) |
| recipe tables | `tools/slice20-checks.sh` (scoped-local `BUILD_LOCAL=1` with `HORIZON_RES` at the prepared 26.3 root) | exit 0: `gen_smelting` now reports only the jar's 7 authored rows ship, no vanilla row bundled; all other generators/carries green (`slice27-recipe-tables.log`; attempt 1 was a wrong relative path, rename-preserved) |
| package, twice | `rm -f Cargo.lock && cargo horizon-mod build` (forwarded) | **368,883 B**, 596 entries, `cmp` identical twice (`slice27-build.log`, `slice27-build-second.log`) |
| package proof | packaged `src/runtime.rs` greps | 0 vanilla rows / 0 table markers (`slice27-package-grep.log`) |
| registry check / fits | `cargo horizon-mod check <hmod>` / `fits --build 11cd443` (scoped-local `BUILD_LOCAL=1` with `HORIZON_SDK_BASE=…/sdk/11cd443/channel`); `fits --build 0b14f8a` (scoped-local, default SDK cache — the channel override carries only the pin build) | exit 0; `11cd443 made for`, `0b14f8a fits` (`slice27-check.log`, `slice27-fits-pin.log`, `slice27-fits-other.log`) |
| package gate | `python3 ports/tools/verify-sdk-package.py mekanism` | **1/1**, exit 0 (`slice27-verify-package.log`) |
| launcher build | `launcher-game.sh build mekanism --rebuild` (slot step, `BUILD_LOCAL=1`) | `native-11cd443-0ae379159c5a`, mekanism 0.2.27 (`slice27-launcher-build.log`) |
| full package leg | `tools/e2e.sh` (slot e2e step, `BUILD_LOCAL=1`, launcher env block) | **PASS + EXIT:0** (`e2e-slice27-package.log`) — phases S/T/K smelting evidence above |
| smeltingruntime counterfactual | `SELFTEST=smeltingruntime tools/e2e.sh` (slot e2e step, launcher env block; adopted from the prior respawn's e2e-guard log `mekanism-20261212-193005-2817426.log`, copied byte-for-byte, sha256 `2a855008…4276`) | **FAIL + EXIT:1 as required**: `expected /mekanism info at 0,64,-10 to say '…output minecraft:stone x1', got '…output minecraft:coal x1'` (`e2e-slice27-smeltingruntime-selftest.log`) |
| generic selftest | `SELFTEST=1 tools/e2e.sh` (slot e2e step, launcher env block; adopted from the prior respawn's e2e-guard log `mekanism-20261212-202308-4030266.log`, copied byte-for-byte, sha256 `0a6cc866…a15`) | **FAIL + EXIT:1 as required**: the flipped dissolution row expects `output mekanism:dirty_copper 1000/10000` for deepslate iron ore and gets `output mekanism:dirty_iron 1000/10000` (`e2e-slice27-package-selftest.log`) |

Scoped-local steps this slice: the recipe tables, `check`/`fits`, the launcher build and the
e2e legs ran with `BUILD_LOCAL=1` (the slice-22–26 precedent; the forwarded box lacks the
prepared 26.3 root and the launcher SDK channel); unit/clippy/fmt/package-build forwarded with
`BUILD_LOCAL` unset.

### `## Upstream defects fixed`

None found in the artefact. The defect fixed here is this port's own bundling of Mojang's
vanilla recipe data, per the review finding above.

### Deviations this fix records

- **A datapack `/reload` that changes smelting recipes is picked up only by a restart.** The
  merged table is loaded once on first in-world use (re-reading per tick would leak a fresh
  table each tick); upstream reads its live recipe manager. Same recorded deviation as MI
  0.2.15's furnace.
- **Non-enumerable ingredients convert to no rows.** A recipe whose ingredient carries a
  custom predicate, a built-in component rule or children has no exact candidate set in the
  glue's conversion and is skipped, where the bundled table (built from the data files) could
  only ever have carried plain/tag ingredients anyway. Vanilla smelting has none of these;
  the 163-row sweep against the prepared data proves the conversion loses nothing vanilla.
- **`gen_smelting.py` is an oracle, not a generator.** It no longer writes `src/runtime.rs`;
  `--rows` reads the prepared 26.3 resources at sweep time only. The seven authored rows in
  `MEKANISM_ROWS` are verified against the jar by `--check` but are edited by hand with the
  jar in view, as every other authored table in this port's history was.

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

### Changelog (0.2.27) — supersedes 0.2.26

> **0.2.27 — vanilla smelting is read live, not shipped (PR #1829 review item 4).**
> The Energized Smelter and the four smelting factory tiers no longer carry a bundled copy of
> vanilla's smelting table: the 163 rows expanded from Mojang's 26.3 data are gone from the
> package, and every `minecraft:smelting` recipe is read from the live game registry at
> runtime through `Host::recipes_of_type`, converted once per candidate item (tag ingredients
> arrive already expanded, so logs, leaves and ores smelt exactly as the bundled table had
> them), with the jar's seven authored dust -> ingot rows — now the only smelting rows shipped —
> winning over a loaded row for the same input. `tools/gen_smelting.py` no longer feeds the
> package; it remains the in-game sweep's oracle from the prepared 26.3 data, and its
> `--check` proves no vanilla row ships. Proven in game on the delivered bytes: all 163 vanilla
> rows and the 7 authored rows smelt in real smelters with inputs consumed and outputs
> asserted, the basic smelting factory smelts three ore in three processes from the same
> runtime table, and the full leg passes. Package: **596 entries, 368,883 B**, sha256
> `a77b8938174ee5a288f9c3bfc9223ce5e2963f37f60f1f5a41cc63af5f1279b6`; at pin `11cd443`;
> 196 tests, clippy `-D warnings` clean.

### `## Next slice`

**Family:** the universal-cable tier recipes — slice 21's higher-cable row, blocked then on
the alloy tiers (now registered). The jar's `recipe/transmitter/universal_cable/<tier>.json`
rows are `PPP/PAP/PPP` over eight of the previous tier's cable around the tier alloy
(infused/reinforced/atomic), result count **8**, for advanced, elite and ultimate — every
ingredient registered here, the factories' shape. The energy-cube tier rows in the sibling
jar folder (`recipe/energy_cube/<tier>.json`, `AEA/IPI/AEA`) census-block on
`mekanism:energy_tablet`, which this port does not register (FINDINGS item 9), and stay
blocked with their reason printed. Plain content, no new capability. **In-game assertion:**
craft eight advanced universal cables in a real table from eight basic universal cables +
one infused alloy (result counted x8, ingredients consumed), and a wrong-grid control
(alloy where a cable goes) leaves the result empty; `SELFTEST=cable-tiers` flipping the
centre slot must fail.


## Slice 28 — the universal-cable tier recipes (0.2.28, 2026-12-13)

### The scope authority, quoted

Slice 27's *Next slice* above: the universal-cable tier recipes, slice 21's
higher-cable row, blocked then on the alloy tiers (now registered), with the
energy-cube tier rows census-blocked on the unregistered
`mekanism:energy_tablet`. Plain content, no new capability.

### What the jar says (grids with their files)

Read from the pack jar `Mekanism-1.21.1-10.7.19.85.jar` (SHA-1
`b78945c40cfe7640408f3fd1e44da385a8c8b805`; evidence
`../_shared/evidence/mekanism/slice28-jar-cabletiers.log`). 6 tier rows
scanned: the 3 `recipe/transmitter/universal_cable/<tier>.json` rows (type
`minecraft:crafting_shaped`, pattern `PPP/PAP/PPP`, result count 8) and the
3 sibling `recipe/energy_cube/<tier>.json` rows (type `mekanism:mek_data`,
pattern `AEA/IPI/AEA`, result count 1).

| tier | cable P (eight) | cable A (centre) | cable result | cube P (centre) | cube E | cube I |
|---|---|---|---|---|---|---|
| advanced | `mekanism:basic_universal_cable` | `mekanism:alloys/infused` | `advanced_universal_cable` x8 | `basic_energy_cube` | `energy_tablet` | `c:ingots/osmium` |
| elite | `mekanism:advanced_universal_cable` | `mekanism:alloys/reinforced` | `elite_universal_cable` x8 | `advanced_energy_cube` | `energy_tablet` | `c:ingots/gold` |
| ultimate | `mekanism:elite_universal_cable` | `mekanism:alloys/atomic` | `ultimate_universal_cable` x8 | `elite_energy_cube` | `energy_tablet` | `c:gems/diamond` |

The alloy tags resolve through the jar's own chain (`mekanism:alloys/infused`
to `#c:alloys/advanced` to `mekanism:alloy_infused`, likewise
reinforced/elite and atomic/ultimate).

### The ingredient-registration census, before any file

`tools/gen_cabletiers.py` resolves every tag through that chain to the one
member this game has and requires the result and every resolved ingredient
to be registered (a `data/mekanism/horizon/{block,item}/<id>.json`
declaration, or a vanilla id). Verdict: **3 carried, 3 blocked**, each
row printed with its reason (`slice28-cabletiers-census.log`,
`slice28-cabletiers-gen.log`):

- carried — advanced, elite and ultimate universal cables: the previous-tier
  cables are registered since slice 21 and the three alloys since slice 24;
- blocked — advanced, elite and ultimate energy cubes: `E: ingredient
  mekanism:energy_tablet is not registered in this port`. Verified fresh
  this session: no `energy_tablet` declaration exists under
  `data/mekanism/horizon/item/` or `block/`, and the census re-derived from
  the jar is byte-identical to the recorded one. The cube rows' other
  ingredients (tier alloy, osmium ingot, previous cube) all resolve, so the
  tablet is their only blocking reason: `blocked(energy_tablet)` per row.

### Red → green

Adopted from the prior respawn and re-verified this session, not redone:
`slice28-cabletiers-red.log` is the generator's `--check` on the untouched
tree (exit 1, the 3 carried files missing); the generator then wrote the 3
files. This session re-ran `--check` (exit 0, `3 cable-tier recipe files
match the jar (3 carried of 6 jar rows, 3 blocked)`) and diffed `--rows`
against the recorded census (identical). No Rust changed: the unit count
stays **196 passed** (adopted `slice28-unit.log`, forwarded; refreshed into
`sdk-test.log`).

### Coverage — every family this slice ships

| family | status | proof |
|---|---|---|
| 3 universal-cable tier recipes (`PPP/PAP/PPP`, count 8) | **tested** | `advanced universal cable: 8 mekanism:basic_universal_cable + mekanism:alloy_infused -> {"count": 8, "item": "mekanism:advanced_universal_cable"}` with the eight cables and the alloy consumed; elite and ultimate likewise (`e2e-slice28-cabletiers.log`, `e2e-slice28-package.log` B1) |
| wrong-grid control (alloy where a cable goes) | **tested** | `advanced universal cable with alloy where a basic cable goes -> null` in both legs |
| the counterfactual can fail | **tested** | `SELFTEST=cable-tiers` (a stick where the infused alloy goes) → `FAIL: advanced universal cable: … expected 8 mekanism:advanced_universal_cable, got None` + `EXIT:1` (`e2e-slice28-cabletiers-selftest.log`) |
| tiercrafting, circuits, infuser, factories legs on the 0.2.28 bytes | **tested** | bounded legs `e2e-slice28-tiercrafting.log`, `e2e-slice28-circuits.log`, `e2e-slice28-infuser.log`, `e2e-slice28-factories.log`, all PASS + EXIT:0 |
| smelting-runtime legs on the 0.2.28 bytes (live vanilla table) | **tested** | full leg phases: `rows smelted: 163 of 163`, jar rows `7 of 7`, basic smelting factory in phase K (`e2e-slice28-package.log`) |
| generic counterfactual | **tested** | `SELFTEST=1` on the full leg → FAIL + EXIT:1 on the flipped dissolution row (`e2e-slice28-package-selftest.log`) |
| 3 energy-cube tier recipes | **not ported** | `blocked(energy_tablet)` per row — census above, reason printed by the generator |
| upgrades on the infuser and other process machines; upgrade GUI install | `blocked(process_*_tick upgrade semantics)` / `blocked(vanilla-furnace-menu-slot)` | unchanged |

### The ladder (pin `11cd443`; one lease per step, `CARGO_INCREMENTAL=0`, no `--target-dir`)

| Step | Command | Result |
|---|---|---|
| census RED | `tools/gen_cabletiers.py --check` on the untouched tree | **exit 1**, 3 files missing (`slice28-cabletiers-red.log`, adopted) |
| tests / lints / format | `cargo test --offline`, `cargo clippy --all-targets --offline -- -D warnings`, `cargo fmt --check` (forwarded, `BUILD_LOCAL` unset; adopted from the prior respawn) | **196 passed**, clippy exit 0, fmt clean (`slice28-unit.log`, `slice28-clippy.log`, `slice28-fmt.log`) |
| recipe tables / census | `tools/slice20-checks.sh` (scoped-local `BUILD_LOCAL=1` with `HORIZON_RES` at the prepared 26.3 root) | green: `3 cable-tier recipe files match the jar (3 carried of 6 jar rows, 3 blocked)`, all other generators/carries green, recipe types ok (`slice28-recipe-tables.log`; attempt 1 was a wrong relative path, rename-preserved as `slice28-recipe-tables-attempt1-wrongpath.log.stale-wrongpath`) |
| package, twice | `rm -f Cargo.lock && cargo horizon-mod build` (forwarded) | **370,068 B**, 599 entries, `cmp` identical twice (`slice28-build.log`, `slice28-build-second.log`) |
| registry check / fits | `cargo horizon-mod check` / `fits` (scoped-local `BUILD_LOCAL=1` with `HORIZON_SDK_BASE=…/sdk/11cd443/channel`, per the slice-22–27 precedent) | exit 0 (`slice28-check.log`, `slice28-fits-pin.log` made for, `slice28-fits-other.log` fits at `0b14f8a`) |
| package gate | `python3 ports/tools/verify-sdk-package.py mekanism` | **1/1**, exit 0 (`slice28-verify-package.log`) |
| launcher build | `launcher-game.sh build mekanism --rebuild` (slot step, `BUILD_LOCAL=1`) | `native-11cd443-888aa09289e7`, mekanism 0.2.28 (`slice28-launcher-build.log`) |
| bounded cable-tiers leg | `tools/e2e-cabletiers.sh` (slot e2e step, `BUILD_LOCAL=1`, launcher env block) | **PASS + EXIT:0** (`e2e-slice28-cabletiers.log`) — 43 shaped recipes in `craft_check.py` |
| cable-tiers counterfactual | `SELFTEST=cable-tiers` on the same leg | **FAIL + EXIT:1** on the flipped centre slot (`e2e-slice28-cabletiers-selftest.log`) |
| full package leg | `tools/e2e.sh` (slot e2e step, `BUILD_LOCAL=1`, launcher env block) | **PASS + EXIT:0** (`e2e-slice28-package.log`) — attempts 1–2 rename-preserved (`e2e-slice28-package-attempt1-washer-timing.log.stale`, `e2e-slice28-package-attempt2-staleline.log.stale`; stale-line harness defect below) |
| full counterfactual | `SELFTEST=1` on the full leg | **FAIL + EXIT:1** (`e2e-slice28-package-selftest.log`) |
| tiercrafting / circuits / infuser / factories legs | `tools/e2e-tiercrafting.sh`, `tools/e2e-circuits.sh`, `tools/e2e-infuser.sh`, `tools/e2e-factories.sh` (slot e2e steps, `BUILD_LOCAL=1`) | all **PASS + EXIT:0** on the 0.2.28 bytes |

Scoped-local steps this slice: the recipe tables, `check`/`fits`, the
launcher build and the e2e legs ran with `BUILD_LOCAL=1` (the slice-22–27
precedent; the forwarded box lacks the prepared 26.3 root and the launcher
SDK channel); unit/clippy/fmt/package-build forwarded with `BUILD_LOCAL`
unset.

### Harness defects fixed (this port's own, not upstream)

- **The stale-line trap in `info_once` (the slice-28 full-leg failures).**
  Attempts 1–2 failed at V2 deterministically: the washer read
  `progress 67/200, water 1000/10000 mB, input mekanism:dirty_iron x10` —
  byte-identical in both attempts despite different wait budgets (230,
  then 600 ticks). Root cause: the persistence phase leaves its washer at
  4,72,4 in exactly that state, and `info_once` greps `latest.log` by
  block id alone (no position in the line), accepting the tail match as
  the answer. While V2's own replies lagged in the log under load (the
  slice-21 lag), every poll read the persistence washer's old line. Fixed
  in `info_once`: count the id's lines before asking and accept the log
  tail only when a new line landed, else fall through to `ctl messages`.
  The V2 wait also went 230 to 600 ticks as margin. The assertion is
  unchanged and still accepts only the finished state.

### `## Upstream defects fixed`

None found in the artefact. The jar's grids, tags and counts above are
its own.

### Deviations this slice records

- **A tag becomes its one registered member.** The jar's cable rows are
  already `minecraft:crafting_shaped`; the tier alloy tag resolves to the
  one alloy item this game has, written as a bare id — the port's
  established shaped-recipe form since slice 26.
- **The energy-cube tier rows stay blocked.** Their `mekanism:mek_data`
  shape becomes irrelevant while `mekanism:energy_tablet` is
  unregistered; the generator prints `blocked(energy_tablet)` per row and
  ships no cube recipe beyond slice 1's basic stand-in.
- **The basic cable and cube recipes are untouched.** Their slice-1
  stand-in ingredients stay as they are; this slice carries only the
  advanced/elite/ultimate cable tiers named in the brief.

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

### Changelog (0.2.28) — supersedes 0.2.27

> **0.2.28 — the universal-cable tier recipes.**
> The three advanced/elite/ultimate universal-cable recipes
> (`PPP/PAP/PPP` over eight previous-tier cables around the tier alloy,
> result count 8), carried from the jar by `tools/gen_cabletiers.py` with
> an ingredient-registration census: 3 of the jar's 6 tier rows carried,
> the 3 energy-cube tier rows blocked on the unregistered energy tablet
> with their reason printed. Proven in game: all three cable tiers craft
> in a real table with their declared result count 8 and their eight
> previous-tier cables plus the alloy consumed (eight basic universal
> cables + one infused alloy makes eight advanced universal cables), a
> wrong-grid control leaves the result empty, and `SELFTEST=cable-tiers`
> fails as required. The full leg, both counterfactuals and the
> tiercrafting, circuits, infuser and factories legs pass on these bytes.
> Package: **599 entries, 370,068 B**, sha256
> `56c87a7c619800e1a8ed5be9537928b02932758818a0cce8169f370352b06524`; at
> pin `11cd443`; 196 tests, clippy `-D warnings` clean.

### `## Next slice`

**Family:** the energy tablet, then the energy-cube tier recipes it
blocks — this slice's census left all three cube rows at
`blocked(energy_tablet)`, and FINDINGS item 9 names the missing item.
At pin `11cd443` the SDK publishes `horizon:item_energy`
(`capability:horizon:item_energy` in the surface), so an
`energy_tablet` item answering the item-energy capability is the
smallest honest provider, as the chemical capability was for slice 4.
With the tablet registered, the jar's three cube rows
(`AEA/IPI/AEA` over the tier alloy, two tablets, the tier ingot or gem
and the previous tier's cube, `mekanism:mek_data` becoming the port's
shaped form) carry as slice 28's cables did. **In-game assertion:**
charge and discharge a tablet through `horizon:item_energy` in a real
machine slot (buffer before and after parsed), craft an advanced
energy cube in a real table from a basic cube, two tablets, infused
alloy and osmium (ingredients consumed, result counted), a wrong-grid
control leaves the result empty, and a `SELFTEST=energy-tablet` flip
must fail.

## Slice 29 — the Energy Tablet and the energy-cube tiers (0.2.29, 2026-12-13)

### The scope authority, quoted

Slice 28's *Next slice* above: the energy tablet, then the three
energy-cube tier recipes it blocks (`blocked(energy_tablet)` per row),
with the assertion quoted there. `FINDINGS.md` *Next slices* item 9
names the missing item ("the energy tablet and the machine energy slot
need `native_item_energy_buffer` (API 307) plus a battery item").

### Gate first (jar + pin, logged before any code)

Jar (`slice29-gate-*.log`): `MekanismItems.ENERGY_TABLET` is an
`ItemEnergized` (rarity UNCOMMON) with a `ContainerType.ENERGY`
container built as `addBasic(alwaysTrue, alwaysTrue,
tabletChargeRate, tabletMaxEnergy)`; `GearConfig` defaults are
**tabletMaxEnergy 1,000,000** and **tabletChargeRate 5,000**. Its recipe
is `RIR/AIA/RIR` and the three cube rows are slice 28's.

Pin 11cd443, per part: **register** — `mod_api::ITEM_ENERGY`
(`horizon:item_energy`, in the surface as
`capability:horizon:item_energy`) plus `Registrar::item_capability`;
**read/write** — the stock `ItemComponentEnergy` handler over an int
component (the universalgrid/powah precedent); **charge/discharge** —
`EnergyHandler::{insert,extract}` in a transaction through
`ItemPlace::capability`. All four parts present, so the slice landed
rather than stopping at `blocked(<symbol>)`.

### What the slice ships

- `mekanism:energy_tablet`: a plain item (gunpowder template, UNCOMMON,
  the jar's model, texture and lang), answering `horizon:item_energy`
  with `ItemComponentEnergy` over the `mekanism:energy` int component —
  capacity 1,000,000 FE, 5,000 FE a call in and out
  (`TABLET_CAPACITY`/`TABLET_CHARGE_RATE`, `tablet_insert`/
  `tablet_extract` in `runtime.rs`, TDD red first in
  `slice29-unit-red.log`).
- The machine's middle slot is now a declared container **input** (it is
  upstream's energy/battery slot). Root cause, measured in-game on the
  first attempt (`e2e-slice29-energytablet-probe.log.stale-exchange`):
  with slot 1 not an input, a BlockEntity-place exchange extracted the
  tablet and the changed copy spilled to the input slot, so the energy
  slot read empty after charging. Declaring it an input (the
  charginggadgets charge-slot precedent) keeps the exchange in place.
- `/mekanism tablet read|charge|discharge <pos>` (charge/discharge op
  2), the gauge-dropper precedent: read the slot tablet through
  `ITEM_ENERGY`; charge it from the first neighbouring `horizon:energy`
  source; discharge it into the machine's own buffer — each one
  transaction, refusals returned to the source.
- Recipes: the tablet's own row (`tools/gen_tablet.py`, 1 carried) and
  the three energy-cube tier rows, unblocked in `gen_cabletiers.py`
  (6 carried of 6 jar rows, 0 blocked). The consumed-ingredient counts
  in `craft_check.py` needed the pattern's true multiplicities (gold
  appears three times in `RIR/AIA/RIR`, the tier ingot twice in
  `AEA/IPI/AEA`) — attempt 1 is rename-preserved
  (`e2e-slice29-energytablet-attempt1-craftgivens.log.stale`).

### Coverage — every family this slice ships

| family | status | proof |
|---|---|---|
| the Energy Tablet item (give/place in a machine energy slot, UNCOMMON declaration) | **tested** | `tablet read`: `energy_tablet holds 0/1000000 FE`; give-able in the crafting givens (`mekanism:energy_tablet` placed in grids) |
| charge through `horizon:item_energy` at the jar's 5,000/call cap, source buffer parsed before/after | **tested** | `charged 5000 FE ... (tablet 5000/1000000, mekanism:advanced_energy_cube 15000/16000000)` for a 10,000 ask; cube saved `energy` 20000 -> 15000 |
| discharge through `horizon:item_energy` at the cap, machine buffer parsed before/after | **tested** | `discharged 5000 FE into mekanism:energized_smelter (tablet 0/1000000, ... 5000/20000)`; saved `energy` 0 -> 5000; a second discharge moves 0 |
| a stone in the energy slot (counterfactual) | **tested** | `no energy tablet in the energy slot at 4 64 0` for read and charge |
| the tablet recipe (`RIR/AIA/RIR`, count 1) | **tested** | `energy tablet: 2 mekanism:alloy_infused + 3 minecraft:gold_ingot + 4 minecraft:redstone -> {"count": 1, "item": "mekanism:energy_tablet"}` |
| 3 energy-cube tier recipes (supersedes slice 28's `blocked(energy_tablet)` rows) | **tested** | advanced/elite/ultimate each craft count 1 with the previous cube as the consumed distinctive ingredient; wrong-grid stick control `-> null` |
| the counterfactual can fail | **tested** | `SELFTEST=energy-tablet` (stick for a tablet in the advanced cube) -> `FAIL: advanced energy cube ... expected 1 mekanism:advanced_energy_cube, got None` + `EXIT:1` (`e2e-slice29-energytablet-selftest.log`) |
| cable-tier + bounded legs on the 0.2.29 bytes | **tested** | `e2e-slice29-cabletiers.log`, `e2e-slice29-tiercrafting.log`, `e2e-slice29-circuits.log`, `e2e-slice29-infuser.log`, `e2e-slice29-factories.log`, all PASS + EXIT:0 (47 shaped recipes in `craft_check.py`) |
| a tablet in the energy slot draining into the machine on its tick (upstream's slot behaviour) | **not ported** | recorded deviation below; the harness commands move the energy instead |

### The ladder (pin `11cd443`; forwarded first, scoped-local only after a logged forwarded failure)

| Step | Command | Result |
|---|---|---|
| runtime tests (RED) | `cargo test --offline tablet_tests` on the untouched constants | **14 errors**, tablet API missing (`slice29-unit-red.log`) |
| tests / lints / format | `cargo test --offline`, `cargo clippy --all-targets --offline -- -D warnings`, `cargo fmt --check` (forwarded, `BUILD_LOCAL` unset) | **199 passed** (was 196), clippy exit 0, fmt clean (`slice29-unit.log`, `slice29-clippy.log`, `slice29-fmt.log`) |
| recipe tables / census | `tools/slice20-checks.sh` forwarded | green: `6 cable-tier recipe files match the jar (6 carried of 6 jar rows, 0 blocked)`, `1 tablet recipe file(s) match the jar (1 carried of 1, 0 blocked)`, all other generators/carries green (`slice29-recipe-tables-forwarded.log`) |
| package, twice | `rm -f Cargo.lock && cargo horizon-mod build` (forwarded) | **374,757 B**, 606 entries, `cmp` identical twice (`slice29-build.log`, `slice29-build-second.log`) |
| registry check / fits | forwarded attempt failed (remote has no synced target, `slice29-check-forwarded.log`), then scoped-local `BUILD_LOCAL=1` with `HORIZON_SDK_BASE=…/sdk/11cd443/channel` | exit 0 (`slice29-check.log`, `slice29-fits-pin.log` made for) |
| package gate | `python3 ports/tools/verify-sdk-package.py mekanism` | **1/1**, exit 0 (`slice29-verify-package.log`) |
| launcher build | forwarded attempt failed (remote cwd has no `launcher-game.sh`, `slice29-launcher-build-forwarded.log`), then scoped-local | `native-11cd443-aefe0c896f1c`, mekanism 0.2.29 (`slice29-launcher-build.log`) |
| energy-tablet leg | `tools/e2e-energytablet.sh` (slot e2e step, `BUILD_LOCAL=1`; the forwarded attempt failed logged — no launcher GAME on the remote) | **PASS + EXIT:0** (`e2e-slice29-energytablet.log`) |
| energy-tablet counterfactual | `SELFTEST=energy-tablet` on the same leg | **FAIL + EXIT:1** (`e2e-slice29-energytablet-selftest.log`) |
| cable-tiers / tiercrafting / circuits / infuser / factories legs | `tools/e2e-cabletiers.sh`, `tools/e2e-tiercrafting.sh`, `tools/e2e-circuits.sh`, `tools/e2e-infuser.sh`, `tools/e2e-factories.sh` (scoped-local slot e2e steps) | all **PASS + EXIT:0** on the 0.2.29 bytes |

Scoped-local steps this slice: `check`/`fits`, the launcher build and
the e2e legs (after the logged forwarded failures above); unit, clippy,
fmt, recipe tables and package builds forwarded with `BUILD_LOCAL`
unset. No screenshot was taken (legs are `--offscreen`/headless with
parsed `ctl` replies), so no visual claim is made.

### Harness defects fixed (this port's own, not upstream)

- **The spilling exchange (the slice-29 probe).** First in-game attempt:
  a 10,000 charge moved exactly 5,000 and the cube fell to 15,000, but
  the tablet read back `0/1000000` in the same line and "no energy
  tablet" in the next read. Root cause in the SDK place semantics
  (`ItemPlace::moved_at`): an insert into a BlockEntity slot first tries
  that slot, then spills to the handler's other slots — and the energy
  slot was not a declared input, so the charged tablet landed in the
  input slot. Fixed by declaring the energy slot an input (above);
  proved by the rerun's exact reads.
- **The under-given grids (attempt 1).** The tablet and cube crafts
  returned null with visibly incomplete grids: `craft_check.py` gave
  gold 2 where `RIR/AIA/RIR` places it three times, and the tier ingot
  1 where `AEA/IPI/AEA` places it twice. Fixed the givens; the grids in
  the failed log are the evidence.

### `## Upstream defects fixed`

None found in the artefact. The jar's numbers (1,000,000 FE, 5,000 a
call both ways, always-true predicates) are upstream's own, carried as
they are.

### Deviations this slice records

- **One int component, not a container list.** Upstream's tablet carries
  an `energy_containers` attachment (a list with one basic container);
  the port stores one int, `mekanism:energy`, through the SDK's stock
  handler — same capacity and per-call caps, one container.
- **No tick drain from the energy slot.** Upstream machines pull from a
  battery in their energy slot; this port's machines do not tick-read
  slot 1, so charge/discharge is the harness commands' work (the
  gauge-dropper precedent). The slot is a declared input now, so
  automation can also place a tablet there.
- **The basic cube recipe keeps its slice-1 stand-ins.** Only the
  advanced/elite/ultimate cube tiers carry the jar's grids; the tablet
  itself crafts from its jar pattern over registered members.

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices,rust-review,rust-port

### Changelog (0.2.29) — supersedes 0.2.28

> **0.2.29 — the Energy Tablet and the energy-cube tier recipes.**
> The tablet is a plain item answering the game's `horizon:item_energy`
> capability: 1,000,000 FE at 5,000 FE a call both ways (the jar's
> `GearConfig` numbers), its charge one int component
> (`mekanism:energy`) through the SDK's stock handler. The machines'
> middle slot is now a declared input — it is upstream's energy slot —
> so a capability exchange into a tablet there stays in that slot.
> `/mekanism tablet read|charge|discharge` are the harness readouts.
> The tablet's own `RIR/AIA/RIR` recipe carries, and with it the three
> advanced/elite/ultimate energy-cube rows (`AEA/IPI/AEA` over the tier
> alloy, two tablets, the tier ingot or gem and the previous tier's
> cube) that slice 28 left `blocked(energy_tablet)` — `gen_cabletiers.py`
> now reports 6 carried of 6. Proven in game: a 10,000 charge ask moves
> exactly 5,000 (advanced cube saved energy 20000 -> 15000, tablet
> 0 -> 5000 parsed through the capability), a 10,000 discharge moves
> exactly 5,000 into the smelter (buffer 0 -> 5000 from saved data) and
> a second moves 0, a stone in the slot moves nothing, all four recipes
> craft in a real table with ingredients consumed, the wrong-grid
> control is empty and `SELFTEST=energy-tablet` fails as required; the
> cable-tier, tiercrafting, circuits, infuser and factories legs pass
> on these bytes. Package: **606 entries, 374,757 B**, sha256
> `a84821ab5e84fd7b5730cab50b4d589d2bac19ffc91fc92639e7a7243fa944d8`; at
> pin `11cd443`; 199 tests, clippy `-D warnings` clean.

### `## Next slice`

**Family:** the machine energy slot drains a tablet on tick — the
deviation this slice records above (`FINDINGS.md` slice-29 deviations:
"upstream drains a tablet in the slot into the machine on its tick,
this port moves energy only through the harness commands"), and the
second half of *Next slices* item 9. **Why it fits the tier:** a
machines-shaped tick rule on the shared core (read slot 1 through
`ITEM_ENERGY`, move at most the tablet's 5,000 a tick into the buffer
before the operation spends), no new capability. **In-game assertion:**
a tablet charged to a parsed amount in an Energized Smelter's energy
slot, an ore in its input and no cube or cable beside it: over the
operation the tablet's buffer falls by exactly the FE the buffer
gains/spends (read before and after through `tablet read` and saved
`energy`), the smelter finishes its 10,000 FE operation from the
tablet alone, an empty tablet beside a second ore smelts nothing, and
a `SELFTEST=energy-slot` flip (expecting the empty tablet to smelt)
must fail.

## Slice 30 — the machine energy slot drains its tablet (0.2.30, 2026-12-13)

### The scope authority, quoted

Slice 29's *Next slice* above: the machine energy slot drains a tablet
on tick, the deviation that slice recorded, and the second half of
*Next slices* item 9, with the assertion quoted there (a tablet at a
parsed charge in a smelter's energy slot with an ore and no cube or
cable falls by exactly the operation's FE; an empty tablet smelts
nothing; a `SELFTEST=energy-slot` flip must fail).

### Gate first (jar + pin, logged before any code)

Jar (`slice30-gate-*.log`): `TileEntityElectricMachine.onUpdateServer`
calls `energySlot.fillContainerOrConvert()` every server tick before
the recipe cache processes. The slot returns at once when empty or
when the buffer's `getNeeded()` is 0 (a full buffer preserves the
tablet); otherwise it simulates the item handler's
`extractEnergy(needed)`, simulate-inserts into the machine container,
then executes the accepted amount. A zero extract falls through to
energy-conversion recipes. Per tick the draw is therefore
min(buffer needed, the tablet container's 5,000 per-call rate, held),
before the operation spends; cable insertion is independent and only
shrinks `needed`. An empty tablet moves 0 and the operation holds.

Pin 11cd443, per part: tablet `ITEM_ENERGY` register/read **PRESENT**
(slice 29, unchanged); slot 1 declared container input **PRESENT**
(slice 29); the machine's own slot through `level.capability` during
its own tick **ABSENT as a route** (the placeholder standing in while
it ticks answers no capability for itself); the tick payload's own
slot stack component read/write **PRESENT** (`ItemStack` components
and `set_components` are public at the pin, and the tick already
writes slots 0 and 2 through the payload); the buffer through the
saved `energy` int **PRESENT**. The slice landed on the payload
route rather than stopping at `blocked(<symbol>)`.

### What the slice ships

- `runtime::energy_slot_move` (the needed/rate/held cap above) and
  `runtime::machine_can_work` (the pre-energy checks of
  `process_tick`: input present and enough, output room), TDD red
  first (`slice30-unit-red.log`, 15 errors forwarded).
- `support::drain_energy_slot`: reads the slot-1 tablet's
  `mekanism:energy` component off the tick payload, rewrites it minus
  the move, and adds the move to the machine's buffer before
  `process_tick` spends. `MachinePart` (smelter, chamber, crusher)
  calls it when `machine_can_work`; a tick that drained is never
  answered `Unchanged`. Single tablets only (a payload stack is
  edited whole; upstream's tablet stacks to one).
- This closes slice 29's recorded deviation for the three item
  machines and *Next slices* item 9's machine half.

### Coverage — every family this slice ships

| family | status | proof |
|---|---|---|
| tablet in a smelter energy slot at a parsed 10,000 FE, ore in, no cube/cable: falls exactly 10,000, smelt completes | **tested** | `tablet read 0 64 0: energy_tablet holds 10000/1000000 FE` before (charging cube removed, `block(1,64,0)`: `minecraft:air`), then `output minecraft:iron_ingot x1`, `holds 0/1000000 FE` after, saved `energy` 0 (`e2e-slice30-energyslot.log`) |
| empty tablet beside an ore smelts nothing | **tested** | `0/20000 FE, progress 0/200, input minecraft:iron_ore x1, output empty x0` after 230 ticks, saved `energy` 0, tablet 0 (same leg, S4) |
| idle charged tablet (no ore) drains nothing | **tested** | still `10000/1000000` after 60 ticks, saved `energy` 0 (same leg, S2; the gate deviation below) |
| the counterfactual can fail | **tested** | `SELFTEST=energy-slot` expects the empty tablet to smelt -> FAIL + EXIT:1 (`e2e-slice30-energyslot-selftest.log`) |
| tablet charge/discharge commands unchanged (slice 29 leg) | **tested** | `e2e-slice30-energytablet.log` PASS + EXIT:0 on the 0.2.30 bytes (its smelter holds no ore, so the gate never drains there) |
| cable-tier + bounded legs on the 0.2.30 bytes | **tested** | `e2e-slice30-cabletiers.log`, `e2e-slice30-tiercrafting.log`, `e2e-slice30-circuits.log`, `e2e-slice30-infuser.log`, `e2e-slice30-factories.log`, all PASS + EXIT:0 |
| energy-slot drain on the gas machines, the Metallurgic Infuser, the factories and the fluid machines | **not ported** | recorded deviation below; their Parts keep slice 29's command-only movement |

### The ladder (pin `11cd443`; forwarded first, scoped-local only after a logged forwarded failure)

| Step | Command | Result |
|---|---|---|
| runtime tests (RED) | `cargo test --offline energy_slot_tests` on the untouched functions | **15 errors**, functions missing (`slice30-unit-red.log`, forwarded) |
| tests / lints / format | `cargo test --offline`, `cargo clippy --all-targets --offline -- -D warnings`, `cargo fmt --check` (forwarded, `BUILD_LOCAL` unset) | **201 passed** (was 199), clippy exit 0, fmt clean after fixing the two diffs in my own spots (`slice30-unit.log`, `slice30-clippy-forwarded.log`, `slice30-fmt.log`) |
| recipe tables / census | `tools/slice20-checks.sh` forwarded | green: cable tiers 6/6, tablet 1/1, all other generators/carries green, recipe types ok (`slice30-recipe-tables-forwarded.log`) |
| package, twice | `rm -f Cargo.lock && cargo horizon-mod build` (forwarded) | **376,623 B**, 606 entries, `cmp` identical twice (`slice30-build.log`, `slice30-build-second.log`) |
| registry check / fits | forwarded attempt failed (remote has no synced target, `slice30-check-forwarded.log`), then scoped-local `BUILD_LOCAL=1` with `HORIZON_SDK_BASE` at the delivered port-root package (attempt 1 named the target path from the campaign root and found nothing; corrected) | exit 0 (`slice30-check.log`: `0.2.30`, `11cd443 made for`) |
| package gate | `python3 ports/tools/verify-sdk-package.py mekanism` | **1/1**, exit 0 (`slice30-verify-package.log`) |
| launcher build | forwarded attempt failed (remote cwd has no `launcher-game.sh`, `slice30-launcher-build-forwarded.log`), then scoped-local; attempt 1 hit another port's running native-build lock, attempt 2 clean | `native-11cd443-4a29de88ce1f`, mekanism 0.2.30 (`slice30-launcher-build.log`) |
| energy-slot leg | `tools/e2e-energyslot.sh` (slot e2e step, `BUILD_LOCAL=1`; the forwarded attempt failed logged — no launcher GAME/path remotely, `slice30-e2e-energyslot-forwarded.log`) | **PASS + EXIT:0** (`e2e-slice30-energyslot.log`) |
| energy-slot counterfactual | `SELFTEST=energy-slot` on the same leg | **FAIL + EXIT:1** (`e2e-slice30-energyslot-selftest.log`) |
| tablet command / cable-tiers / bounded legs | `tools/e2e-energytablet.sh`, `tools/e2e-cabletiers.sh`, `tools/e2e-tiercrafting.sh`, `tools/e2e-circuits.sh`, `tools/e2e-infuser.sh`, `tools/e2e-factories.sh` (scoped-local slot e2e steps) | all **PASS + EXIT:0** on the 0.2.30 bytes |

Scoped-local steps this slice: `check`/`fits`, the launcher build and
the e2e legs (after the logged forwarded failures above); unit,
clippy, fmt, recipe tables and package builds forwarded with
`BUILD_LOCAL` unset. No screenshot was taken (legs are `--offscreen`
with parsed `ctl` replies), so no visual claim is made.

### Harness defects fixed (this port's own, not upstream)

- **None in the leg itself:** the slice-30 leg passed first try. Two
  invocation mistakes are recorded in the ladder (the local check
  path from the wrong cwd, and back-to-back launcher builds racing
  another port's native-build lock); neither was a port defect. The
  stale Nov-21 `e2e-attempt-idle-timeout.log` (no EXIT line, sha256
  `f60a195c...cc40b`) was rename-preserved as `.log.stale-noexit`,
  bytes untouched, so the strict log gate reads exit-status evidence
  only — the slice-29 treatment, reapplied.

### `## Upstream defects fixed`

None found in the artefact. The jar's slot semantics (needed-capped
top-up every tick before processing, 5,000 a call) are upstream's own.

### Deviations this slice records

- **Gated drain.** Upstream tops the buffer up every tick whether or
  not the machine can work; this port drains only when the operation
  could spend this tick (`machine_can_work`). The neighbour-pull
  precedent (gas, washer, crystallizer draw only when they could
  work), and it keeps slice 29's command leg — a smelter holding no
  ore — unchanged. A user-facing difference: a tablet left beside an
  idle machine here keeps its charge where upstream would fill the
  buffer.
- **Payload edit, single tablet.** The drain edits the tick payload
  stack's component whole, so only a count-1 tablet drains; a stack
  of tablets (the port's gunpowder template allows one) is left
  alone rather than charging every tablet in it.
- **Three item machines only.** The gas machines and the Metallurgic
  Infuser share the three-slot container and keep command-only
  movement; factories and the fluid machines have no drawn energy
  slot in this port. Their drain is the next slice's gate.

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices,rust-review

### Changelog (0.2.30) — supersedes 0.2.29

> **0.2.30 — the machine energy slot drains its tablet on tick.**
> The smelter, enrichment chamber and crusher now top their buffer up
> from a tablet in slot 1 before the operation spends, upstream's
> fillContainerOrConvert rule: at most the buffer room and the
> tablet charge rate (5,000 FE) a tick, nothing from a full buffer or
> an empty tablet. The drain is gated on the operation being able to
> spend that tick, so an idle machine never draws, and a single
> tablet drains through its own component on the tick payload.
> Proven in game: a tablet parsed at 10,000 FE (charging cube removed
> and read back as air, no cable anywhere) falls exactly the
> operation's 10,000 FE to 0 and smelts the ingot with the saved
> buffer ending 0; an idle charged tablet keeps its 10,000 over 60
> ticks; an empty tablet leaves its ore untouched and the buffer 0
> over 230 ticks; SELFTEST=energy-slot fails as required. The tablet
> command, cable-tier and bounded legs pass on these bytes. Package:
> **606 entries, 376,623 B**, sha256
> `ccf368a0644aeecef8bba82eb9bc6ce931841efc45cf0b2d670575244bf93bbf`;
> at pin `11cd443`; 201 tests, clippy `-D warnings` clean.

### `## Next slice`

**Family:** the energy-slot drain on the gas machines and the
Metallurgic Infuser — the remainder of FINDINGS item 9 this slice
records. Both Parts share the three-slot container (slot 1 is a
declared input) and already pull their chemical only when the
operation could work, so the same payload drain fits behind the
same gate shape with each Part's own pre-work checks (gas present
for the recipe, infuse present in the tank). **Why it fits the
tier:** a machines-shaped tick rule on Parts that already exist,
no new capability and no new slot. **In-game assertion:** a tablet
at a parsed charge in a Chemical Injection Chamber's energy slot,
raw ore in its input, its gas tank topped from a neighbour and no
cube or cable: over one 80,000 FE operation the tablet falls by
exactly what the buffer lacked (parsed before/after through
`tablet read`), an empty tablet beside a second ore makes nothing,
and a `SELFTEST=energy-slot-gas` flip must fail.

## Slice 31 — the gas machines and the Metallurgic Infuser drain their energy slot (0.2.31, 2026-12-13)

### The scope authority, quoted

Slice 30's *Next slice* above: the energy-slot drain on the gas
machines and the Metallurgic Infuser, the remainder of FINDINGS item 9,
with its assertion quoted there (a tablet at a parsed charge in a
Chemical Injection Chamber's energy slot, raw ore in its input, its gas
tank topped and no cube or cable: over one 80,000 FE operation the
tablet falls by exactly what the buffer lacked; an empty tablet makes
nothing; a `SELFTEST=energy-slot-gas` flip must fail).

### Gate first (jar + pin, logged before any code)

Jar (`slice31-gate-*.log`): `TileEntityAdvancedElectricMachine`
onUpdateServer — super, `energySlot.fillContainerOrConvert()`, the gas
slot's `fillTankOrConvert()`, then the recipe cache processes; neither
the Injection nor the Purification Chamber overrides it.
`TileEntityMetallurgicInfuser` runs the same order with its infusion
slot. The fill is slice 30's rule: per tick, before that tick's
process, min(buffer needed, the tablet's 5,000 per-call rate, held);
a full buffer preserves the tablet, an empty one moves 0. The process
then spends per operating tick (injection 400 FE/t x 200 = 80,000 FE,
purification 200 FE/t, infuser 50 FE/t) plus one tick's gas (gas
machines) or the operation's chemical at the finish (infuser); a
gas-less operation holds and spends nothing.

Pin 11cd443, per part: tablet `ITEM_ENERGY` register/read **PRESENT**
(slice 29); slot 1 declared container input **PRESENT** (the shared
three-slot `container()` serves GasPart and MetallurgicPart);
the tick payload's own slot stack component read/write **PRESENT**
(both Parts already write slots 0 and 2 through the payload;
`ItemStack::components`/`set_components` are public at the pin);
the buffer through the saved `energy` int **PRESENT** (GasPart's is
the upgraded capacity); the own tank **PRESENT** (`read_tank`) and a
read-only neighbour chemical peek **PRESENT** (`level.capability`
`mekanism:chemical` + `ResourceHandler::resource`/`amount`, the
pull route read-only). The own-slot capability during its own tick
stays ABSENT as a route (slice 30's verdict) — the payload route
landed instead. No `blocked(<symbol>)` was needed on either Part.

### What the slice ships

- `runtime::gas_items_can_work` / `gas_can_work` and
  `infusing_items_can_work` / `infusing_can_work` (+2 tests; TDD red
  first, `slice31-unit-red-forwarded.log`: 15 errors, EXIT:101): the
  pre-energy checks of `process_gas_tick` / `process_infusing_tick`,
  the gas/chemical requirement included in the full forms.
- `support::drain_energy_slot` (slice 30's helper) called in
  `GasPart::block_entity_tick` and `MetallurgicPart::block_entity_tick`
  before their neighbour pulls, so a 0 buffer draws 5,000 and can pull
  and spend that same tick (upstream's fill-before-process order in
  the port's pull shape). The gate is the full can-work check, or the
  item checks plus a peeked neighbour holding the recipe chemical the
  pull would take (`support::neighbour_chemical_present`,
  `infusing_neighbour_can_work`); a drained tick is never `Unchanged`.
- This closes FINDINGS item 9's gas/infuser remainder. The factories
  and the fluid machines draw no energy slot in this port yet.

### Coverage — every family this slice ships

| family | status | proof |
|---|---|---|
| tablet in an Injection Chamber energy slot at a parsed 80,000 FE, raw ore + its hydrogen chloride in its own tank, no cube/cable: falls exactly 80,000, 8 shards out | **tested** | `energy_tablet holds 80000/1000000 FE` before (all four charging cubes removed, each read back `minecraft:air`), then `output mekanism:shard_iron x8`, `holds 0/1000000 FE`, tank `holds nothing 0/210`, saved `energy` 0 (`e2e-slice31-energyslotgas.log` S3) |
| the same GasPart purifies: parsed 40,000 FE tablet, ore + oxygen, falls exactly 40,000, 3 clumps out | **tested** | `output mekanism:clump_iron x3`, tablet 40000 -> 0, oxygen `holds nothing 0/210`, saved 0 (same leg, S4) |
| tablet in a Metallurgic Infuser energy slot at a parsed 10,000 FE, copper ingot + 10 redstone in its tank: falls exactly 10,000, one infused alloy out | **tested** | `output mekanism:alloy_infused x1`, tablet 10000 -> 0, tank `holds nothing 0/1000`, saved 0 (same leg, S5) |
| empty tablet beside ore + gas makes nothing (injection and infuser) | **tested** | injection: `0/160000 FE, progress 0/200, input minecraft:raw_iron x3, output empty x0`, gas still `200/210` parsed, saved 0 (S6); infuser: ingot untouched parsed, redstone still `10/1000` parsed, saved 0 (S7) |
| charged tablet with ore but no gas anywhere drains nothing | **tested** | still `10000/1000000` after 60 ticks, ore untouched parsed, saved 0 (S8) |
| the counterfactual can fail | **tested** | `SELFTEST=energy-slot-gas` expects the empty tablet to inject -> FAIL + EXIT:1 (`e2e-slice31-energyslotgas-selftest.log`) |
| slice-30 smelter energy slot unchanged on these bytes | **tested** | `e2e-slice31-energyslot.log` PASS + EXIT:0 |
| tablet charge/discharge commands unchanged (slice 29 leg) | **tested** | `e2e-slice31-energytablet.log` PASS + EXIT:0 on the 0.2.31 bytes |
| cable-tier + bounded legs on the 0.2.31 bytes | **tested** | `e2e-slice31-cabletiers.log`, `e2e-slice31-tiercrafting.log`, `e2e-slice31-circuits.log`, `e2e-slice31-infuser.log`, `e2e-slice31-factories.log`, all PASS + EXIT:0 |
| energy-slot drain on the factories and the fluid machines | **not ported** | recorded deviation below; their Parts draw no energy slot in this port and keep command-only movement |

### The ladder (pin `11cd443`; forwarded first, scoped-local only after a logged forwarded failure)

| Step | Command | Result |
|---|---|---|
| runtime tests (RED) | `cargo test --offline energy_slot_tests` | **15 errors**, EXIT:101 forwarded (`slice31-unit-red-forwarded.log`) |
| tests / lints / format | `cargo test --offline`, `cargo clippy --all-targets --offline -- -D warnings`, `cargo fmt --check` (forwarded, `BUILD_LOCAL` unset) | **203 passed** (was 201), clippy exit 0 after combining the gas gate's identical branches, fmt clean after the two diffs in my own spots (`slice31-unit.log`, `slice31-clippy-forwarded.log`, `slice31-fmt.log`) |
| recipe tables / census | `tools/slice20-checks.sh` forwarded | green: cable tiers 6/6, tablet 1/1, all other generators/carries green, recipe types ok (`slice31-recipe-tables-forwarded.log`) |
| package, twice | `rm -f Cargo.lock && cargo horizon-mod build` (forwarded) | **378,519 B**, 606 entries, `cmp` identical twice (`slice31-build.log`, `slice31-build-second.log`) |
| registry check / fits | forwarded attempt failed (remote has no synced target, `slice31-check-forwarded.log`), then scoped-local `BUILD_LOCAL=1` with `HORIZON_SDK_BASE` at the delivered port-root package | exit 0 (`slice31-check.log`: `0.2.31`; `slice31-fits.log`: `11cd443 made for`) |
| package gate | `python3 ports/tools/verify-sdk-package.py mekanism` | **1/1**, exit 0 (`slice31-verify-package.log`) |
| launcher build | forwarded attempt failed (remote cwd has no `launcher-game.sh`, `slice31-launcher-build-forwarded.log`), then scoped-local | `native-11cd443-f12c111ec1e9`, mekanism 0.2.31 (`slice31-launcher-build.log`) |
| energy-slot-gas leg | `tools/e2e-energyslotgas.sh` (slot e2e step, `BUILD_LOCAL=1`; the forwarded attempt failed logged — no exported game remotely, `slice31-e2e-energyslotgas-forwarded.log`) | **PASS + EXIT:0** (`e2e-slice31-energyslotgas.log`) |
| energy-slot-gas counterfactual | `SELFTEST=energy-slot-gas` on the same leg | **FAIL + EXIT:1** (`e2e-slice31-energyslotgas-selftest.log`) |
| smelter energy-slot / tablet command / cable-tiers / bounded legs | `tools/e2e-energyslot.sh`, `tools/e2e-energytablet.sh`, `tools/e2e-cabletiers.sh`, `tools/e2e-tiercrafting.sh`, `tools/e2e-circuits.sh`, `tools/e2e-infuser.sh`, `tools/e2e-factories.sh` (scoped-local slot e2e steps) | all **PASS + EXIT:0** on the 0.2.31 bytes |

Scoped-local steps this slice: `check`/`fits`, the launcher build and
the e2e legs (after the logged forwarded failures above); unit,
clippy, fmt, recipe tables and package builds forwarded with
`BUILD_LOCAL` unset. No screenshot was taken (legs are `--offscreen`
with parsed `ctl` replies), so no visual claim is made.

### Harness defects fixed (this port's own, not upstream)

- **The infuser assertion string** (leg attempt 1, preserved as
  `e2e-slice31-energyslotgas-attempt1.log.stale`): the Metallurgic
  Infuser's info line carries an `infuse <chemical> <amount>/1000`
  segment between input and output, so the S5/S7 expectations missed
  the product line that was parsed present (`output
  mekanism:alloy_infused x1` in the failing line itself). The port's
  behaviour was correct; the leg's strings were fixed and the leg
  re-run green. One clippy `if_same_then_else` in the new gas gate was
  combined into one `||` condition (attempt 1 of the lint step).
- **The stale Nov-21 log again:** `e2e-attempt-idle-timeout.log` (no
  EXIT line, sha256 `f60a195c...cc40b`, the same bytes slice 30
  rename-preserved) had reappeared in the evidence dir, failing the
  strict log gate. It is rename-preserved again as
  `.log.stale-noexit8`, bytes untouched.

### `## Upstream defects fixed`

None found in the artefact. The jar's slot semantics (needed-capped
top-up every tick before processing, 5,000 a call, gas slot fill
between the energy fill and the process) are upstream's own.

### Deviations this slice records

- **Gated drain, chemical included.** Upstream tops the buffer up
  every tick whether or not the machine can work; this port drains
  only when the operation could spend this tick, gas/infuse chemical
  present included (own tank, or a neighbour peeked holding the
  recipe chemical). The neighbour-pull precedent (gas, washer,
  crystallizer draw only when they could work), and the reason a
  charged tablet beside a gas-less chamber keeps its charge here
  (S8) where upstream would fill the buffer.
- **Drain before pull.** The port's gas/infuse supply is a neighbour
  pull that itself requires energy, so the drain precedes it: a
  0-buffer machine draws 5,000, pulls that tick's chemical, and
  spends — upstream's ordering with the port's transport, and the
  exact-80,000 fall in S3 depends on it.
- **Payload edit, single tablet.** As slice 30: only a count-1 tablet
  drains.
- **Factories and fluid machines unchanged.** `FactoryPart` /
  `GasFactoryPart` declare process slot pairs and no energy slot;
  the washer, crystallizer and kin draw no energy slot in this port.
  Their energy slot is the next slice's gate.

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices,rust-review

### Changelog (0.2.31) — supersedes 0.2.30

> **0.2.31 — the gas machines and the Metallurgic Infuser drain their energy slot on tick.**
> The Chemical Injection Chamber, Purification Chamber and Metallurgic
> Infuser top their buffer up from a tablet in slot 1 before the chemical
> pull and the operation spend that tick, upstream's
> fillContainerOrConvert order: at most the buffer room and the tablet
> charge rate (5,000 FE) a tick, nothing from a full buffer or an empty
> tablet, and nothing unless the operation could spend that tick with
> its gas or infuse chemical present. Proven in game: parsed tablets
> fall exactly their operations (injection 80,000 -> 0 for 8 shards and
> 200 hydrogen chloride, purification 40,000 -> 0 for 3 clumps and 200
> oxygen, infuser 10,000 -> 0 for one infused alloy and its 10 redstone)
> with no cube or cable beside any machine; empty tablets make nothing
> (ore/ingot and gas/chemical untouched parsed, buffers 0); a charged
> tablet with no gas drains nothing; SELFTEST=energy-slot-gas fails as
> required. The smelter energy-slot, tablet-command, cable-tier and
> bounded legs pass on these bytes. Package: **606 entries, 378,519 B**,
> sha256 `d98baa6096c66550d09f2f6e14e3c8637d0673e0ba1f929827ab91fb6173eccb`;
> at pin `11cd443`; 203 tests, clippy `-D warnings` clean.

### `## Next slice`

**Family:** an energy slot (and its drain) for the factories — the
remainder of FINDINGS item 9 this slice records. `FactoryPart` and
`GasFactoryPart` declare only process input/output pairs today, so the
gate is jar-first: the factory container layout and its energy slot's
index in upstream's GUI, then the same payload drain behind each
Part's own can-work checks (any process able to spend this tick).
**Why it fits the tier:** a machines-shaped slot on Parts that already
exist, extending the shared-core slices; the fluid machines (washer,
crystallizer, dissolution) draw no energy slot either and follow in
the same gate if their containers admit one. **In-game assertion:** a
tablet at a parsed charge in a Basic Smelting Factory's energy slot,
three iron ore in its three process inputs and no cube or cable: over
one parallel operation (3 x 10,000 FE) the tablet falls by exactly
what the buffer lacked, three ingots land in the three outputs, and an
empty tablet beside a second set of three ore makes nothing; a
`SELFTEST=energy-slot-factory` flip must fail.

## Slice 32 — the factories drain their energy slot (0.2.32, 2026-12-13)

### The scope authority, quoted

Slice 31's *Next slice* above: an energy slot (and its drain) for the
factories, the remainder of FINDINGS item 9, with its assertion quoted
there (a tablet at a parsed charge in a Basic Smelting Factory's energy
slot, three iron ore in its three process inputs and no cube or cable:
over one parallel operation (3 x 10,000 FE) the tablet falls by exactly
what the buffer lacked, three ingots land in the three outputs, and an
empty tablet beside a second set of three ore makes nothing; a
`SELFTEST=energy-slot-factory` flip must fail).

### Gate first (jar + pin, logged before any code)

Jar (`slice32-gate-*.log`): `TileEntityFactory` owns the one
`EnergyInventorySlot energySlot` every factory shares.
`getInitialInventory` calls the subclass `addSlots` first, then adds the
energy slot last (`EnergyInventorySlot.fillOrConvert(...)` at GUI point
7,13). `TileEntityItemToItemFactory.addSlots` adds, per process, a
`FactoryInputInventorySlot` then an `OutputInventorySlot` — interleaved
[in0,out0,in1,out1,in2,out2] at BASIC (`FactoryTier` BASIC 3 / ADVANCED
5 / ELITE 7 / ULTIMATE 9) — so the item factory's energy slot is index
2xprocesses. `TileEntityItemStackChemicalToItemStackFactory.addSlots`
(gas factories) adds its chemical slot after the pairs and before the
base class adds the energy slot, putting upstream's gas-factory energy
slot at 2xprocesses+1. `TileEntityFactory.onUpdateServer`: super, then
`energySlot.fillContainerOrConvert()` once, then `handleSecondaryFuel()`,
then every process's recipe monitor `updateAndProcess()` in order — one
fill a tick for the whole factory, before any process spends. The fill
is slice 30's rule: min(buffer needed, the tablet's 5,000 per-call rate,
held); each process then spends its base machine's usage per tick from
the one shared buffer, so one Basic Smelting Factory parallel operation
is 3 x 200 ticks x 50 FE/t = 30,000 FE against its 30,000 FE buffer
(half the smelter's 20,000 storage per process). The brief's 3x10,000 FE
re-derived: confirmed.

Pin `11cd443`, per part: tablet `ITEM_ENERGY` register/read **PRESENT**
(slice 29); the tick payload's own slot stack component read/write
**PRESENT** (both factory Parts already write their process slots
through `event.entity.items`; `ItemStack::components`/`set_components`
public at the pin — the slice-30/31 payload route); the buffer through
the saved `energy` int **PRESENT** (each Part's upgraded capacity); the
gas factory's own tank **PRESENT** (`read_tank`) and a read-only
neighbour chemical peek **PRESENT** (`neighbour_chemical_present`).
The container declaration needed one change in this port, no new pin
symbol: `factory_container` grows the trailing energy slot (faces and
inputs include it, slice 29's tablet-exchange rule). The own-slot
capability during its own tick stays ABSENT as a route (slice 30) — the
payload route landed instead. No `blocked(<symbol>)` on either Part.

Port-layout note: this port's process slots stay inputs-first
([in0,in1,in2,out0,out1,out2] at basic) and the energy slot is appended
at index 2xprocesses for both Parts, so existing saves and legs keep
their slot indices; the gas factories differ from upstream by the one
chemical item slot this port never drew (its tank is the interface).

### What the slice ships

- `runtime::factory_items_can_work`, `gas_factory_items_can_work` and
  `gas_factory_can_work` (+2 tests; TDD red first,
  `slice32-unit-red-forwarded.log`: 10 errors, EXIT:101 forwarded): the
  any-process form of `machine_can_work` / `gas_items_can_work` /
  `gas_can_work` — the drain gate for a factory is "any process could
  spend this tick", gas included for the gas factories.
- `support::drain_energy_slot_at` (slice 30's `drain_energy_slot`
  generalised to an explicit slot and a bare buffer int) called in
  `FactoryPart::block_entity_tick` and `GasFactoryPart::block_entity_tick`
  before `process_factory_tick` / the gas pull, at
  `factory_energy_slot(processes)`; a drained tick is never `Unchanged`.
  The gas factory's neighbour half is
  `support::gas_factory_neighbour_can_work`. Both Parts resize their
  payload to processesx2+1 slots.
- `factory_container` declares the extra slot for every factory tier
  (7/11/15/19 slots at 3/5/7/9 processes), and the `/mekanism tablet`
  commands resolve a factory's energy slot from the block at the
  position (`energy_slot_at`), so `tablet read|charge|discharge` work
  on factories as on the three-slot machines.
- This closes FINDINGS item 9's factory remainder. The fluid machines
  draw no energy slot in this port yet.

### Coverage — every family this slice ships

| family | status | proof |
|---|---|---|
| tablet in a Basic Smelting Factory energy slot (container.6) at a parsed 30,000 FE, one iron ore in each process input, no cube/cable: falls exactly 30,000, three ingots out | **tested** | `energy_tablet holds 30000/1000000 FE` before (both charging cubes removed, each read back `minecraft:air`), then `output minecraft:iron_ingot x3`, tablet `0/1000000 FE` after, saved buffer 0 (`e2e-slice32-energyfactory.log` S2) |
| empty tablet beside a second set of three ore makes nothing | **tested** | `0/30000 FE (3 processes), progress 0/200, input minecraft:iron_ore x3, output empty x0`, tablet `0/1000000 FE`, saved 0 (same leg, S3) |
| the counterfactual can fail | **tested** | `SELFTEST=energy-slot-factory` expects the second set to smelt -> FAIL + EXIT:1 (`e2e-slice32-energyfactory-selftest.log`) |
| slice-31 gas machines + infuser drain unchanged on these bytes | **tested** | `e2e-slice32-energyslotgas.log` PASS + EXIT:0 |
| slice-30 smelter energy slot unchanged | **tested** | `e2e-slice32-energyslot.log` PASS + EXIT:0 |
| tablet charge/discharge commands unchanged, now incl. factories | **tested** | `e2e-slice32-energytablet.log` PASS + EXIT:0; factory charging exercised in S1 of the energyfactory leg (`tablet charge` into container.6, parsed 5000 a call to 30000) |
| cable-tier, tiercrafting, circuits, infuser, factories legs on the 0.2.32 bytes | **tested** | all PASS + EXIT:0 (`e2e-slice32-cabletiers.log`, `e2e-slice32-tiercrafting.log`, `e2e-slice32-circuits.log`, `e2e-slice32-infuser.log`, `e2e-slice32-factories.log`) |
| energy-slot drain on the gas factories at a parsed fall (injecting/purifying) | **not ported** as an in-game assertion this slice | `GasFactoryPart` carries the same gated drain and all tiers declare the slot, but the brief's minimum proof is the Basic Smelting Factory; the factories leg on these bytes still passes its gas-factory operation exactly (360,000 FE, 1,800 oxygen) with command-set energy |
| energy-slot drain on the fluid machines (washer, crystallizer, dissolution, oxidizer, infuser, separator, condensentrator) | **not ported** | recorded deviation below; their containers admit no energy slot in this port and keep command/capability-only movement |

### The ladder (pin `11cd443`; forwarded first, scoped-local only after a logged forwarded failure)

| Step | Command | Result |
|---|---|---|
| runtime tests (RED) | `cargo test --offline energy_slot_tests` | **10 errors**, EXIT:101 forwarded (`slice32-unit-red-forwarded.log`) |
| tests / lints / format | `cargo test --offline`, `cargo clippy --all-targets --offline -- -D warnings`, `cargo fmt --check` (forwarded, `BUILD_LOCAL` unset) | **205 passed** (was 203), clippy exit 0 after dropping one unused import, fmt clean after re-wrapping my own spots (`slice32-unit-forwarded.log`, `slice32-clippy-forwarded.log`, `slice32-fmt-forwarded.log`) |
| recipe tables / census | `tools/slice20-checks.sh` forwarded | green: all generators/carries, block tags, recipe types ok (`slice32-recipe-tables-forwarded.log`) |
| package, twice | `rm -f Cargo.lock && cargo horizon-mod build` (forwarded) | **380,741 B**, 606 entries, `cmp` identical twice (`slice32-build.log`, `slice32-build-second.log`) |
| registry check / fits | forwarded attempt failed (remote has no synced target, `slice32-check-forwarded.log`), then scoped-local `BUILD_LOCAL=1` with `HORIZON_SDK_BASE` at the delivered port-root package | exit 0 (`slice32-check.log`: `0.2.32`; `11cd443 made for`) |
| package gate | `python3 ports/tools/verify-sdk-package.py mekanism` | **1/1**, exit 0 (`slice32-verify-package.log`) |
| launcher build | forwarded attempt failed (remote cwd has no `launcher-game.sh`, `slice32-launcher-build-forwarded.log`), then scoped-local | `native-11cd443-a9d5b45640ea`, mekanism 0.2.32 (`slice32-launcher-build.log`) |
| energy-factory leg | `tools/e2e-energyfactory.sh` (slot e2e step, `BUILD_LOCAL=1`; the forwarded attempt failed logged — no exported game remotely, `slice32-e2e-energyfactory-forwarded.log`) | **PASS + EXIT:0** (`e2e-slice32-energyfactory.log`) |
| energy-factory counterfactual | `SELFTEST=energy-slot-factory` on the same leg | **FAIL + EXIT:1** (`e2e-slice32-energyfactory-selftest.log`) |
| energyslotgas / smelter / tablet-command / cable-tier / bounded legs | `tools/e2e-energyslotgas.sh`, `tools/e2e-energyslot.sh`, `tools/e2e-energytablet.sh`, `tools/e2e-cabletiers.sh`, `tools/e2e-tiercrafting.sh`, `tools/e2e-circuits.sh`, `tools/e2e-infuser.sh`, `tools/e2e-factories.sh` (scoped-local slot e2e steps, per the slice-31 e2e-no-game precedent) | all **PASS + EXIT:0** on the 0.2.32 bytes |

Scoped-local steps this slice: `check`/`fits`, the launcher build and
the e2e legs (after the logged forwarded failures above); unit,
clippy, fmt, recipe tables and package builds forwarded with
`BUILD_LOCAL` unset. No screenshot was taken (legs are `--offscreen`
with parsed `ctl` replies), so no visual claim is made.

### Harness defects fixed (this port's own, not upstream)

- **The build-slot e2e path** (leg attempt 1, preserved as
  `e2e-slice32-energyfactory-attempt1.log.stale`): invoking the leg as
  `tools/e2e-energyfactory.sh` resolved from the campaign root and the
  guard reported no such file (EXIT:127 before the game started). The
  leg is invoked as `bash ports/mekanism/tools/e2e-energyfactory.sh`,
  which the guard runs from the port; the scenario itself passed first
  try once invoked correctly. The port's behaviour was never in doubt.
- **The factory gate test's table:** the first green attempt failed one
  new test (204 passed, 1 failed) because `smelting::lookup` ships only
  the jar's dust rows — vanilla rows come from the live registry — so
  the working process carries iron dust in the test.
- **The stale Nov-21 log again:** `e2e-attempt-idle-timeout.log` (no
  EXIT line, sha256 `f60a195c...cc40b`, the same bytes slices 30-31
  rename-preserved) had reappeared in the evidence dir, failing the
  strict log gate. It is rename-preserved again as
  `.log.stale-noexit9`, bytes untouched.

### `## Upstream defects fixed`

None found in the artefact. The jar's factory slot semantics (one
needed-capped top-up a tick before every process, 5,000 a call) are
upstream's own.

### Deviations this slice records

- **Gated drain, any process.** Upstream tops the buffer up every tick
  whether or not any process can work; this port drains only when at
  least one process could spend this tick (gas included for the gas
  factories: own tank, or a peeked neighbour holding the recipe gas).
  The slice-30/31 precedent, extended from one process to any of a
  factory's processes.
- **Port slot order kept.** Upstream interleaves input/output per
  process and puts a gas factory's chemical slot before its energy
  slot; this port keeps its inputs-first process slots (existing saves
  and legs index them) and appends the energy slot at 2xprocesses for
  both Parts. The tablets still sit where upstream's count puts the
  item factories' energy slot (6 at basic).
- **Payload edit, single tablet.** As slices 30-31: only a count-1
  tablet drains.
- **Fluid machines unchanged.** The washer, crystallizer and kin draw
  no energy slot in this port. Their energy slot is the next slice's
  gate.

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices,rust-review

### Changelog (0.2.32) — supersedes 0.2.31

> **0.2.32 — the factories drain their energy slot on tick.**
> Every factory (smelting, enriching, crushing, injecting and purifying
> at all four tiers) gains the energy-battery slot after its process
> slots in its container, and its tick tops the one shared buffer up
> from a tablet there before any process spends — upstream's
> `TileEntityFactory` order, at most the buffer room and the tablet
> charge rate (5,000 FE) a tick, nothing from a full buffer or an empty
> tablet, and nothing unless at least one process could spend that
> tick. The `/mekanism tablet` commands resolve a factory's slot from
> the block at the position. Proven in game: a parsed 30,000 FE tablet
> in a Basic Smelting Factory with no cube or cable falls exactly
> 30,000 FE over one parallel operation (3 x 10,000 FE) for three
> ingots, an empty tablet beside a second set of three ore makes
> nothing, and SELFTEST=energy-slot-factory fails as required. The
> gas-machine, smelter, tablet-command, cable-tier and bounded legs
> pass on these bytes. Package: **606 entries, 380,741 B**, sha256
> `d785b9787571060a08dbde0570625d0565cddbfd64628ab17b63380fe15fd317`;
> at pin `11cd443`; 205 tests, clippy `-D warnings` clean.

### `## Next slice`

**Family:** an energy slot (and its drain) for the fluid machines —
the remainder of FINDINGS item 9. The washer, crystallizer,
dissolution chamber, oxidizer, chemical infuser, separator and
condensentrator declare no energy slot in this port (their upstream
containers carry one beside their fluid/chemical container slots), so
the gate is jar-first: each machine's container layout and its energy
slot's place in it, then the same payload drain behind each Part's own
can-work check (water/acid/slurry present, output room, energy for the
tick). **Why it fits the tier:** a machines-shaped slot on Parts that
already exist, extending the shared-core slices; the washer is the
smallest first proof (one fluid input, one chemical input, one
operation). **In-game assertion:** a tablet at a parsed charge in a
Chemical Washer's energy slot, its water and dirty-slurry tanks filled
parsed and no cube or cable beside it: over one 40,000 FE operation
the tablet falls by exactly what the buffer lacked, one unit of clean
slurry lands in the output tank, an empty tablet beside a refilled set
makes nothing, and a `SELFTEST=energy-slot-fluid` flip must fail.
(From `notes.md` slice-32 `## Next slice`.)

## Slice 33 — the Chemical Washer drains its energy slot (0.2.33, 2026-12-13)

### The scope authority, quoted

Slice 32's *Next slice* above: an energy slot (and its drain) for the
fluid machines, the remainder of FINDINGS item 9, washer first, with
its assertion quoted there (a tablet at a parsed charge in a Chemical
Washer's energy slot, its water and dirty-slurry tanks filled parsed
and no cube or cable beside it: over one 40,000 FE operation the tablet
falls by exactly what the buffer lacked, one unit of clean slurry lands
in the output tank, an empty tablet beside a refilled set makes
nothing, and a `SELFTEST=energy-slot-fluid` flip must fail). The brief
names the washer the minimum subset; the other fluid machines are
gated below and narrowed, not landed.

### Gate first (jar + pin, logged before any code)

Jar (`slice33-gate-*.log`): every fluid machine owns an
`EnergyInventorySlot energySlot`, added **last** in
`getInitialInventory`, and every `onUpdateServer` runs super, then
`energySlot.fillContainerOrConvert()`, then its fluid/chemical slot
fills, then the recipe cache. Upstream indices: washer 3 (after
`FluidInventorySlot.fill` (180,71), `OutputInventorySlot`
fluidOutputSlot (180,102), `ChemicalInventorySlot.drain`
slurryOutputSlot (152,56); energy at (152,14)), crystallizer 2,
dissolution 3, oxidizer 2, chemical infuser 3, separator 3,
condensentrator 4. The fill is slice 30's rule: min(buffer needed,
tablet 5,000 per call, held), once a tick before that tick's spend; a
full buffer preserves the tablet, an empty one moves 0.

The 40,000 FE figure, re-derived rather than inherited:
`UsageConfig.chemicalWasher` is **200L** and
`StorageConfig.chemicalWasher` **80,000L, 1** (javap on the jar's
config classes, `slice33-gate-jar-UsageConfig-c.log` /
`StorageConfig-c.log`). The port's washer operation is
`WASHER_OPERATION` = 200 ticks x 200 FE/t = **40,000 FE**, the shape
slice 8 shipped and its wash sweep proves per row in game. So a 0
buffer with water and dirty slurry present and a tablet holding
40,000 falls exactly 40,000 over one operation. (The jar's washer
class is `TileEntityRecipeMachine`/CachedRecipe-based and sets no
required ticks; the port's 200-tick operation is its established
recorded shape, and this slice proves the port's own figure against
it — the gate log says so plainly.)

Pin `11cd443`, per part: tablet `ITEM_ENERGY` register/read **PRESENT**
(slice 29); the tick payload's own slot stack component read/write
**PRESENT** (`ItemStack::components`/`set_components` public at the
pin — the slice-30/31/32 payload route); the buffer through the saved
`energy` int **PRESENT** on every fluid Part. Per part beyond that:
washer water (`read_washer_fluid`) and slurry tanks
(`read_washer_tanks`) **PRESENT**, neighbour chemical peek **PRESENT**
(`neighbour_chemical_present`), container declaration absent (one
change in this port, no new pin symbol); crystallizer tank/container
**PRESENT**; dissolution acid/output tanks and container **PRESENT**;
oxidizer tank/container **PRESENT**; chemical infuser's three tanks
**PRESENT**, container absent; separator water/tanks **PRESENT**,
container absent; condensentrator water/gas tanks **PRESENT**,
container absent. The own-slot capability during its own tick stays
ABSENT as a route (slice 30) — the payload route landed instead. No
`blocked(<symbol>)` on any part; the six parts beyond the washer are
deferred by the brief's minimum scope, recorded below.

Port-layout note: this port drew **no** container for the washer (its
tanks are the interface, slice 8), so following slice 32's precedent
(keep the port's drawn indices, append the energy slot after them) the
washer's energy slot is `container.0` — the only slot drawn. Upstream's
index 3 is the deviation: its three preceding slots are container
conveniences over the same tanks.

### What the slice ships

- `runtime::washing_can_work` (+1 test; TDD red first,
  `slice33-unit-red-forwarded.log`: 11 errors, EXIT:101 forwarded): the
  pre-energy checks of `process_wash_tick` — own dirty tank holds a
  rowed slurry at the operation's amount, water tank holds the
  recipe's fluid at its amount, output tank has room.
- `support::drain_energy_slot_at` called in
  `WasherPart::block_entity_tick` before `washer_draw` /
  `process_wash_tick`, at `WASHER_ENERGY_SLOT`, gated on
  `washing_can_work` or `washer_neighbour_can_work` (the same checks
  with the dirty slurry a neighbour peek holds); a drained or resized
  tick is never `Unchanged`.
- `washer_container` declares the one energy slot as a declared input
  (slice 29's tablet-exchange rule), and `/mekanism tablet
  read|charge|discharge` resolve a washer's slot from the block at the
  position (`energy_slot_at`).
- This narrows FINDINGS item 9's fluid remainder: the washer is done;
  the crystallizer, dissolution chamber, oxidizer, chemical infuser,
  separator and condensentrator remain.

### Coverage — every family this slice ships

| family | status | proof |
|---|---|---|
| tablet in a Chemical Washer energy slot (container.0) at a parsed 40,000 FE, water tank filled parsed (10,000 mB through `horizon:fluids`), neighbour dirty tank 1,000 parsed, no cube/cable: falls exactly 40,000 over one operation, one clean slurry out | **tested** | `energy_tablet holds 40000/1000000 FE` before (charging cube removed, read back `minecraft:air`), then `output mekanism:clean_iron x1`, tablet `0/1000000 FE`, saved `fluids[0].Amount` 9995, `output_chemical`/`output_amount` 1/1, saved `energy` 0, neighbour `999/64000`, own input tank `holds nothing 0/10000` (`e2e-slice33-energyfluid.log` S2) |
| empty tablet beside a second filled washer makes nothing | **tested** | `0/80000 FE, progress 0/200, water 1000/10000 mB, input empty x0, output empty x0`, water saved 1000, neighbour still `1000/64000` parsed, saved `energy` 0, tablet 0 (same leg, S3) |
| the counterfactual can fail | **tested** | `SELFTEST=energy-slot-fluid` expects the empty tablet to wash -> FAIL + EXIT:1 (`e2e-slice33-energyfluid-selftest.log`) |
| slice-32 factories unchanged on these bytes | **tested** | `e2e-slice33-energyfactory.log` PASS + EXIT:0 |
| slice-31 gas machines + infuser drain unchanged | **tested** | `e2e-slice33-energyslotgas.log` PASS + EXIT:0 |
| slice-30 smelter energy slot unchanged | **tested** | `e2e-slice33-energyslot.log` PASS + EXIT:0 |
| tablet charge/discharge commands unchanged, now incl. the washer | **tested** | `e2e-slice33-energytablet.log` PASS + EXIT:0; washer charging exercised in S1 of the energyfluid leg (`tablet charge` into container.0, parsed 5,000 a call to 40,000) |
| cable-tier, tiercrafting, circuits, infuser, factories legs on the 0.2.33 bytes | **tested** | all PASS + EXIT:0 (`e2e-slice33-cabletiers.log`, `e2e-slice33-tiercrafting.log`, `e2e-slice33-circuits.log`, `e2e-slice33-infuser.log`, `e2e-slice33-factories.log`) |
| energy-slot drain on the crystallizer, dissolution chamber, oxidizer, chemical infuser, separator and condensentrator | **not ported** | gated PRESENT at the pin (payload route, per-part surfaces above) but deferred by the brief's washer minimum; recorded deviation below and FINDINGS item 9 narrowed to exactly these six |

### The ladder (pin `11cd443`; forwarded first, scoped-local only after a logged forwarded failure)

| Step | Command | Result |
|---|---|---|
| runtime tests (RED) | `cargo test --offline` on the untouched functions | **11 errors**, EXIT:101 forwarded (`slice33-unit-red-forwarded.log`) |
| tests / lints / format | `cargo test --offline`, `cargo clippy --all-targets --offline -- -D warnings`, `cargo fmt --check` (forwarded, `BUILD_LOCAL` unset) | **207 passed** (was 205), clippy exit 0, fmt clean after re-wrapping my three support spots (`slice33-unit-forwarded.log`, `slice33-clippy-forwarded.log`, `slice33-fmt-forwarded.log`) |
| recipe tables / census | `tools/slice20-checks.sh` forwarded | green: all generators/carries, block tags, recipe types ok (`slice33-recipe-tables-forwarded.log`) |
| package, twice | `rm -f Cargo.lock && cargo horizon-mod build` (forwarded) | **382,436 B**, 606 entries, `cmp` identical twice (`slice33-build.log`, `slice33-build-second.log`) |
| registry check / fits | forwarded attempt failed (remote has no synced target, `slice33-check-forwarded.log`), then scoped-local `BUILD_LOCAL=1` with `HORIZON_SDK_BASE` at the delivered port-root package | exit 0 (`slice33-check.log`: `0.2.33`; `11cd443 made for`) |
| package gate | `python3 ports/tools/verify-sdk-package.py mekanism` | **1/1**, exit 0 (`slice33-verify-package.log`) |
| launcher build | forwarded attempt failed (remote cwd has no `launcher-game.sh`, `slice33-launcher-build-forwarded.log`), then scoped-local | `native-11cd443-44be9e5dcf81`, mekanism 0.2.33 (`slice33-launcher-build.log`) |
| energy-fluid leg | `tools/e2e-energyfluid.sh` (slot e2e step, `BUILD_LOCAL=1`; the forwarded attempt failed logged — remote path/no exported game, EXIT:127, `slice33-e2e-energyfluid-forwarded.log`) | **PASS + EXIT:0** (`e2e-slice33-energyfluid.log`) |
| energy-fluid counterfactual | `SELFTEST=energy-slot-fluid` on the same leg | **FAIL + EXIT:1** (`e2e-slice33-energyfluid-selftest.log`) |
| energyfactory / energyslotgas / smelter / tablet-command / cable-tier / bounded legs | `tools/e2e-energyfactory.sh`, `tools/e2e-energyslotgas.sh`, `tools/e2e-energyslot.sh`, `tools/e2e-energytablet.sh`, `tools/e2e-cabletiers.sh`, `tools/e2e-tiercrafting.sh`, `tools/e2e-circuits.sh`, `tools/e2e-infuser.sh`, `tools/e2e-factories.sh` (scoped-local slot e2e steps, per the slice-31/32 e2e-no-game precedent) | all **PASS + EXIT:0** on the 0.2.33 bytes |

Scoped-local steps this slice: `check`/`fits`, the launcher build and
the e2e legs (after the logged forwarded failures above); unit,
clippy, fmt, recipe tables and package builds forwarded with
`BUILD_LOCAL` unset. No screenshot was taken (legs are `--offscreen`
with parsed `ctl` replies), so no visual claim is made.

### Harness defects fixed (this port's own, not upstream)

- **The scoped-local check path** (attempt 1, `slice33-check.log`
  overwritten by the corrected run): `cargo horizon-mod check
  mekanism.hmod` from the campaign root found nothing (CHECK_EXIT:1);
  the corrected run names the delivered port-root package
  (`ports/mekanism/mekanism.hmod`), the slice-30/32 form. No port
  behaviour was involved.
- **Two mistyped leg invocations** (preserved as
  `e2e-slice33-energytablet-attempt1.log.stale` and
  `e2e-slice33-circuits-attempt1.log.stale`): `luncher-game.sh` for
  `launcher-game.sh` in my own shell line, so `GAME` never exported and
  the guard exited 1 before the game started. The corrected runs pass;
  the port's behaviour was never in doubt.
- **The stale Nov-21 log again:** `e2e-attempt-idle-timeout.log` (no
  EXIT line, sha256 `f60a195c...cc40b`, the same bytes slices 30-32
  rename-preserved) had reappeared in the evidence dir, failing the
  strict log gate. It is rename-preserved again as
  `.log.stale-noexit10`, bytes untouched.

### `## Upstream defects fixed`

None found in the artefact. The jar's slot semantics (needed-capped
top-up a tick before processing, 5,000 a call, washer energy slot last
at index 3) are upstream's own.

### Deviations this slice records

- **Gated drain, water and slurry included.** Upstream tops the buffer
  up every tick whether or not the machine can work; this port drains
  only when the operation could spend this tick — water at the
  recipe's amount, a rowed dirty slurry at the operation's amount
  (own tank, or a peeked neighbour the pull would draw from) and room
  for the clean slurry. The slice-30/31/32 precedent, extended to the
  fluid machine's own checks.
- **Port slot order.** Upstream's washer energy slot is index 3 after
  its fluid-fill, fluid-output and slurry-drain slots; this port drew
  none of those (the tanks are the interface), so its energy slot is
  `container.0`, appended after the port's drawn slots (slice 32's
  factory precedent).
- **Payload edit, single tablet.** As slices 30-32: only a count-1
  tablet drains.
- **The other six fluid machines unchanged.** The crystallizer,
  dissolution chamber, oxidizer, chemical infuser, separator and
  condensentrator draw no energy slot in this port yet; their pin
  surfaces are all PRESENT (gate above) and their drain is the next
  slices' work. FINDINGS item 9 is narrowed to exactly those six.

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices,rust-review,rust-port

### Changelog (0.2.33) — supersedes 0.2.32

> **0.2.33 — the Chemical Washer drains its energy slot on tick.**
> The washer gains the energy-battery slot (the one slot this port
> draws for it, after the undrawn fluid/slurry container slots) in its
> container, and its tick tops the buffer up from a tablet there before
> the neighbour pull and the operation spend — upstream's
> `TileEntityChemicalWasher` order, at most the buffer room and the
> tablet charge rate (5,000 FE) a tick, nothing from a full buffer or
> an empty tablet, and nothing unless water and a rowed dirty slurry
> could spend that tick. The `/mekanism tablet` commands resolve a
> washer's slot from the block at the position. Proven in game: a
> parsed 40,000 FE tablet in a washer with no cube or cable falls
> exactly 40,000 FE over one operation (200 ticks x 200 FE) for one
> unit of clean_iron (5 mB of water, one unit of dirty_iron from the
> neighbour tank), an empty tablet beside a second filled washer makes
> nothing, and SELFTEST=energy-slot-fluid fails as required. The
> factory, gas-machine, smelter, tablet-command, cable-tier and
> bounded legs pass on these bytes. Package: **606 entries, 382,436 B**,
> sha256 `9329bf54eba8fec8e8f9bd28e1d51968ea1c6106738c92800c2ab0b181e9e98d`;
> at pin `11cd443`; 207 tests, clippy `-D warnings` clean.

### `## Next slice`

**Family:** an energy slot (and its drain) for the Chemical
Crystallizer — the next of the narrowed FINDINGS item 9 remainder.
Its upstream container is `[ChemicalInventorySlot.fill inputSlot,
OutputInventorySlot outputSlot, EnergyInventorySlot energySlot]`
(index 2); this port draws the output slot at 0, so the energy slot
appends at 1 behind `CrystallizerPart`'s own can-work check (clean
slurry with a row in its tank at the operation's 200 units, output
slot room). **Why it fits the tier:** a machines-shaped slot on a Part
that already exists, extending the washer slice's pattern to the
washer's own consumer; the dissolution chamber, oxidizer, chemical
infuser, separator and condensentrator follow in the same gate.
**In-game assertion:** a tablet at a parsed charge in a Chemical
Crystallizer's energy slot, its tank holding a parsed 200 units of a
clean slurry and no cube or cable beside it: over one 80,000 FE
operation (200 ticks x 400 FE) the tablet falls by exactly what the
buffer lacked, one crystal lands in the output slot, an empty tablet
beside a refilled tank makes nothing, and a
`SELFTEST=energy-slot-crystal` flip must fail.

## Slice 34 — the Chemical Crystallizer drains its energy slot (0.2.34, 2026-12-13)

### The scope authority, quoted

Slice 33's *Next slice* above: an energy slot (and its drain) for the
Chemical Crystallizer, the next of the narrowed FINDINGS item 9
remainder, with its assertion quoted there (a tablet at a parsed
charge in a Chemical Crystallizer's energy slot, its tank holding a
parsed 200 units of a clean slurry and no cube or cable beside it:
over one 80,000 FE operation the tablet falls by exactly what the
buffer lacked, one crystal lands in the output slot, an empty tablet
beside a refilled tank makes nothing, and a
`SELFTEST=energy-slot-crystal` flip must fail).

### Gate first (jar + pin, logged before any code)

Jar (`slice34-gate-*.log`): `TileEntityChemicalCrystallizer` extends
`TileEntityProgressMachine` and declares its own
`BASE_TICKS_REQUIRED = 200` and `MAX_CHEMICAL = 10000`.
`getInitialInventory` order: `ChemicalInventorySlot.fill inputSlot`
(8,65) index 0, `OutputInventorySlot outputSlot` (129,57) index 1,
`EnergyInventorySlot.fillOrConvert energySlot` (152,5) index 2.
`onUpdateServer`: super, then `energySlot.fillContainerOrConvert()`,
then `inputSlot.fillTank()`, then the recipe cache. The fill is slice
30's rule: min(buffer needed, tablet 5,000 per call, held), once a
tick before that tick's spend; a full buffer preserves the tablet, an
empty one moves 0.

The 80,000 FE figure, re-derived rather than inherited:
`UsageConfig.chemicalCrystallizer` is **400L** and
`StorageConfig.chemicalCrystallizer` is **160,000L, 1** (javap on the
jar's config classes, `slice34-gate-jar-UsageConfig-c.log` /
`StorageConfig-c.log`). Upstream's operation is the crystallizer's
own `BASE_TICKS_REQUIRED` 200 x 400 FE/t = **80,000 FE**. The port's
`CRYSTALLIZER_OPERATION` is the same 200 ticks x 400 FE/t, the shape
slice 9 shipped and its sweeps prove per row in game. Port-versus-
upstream honesty: unlike the washer (CachedRecipe-based, no required
ticks on its class, so its 40,000 FE is the port's recorded shape),
the crystallizer class itself sets 200, so the port's 80,000 FE
coincides with upstream's own figure derived from its jar config and
its own constant. A 0 buffer with a rowed clean slurry at 200 units
in the tank, output room, and a tablet holding 80,000 falls exactly
80,000 over one operation.

Pin `11cd443`, crystallizer part: tablet `ITEM_ENERGY` register/read
**PRESENT** (slice 29); the tick payload's own slot stack component
read/write **PRESENT** (`CrystallizerPart` already writes its output
through `event.entity.items`; `ItemStack::components`/
`set_components` public at the pin — the slice-30/31/32/33 payload
route); the buffer through the saved `energy` int **PRESENT**
(`CRYSTALLIZER_CAPACITY` 160,000); its own tank **PRESENT**
(`read_tank`, predicate `crystallizing::accepts`); a read-only
neighbour chemical peek **PRESENT** (`neighbour_chemical_present`,
the `crystallizer_draw` pull route read-only); container declaration
**PRESENT** today with one slot — appending the energy slot at 1 is
one change in this port, no new pin symbol, and `/mekanism tablet`
resolution needs the crystallizer branch in `energy_slot_at`. The
own-slot capability during its own tick stays ABSENT as a route
(slice 30) — the payload route landed instead. No
`blocked(<symbol>)`.

Port-layout note: this port draws the crystallizer's output slot at
`container.0` (slice 9), so following slices 32–33 (keep the port's
drawn indices, append the energy slot after them) its energy slot is
`container.1`. Upstream's index 2 is the deviation: its preceding
chemical-fill slot is a container convenience over the same tank.

### What the slice ships

- `runtime::crystallizing_can_work` (+1 test; TDD red first,
  `slice34-unit-red-forwarded.log`: 10 errors, EXIT:101 forwarded):
  the pre-energy checks of `process_crystal_tick` — own tank holds a
  rowed clean slurry at the operation's 200 units, output slot has
  room for its crystal.
- `support::drain_energy_slot_at` called in
  `CrystallizerPart::block_entity_tick` before `crystallizer_draw` /
  `process_crystal_tick`, at `CRYSTALLIZER_ENERGY_SLOT`, gated on
  `crystallizing_can_work` or `crystallizer_neighbour_can_work` (the
  same checks with a peeked neighbour slurry the draw would pull); a
  drained or resized tick is never `Unchanged`. The payload resizes
  to two slots.
- `crystallizer_container` declares the energy slot after the output
  (declared input, slice 29's rule; every face reaches both slots),
  and `/mekanism tablet read|charge|discharge` resolve a
  crystallizer's slot from the block at the position.
- This narrows FINDINGS item 9's fluid remainder to five: the
  dissolution chamber, oxidizer, chemical infuser, separator and
  condensentrator remain.

### Coverage — every family this slice ships

| family | status | proof |
|---|---|---|
| tablet in a Chemical Crystallizer energy slot (container.1) at a parsed 80,000 FE, own tank holding a parsed rowed 200 units of clean_iron, no cube/cable: falls exactly 80,000 over one operation, one crystal_iron out | **tested** | `energy_tablet holds 80000/1000000 FE` before (charging cube removed, read back `minecraft:air`), `inserted 200 mekanism:clean_iron into mekanism:chemical_crystallizer (200/10000)`, then `0/160000 FE, progress 0/200, input empty x0, output mekanism:crystal_iron x1`, tablet `0/1000000 FE`, saved `amount` 0 and `energy` 0, own tank `holds nothing 0/10000` (`e2e-slice34-energycrystal.log` S2) |
| empty tablet beside a second filled crystallizer makes nothing | **tested** | `0/160000 FE, progress 0/200, input mekanism:clean_iron x200, output empty x0`, saved `amount` 200 and `energy` 0, tablet 0, own tank `holds mekanism:clean_iron 200/10000` parsed (same leg, S3) |
| the counterfactual can fail | **tested** | `SELFTEST=energy-slot-crystal` expects the empty tablet to crystallize -> FAIL + EXIT:1 (`e2e-slice34-energycrystal-selftest.log`) |
| slice-33 washer unchanged on these bytes | **tested** | `e2e-slice34-energyfluid.log` PASS + EXIT:0 |
| slice-32 factories unchanged | **tested** | `e2e-slice34-energyfactory.log` PASS + EXIT:0 |
| slice-31 gas machines + infuser drain unchanged | **tested** | `e2e-slice34-energyslotgas.log` PASS + EXIT:0 |
| slice-30 smelter energy slot unchanged | **tested** | `e2e-slice34-energyslot.log` PASS + EXIT:0 |
| tablet charge/discharge commands unchanged, now incl. the crystallizer | **tested** | `e2e-slice34-energytablet.log` PASS + EXIT:0; crystallizer charging exercised in S1 of the energycrystal leg (`tablet charge` into container.1, parsed 5,000 a call to 80,000) |
| cable-tier, tiercrafting, circuits, infuser, factories legs on the 0.2.34 bytes | **tested** | all PASS + EXIT:0 (`e2e-slice34-cabletiers.log`, `e2e-slice34-tiercrafting.log`, `e2e-slice34-circuits.log`, `e2e-slice34-infuser.log`, `e2e-slice34-factories.log`) |
| energy-slot drain on the dissolution chamber, oxidizer, chemical infuser, separator and condensentrator | **not ported** | gated PRESENT at the pin in slice 33 (payload route, per-part surfaces there) but deferred by this brief's crystallizer minimum; recorded deviation below and FINDINGS item 9 narrowed to exactly these five |

### The ladder (pin `11cd443`; forwarded first, scoped-local only after a logged forwarded failure)

| Step | Command | Result |
|---|---|---|
| runtime tests (RED) | `cargo test --offline` on the untouched functions | **10 errors**, EXIT:101 forwarded (`slice34-unit-red-forwarded.log`) |
| tests / lints / format | `cargo test --offline`, `cargo clippy --all-targets --offline -- -D warnings`, `cargo fmt --check` (forwarded, `BUILD_LOCAL` unset) | **209 passed** (was 207), clippy exit 0, fmt clean after re-wrapping my two support spots (`slice34-unit-forwarded.log`, `slice34-clippy-forwarded.log`, `slice34-fmt-forwarded.log`) |
| recipe tables / census | `tools/slice20-checks.sh` forwarded (step `probe`) | green: all generators/carries, block tags, recipe types ok (`slice34-recipe-tables-forwarded.log`) |
| package, twice | `rm -f Cargo.lock && cargo horizon-mod build` (forwarded) | **383,528 B**, 606 entries, `cmp` identical twice (`slice34-build.log`, `slice34-build-second.log`) |
| registry check | forwarded (step `check`) | exit 0 (`slice34-check.log`: `0.2.34`, format pin `11cd4438f756aa5ed1fb90802dfde0cf7a9e38be`) |
| fits, the pin | forwarded fits-at-pin failed (remote: no SDK release for a build starting 11cd443, FITS_EXIT:2, `slice34-fits.log` attempt overwritten by the scoped-local run), then scoped-local `BUILD_LOCAL=1` with `HORIZON_SDK_BASE` at the channel | `11cd443 made for`, FITS_EXIT:0 (`slice34-fits.log`) |
| package gate | `python3 ports/tools/verify-sdk-package.py mekanism` | **1/1**, exit 0 (`slice34-verify-package.log`) |
| launcher build | forwarded attempt failed (remote cwd has no `launcher-game.sh`, EXIT:127, `slice34-launcher-build-forwarded.log`), then scoped-local | `native-11cd443-d6c765e83cd9`, mekanism 0.2.34 (`slice34-launcher-build.log`) |
| energy-crystal leg | `tools/e2e-energycrystal.sh` (slot e2e step; forwarded attempt failed logged — EXIT:127 remote path, `slice34-e2e-energycrystal-forwarded.log`, then scoped-local `BUILD_LOCAL=1`) | **PASS + EXIT:0** (`e2e-slice34-energycrystal.log`) |
| energy-crystal counterfactual | `SELFTEST=energy-slot-crystal` on the same leg (scoped-local, same forwarded e2e failure) | **FAIL + EXIT:1** (`e2e-slice34-energycrystal-selftest.log`) |
| energyfluid / energyfactory / energyslotgas / smelter / tablet-command / cable-tier / bounded legs | `tools/e2e-energyfluid.sh`, `tools/e2e-energyfactory.sh`, `tools/e2e-energyslotgas.sh`, `tools/e2e-energyslot.sh`, `tools/e2e-energytablet.sh`, `tools/e2e-cabletiers.sh`, `tools/e2e-tiercrafting.sh`, `tools/e2e-circuits.sh`, `tools/e2e-infuser.sh`, `tools/e2e-factories.sh` (scoped-local slot e2e steps, per the slices 30–33 e2e precedent) | all **PASS + EXIT:0** on the 0.2.34 bytes (`e2e-slice34-*.log`) |

Scoped-local steps this slice: `fits` at the pin, the launcher build
and the e2e legs (after the logged forwarded failures above); unit,
clippy, fmt, recipe tables, package builds and the registry check
forwarded with `BUILD_LOCAL` unset. No screenshot was taken (legs are
`--offscreen` with parsed `ctl` replies), so no visual claim is made.

### Harness defects fixed (this port's own, not upstream)

- **The recipe-tables step name** (first attempt, log overwritten by
  the corrected forwarded run): step `run` is not forwarded and ran
  from the campaign root (`bash: tools/slice20-checks.sh: No such
  file or directory`, EXIT:127). The corrected run uses the forwarded
  step `probe` with the port-relative path and is green. No port
  behaviour was involved.
- **The fits-at-pin forwarded failure** is a remote SDK-index gap
  (no SDK release for a build starting 11cd443 remotely), logged
  above; the scoped-local fits at the pin is the proof, as in slices
  30–33 for their forwarded failures.
- **The stale Nov-21 log again:** `e2e-attempt-idle-timeout.log` (no
  EXIT line, sha256 `f60a195c...cc40b`, the same bytes slices 30–33
  rename-preserved) had reappeared in the evidence dir, failing the
  strict log gate. It is rename-preserved again as
  `.log.stale-noexit11`, bytes untouched.

### `## Upstream defects fixed`

None found in the artefact. The jar's slot semantics (needed-capped
top-up a tick before processing, 5,000 a call, crystallizer energy
slot last at index 2 after its chemical-fill and output slots) and
its own 200-tick operation at 400 FE/t are upstream's own.

### Deviations this slice records

- **Gated drain, slurry and output room included.** Upstream tops
  the buffer up every tick whether or not the machine can work; this
  port drains only when the operation could spend this tick — a
  rowed clean slurry at the operation's 200 units (own tank, or a
  peeked neighbour the pull would draw from) and room for the
  crystal. The slice-30/31/32/33 precedent, extended to the
  crystallizer's own checks.
- **Port slot order.** Upstream's crystallizer energy slot is index
  2 after its chemical-fill and output slots; this port never drew
  the chemical-fill slot (its tank is the interface), so its energy
  slot appends at `container.1` after the drawn output slot (slices
  32–33 precedent).
- **Payload edit, single tablet.** As slices 30–33: only a count-1
  tablet drains.
- **The other five fluid machines unchanged.** The dissolution
  chamber, oxidizer, chemical infuser, separator and
  condensentrator draw no energy slot in this port yet; their pin
  surfaces were gated PRESENT in slice 33 (payload route) and their
  drain is the next slices' work. FINDINGS item 9 is narrowed to
  exactly those five.

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices,rust-review,rust-port

### Changelog (0.2.34) — supersedes 0.2.33

> **0.2.34 — the Chemical Crystallizer drains its energy slot on tick.**
> The crystallizer gains the energy-battery slot appended after its
> output slot in its container, and its tick tops the buffer up from
> a tablet there before the neighbour pull and the operation spend —
> upstream's `TileEntityChemicalCrystallizer` order, at most the
> buffer room and the tablet charge rate (5,000 FE) a tick, nothing
> from a full buffer or an empty tablet, and nothing unless a rowed
> clean slurry at 200 units and output room could spend that tick.
> The `/mekanism tablet` commands resolve a crystallizer's slot from
> the block at the position. Proven in game: a parsed 80,000 FE
> tablet in a crystallizer with no cube or cable falls exactly
> 80,000 FE over one operation (200 ticks x 400 FE, the jar's own
> BASE_TICKS_REQUIRED and usage) for one crystal_iron (200 units of
> clean_iron spent at the finish), an empty tablet beside a second
> filled crystallizer makes nothing, and
> SELFTEST=energy-slot-crystal fails as required. Package: **606
> entries, 383,528 B**, sha256
> `fe32e5f37952541292feb17cd69bdaa81579ba3d8bd211c4fb57c79be8b63a5a`;
> at pin `11cd443`; 209 tests, clippy `-D warnings` clean.

### `## Next slice`

**Family:** an energy slot (and its drain) for the Chemical
Dissolution Chamber — the next of the narrowed FINDINGS item 9
remainder (five machines). Upstream its container is
`[ChemicalInventorySlot.fillOrConvert gasInputSlot,
InputInventorySlot inputSlot, ChemicalInventorySlot.drain
outputSlot, EnergyInventorySlot energySlot]` (index 3, slice-33
gate); this port draws the ore input slot at 0, so the energy slot
appends at 1 behind `DissolutionPart`'s own can-work check (a rowed
ore, its sulfuric-acid tank holding what one operation spends,
output tank room), with the operation FE re-derived from the jar at
the gate. **Why it fits the tier:** a machines-shaped slot on a Part
that already exists, extending the washer and crystallizer slices to
the slurry chain's other head; the oxidizer, chemical infuser,
separator and condensentrator follow in the same gate.
**In-game assertion:** a tablet at a parsed charge in a Chemical
Dissolution Chamber's energy slot, an ore in its input slot and its
acid tank filled parsed, no cube or cable beside it: over one
operation the tablet falls by exactly what the buffer lacked, the
dirty slurry lands in its output tank parsed, an empty tablet beside
a refilled chamber makes nothing, and a
`SELFTEST=energy-slot-dissolution` flip must fail.

## Slice 35 — the Chemical Dissolution Chamber drains its energy slot (0.2.35, 2026-12-14)

### The scope authority, quoted

Slice 34's *Next slice* above: an energy slot (and its drain) for the
Chemical Dissolution Chamber, the next of the narrowed FINDINGS item 9
remainder (five machines), with its assertion quoted there (a tablet at
a parsed charge in a Chemical Dissolution Chamber's energy slot, an ore
in its input slot and its acid tank filled parsed, no cube or cable
beside it: over one operation the tablet falls by exactly what the
buffer lacked, the dirty slurry lands in its output tank parsed, an
empty tablet beside a refilled chamber makes nothing, and a
`SELFTEST=energy-slot-dissolution` flip must fail).

### Gate first (jar + pin, logged before any code)

Jar (`slice35-gate-*.log`): `TileEntityChemicalDissolutionChamber`
extends `TileEntityProgressMachine` and declares its own
`BASE_TICKS_REQUIRED = 100` and `MAX_CHEMICAL = 10000`.
`getInitialInventory` order: `ChemicalInventorySlot.fillOrConvert
gasInputSlot` (8,65) index 0, `InputInventorySlot inputSlot` (28,36)
index 1, `ChemicalInventorySlot.drain outputSlot` (152,55) index 2,
`EnergyInventorySlot.fillOrConvert energySlot` (152,14) index 3.
`onUpdateServer`: super, then `energySlot.fillContainerOrConvert()`,
then `gasInputSlot.fillTankOrConvert()`, then
`outputSlot.drainTank()`, then the recipe cache monitor. The fill is
slice 30's rule: min(buffer needed, tablet 5,000 per call, held), once
a tick before that tick's spend; a full buffer preserves the tablet, an
empty one moves 0.

The 40,000 FE figure, re-derived rather than inherited:
`UsageConfig.chemicalDissolutionChamber` is **400L** and
`StorageConfig.chemicalDissolutionChamber` is **160,000L, 1** (javap on
the jar's config classes, `slice35-gate-jar-UsageConfig-c.log` /
`StorageConfig-c.log`). Upstream's operation is the chamber's own
`BASE_TICKS_REQUIRED` 100 x 400 FE/t = **40,000 FE**. The port's
`DISSOLUTION_OPERATION` is the same 100 ticks x 400 FE/t, the shape
slice 15 shipped and its dissolution sweep proves per row in game. So
the port figure and upstream's own derived figure coincide, and a 0
buffer with a rowed ore, its acid tank holding one operation's acid
spend and output room, and a tablet holding 40,000 falls exactly 40,000
over one operation. Acid-shape honesty: unlike the washer and
crystallizer (their chemical is spent at the finish), every dissolution
row is `per_tick_usage: true` — the acid is spent a tick at a time
(1 unit for an ore row, 2 for a raw block). The can-work acid check is
therefore `acid_per_tick` x ticks *remaining*: at progress 0 that is
one whole operation's spend (100 units for an ore), and it then holds
in lockstep as acid and progress advance together, instead of going
false one tick in when the tank drops below a full operation's worth.

Pin `11cd443`, dissolution part: tablet `ITEM_ENERGY` register/read
**PRESENT** (slice 29); the tick payload's own slot stack component
read/write **PRESENT** (`DissolutionPart` already reads/writes its ore
through `event.entity.items`; `drain_energy_slot_at` is the
slice-32/33/34 helper); the buffer through the saved `energy` int
**PRESENT** (`DISSOLUTION_CAPACITY` 160,000); its own two tanks
**PRESENT** (`read_prefixed_tank` acid/output, the acid fill through
`DissolutionTanks` index 0); a read-only neighbour chemical peek
**PRESENT** (`neighbour_chemical_present`, the `dissolution_draw`
pull route read-only); container declaration **PRESENT** today with one
slot — appending the energy slot at 1 is one change in this port, no
new pin symbol, and `/mekanism tablet` resolution needs the dissolution
branch in `energy_slot_at`. The own-slot capability during its own tick
stays ABSENT as a route (slice 30) — the payload route landed instead.
No `blocked(<symbol>)`.

Port-layout note: this port draws the dissolution ore slot at
`container.0` (slice 15), so following slices 32–34 (keep the port's
drawn indices, append the energy slot after them) its energy slot is
`container.1`. Upstream's index 3 is the deviation: its preceding
gas-fill and drain slots are container conveniences over the same two
tanks.

### What the slice ships

- `runtime::dissolving_can_work` (+1 test; TDD red first,
  `slice35-unit-red-forwarded.log`: 1 error, EXIT:101 forwarded): the
  pre-energy checks of `process_dissolve_tick` with the acid check
  strengthened to the remaining ticks' spend — a rowed ore at the
  recipe's item count, sulfuric acid in its own tank at
  `acid_per_tick` x ticks remaining, output tank room for the whole
  batch.
- `support::drain_energy_slot_at` called in
  `DissolutionPart::block_entity_tick` before `dissolution_draw` /
  `process_dissolve_tick`, at `DISSOLUTION_ENERGY_SLOT`, gated on
  `dissolving_can_work` or `dissolution_neighbour_can_work` (the same
  checks with a peeked neighbour's sulfuric acid the draw would pull); a
  drained or resized tick is never `Unchanged`. The payload resizes to
  two slots.
- `dissolution_container` declares the energy slot after the ore slot
  (declared input, slice 29's rule; every face reaches both slots), and
  `/mekanism tablet read|charge|discharge` resolve a dissolution
  chamber's slot from the block at the position.
- This narrows FINDINGS item 9's fluid remainder to four: the oxidizer,
  chemical infuser, separator and condensentrator remain.

### Coverage — every family this slice ships

| family | status | proof |
|---|---|---|
| tablet in a Chemical Dissolution Chamber energy slot (container.1) at a parsed 40,000 FE, ore in container.0, acid tank filled parsed 1,000, no cube/cable: falls exactly 40,000 over one operation, dirty_iron out parsed in the output tank | **tested** | `energy_tablet holds 40000/1000000 FE` before (charging cube removed, read back `minecraft:air`), `inserted 1000 mekanism:sulfuric_acid into mekanism:chemical_dissolution_chamber (1000/10000)`, mid-operation `progress 6/100, acid mekanism:sulfuric_acid 994/10000`, then `0/160000 FE, progress 0/100, input empty x0, acid mekanism:sulfuric_acid 900/10000, output mekanism:dirty_iron 1000/10000`, tablet `0/1000000 FE`, saved `acid_amount` 900, `output_amount` 1000 and `energy` 0, acid tank `holds mekanism:sulfuric_acid 900/10000` parsed (`e2e-slice35-energydissolution.log` S2) |
| empty tablet beside a second filled chamber makes nothing | **tested** | `0/160000 FE, progress 0/100, input minecraft:iron_ore x1, acid mekanism:sulfuric_acid 1000/10000, output empty 0/10000`, saved `acid_amount` 1000, `output_amount` 0 and `energy` 0, tablet 0, acid tank `holds mekanism:sulfuric_acid 1000/10000` parsed, ore untouched in its slot (same leg, S3) |
| the counterfactual can fail | **tested** | `SELFTEST=energy-slot-dissolution` expects the empty tablet to dissolve -> FAIL + EXIT:1 (`e2e-slice35-energydissolution-selftest.log`) |
| slice-34 crystallizer unchanged on these bytes | **tested** | `e2e-slice35-energycrystal.log` PASS + EXIT:0 |
| slice-33 washer unchanged | **tested** | `e2e-slice35-energyfluid.log` PASS + EXIT:0 |
| slice-32 factories unchanged | **tested** | `e2e-slice35-energyfactory.log` PASS + EXIT:0 |
| slice-31 gas machines + infuser drain unchanged | **tested** | `e2e-slice35-energyslotgas.log` PASS + EXIT:0 |
| slice-30 smelter energy slot unchanged | **tested** | `e2e-slice35-energyslot.log` PASS + EXIT:0 |
| tablet charge/discharge commands unchanged, now incl. the dissolution chamber | **tested** | `e2e-slice35-energytablet.log` PASS + EXIT:0; dissolution charging exercised in S1 of the energydissolution leg (`tablet charge` into container.1, parsed 5,000 a call to 40,000) |
| energy-slot drain on the oxidizer, chemical infuser, separator and condensentrator | **not ported** | gated PRESENT at the pin in slice 33 (payload route, per-part surfaces there) but deferred by this brief's dissolution minimum; recorded deviation below and FINDINGS item 9 narrowed to exactly these four |

### The ladder (pin `11cd443`; forwarded first, scoped-local only after a logged forwarded failure)

| Step | Command | Result |
|---|---|---|
| runtime tests (RED) | `cargo test --offline dissolution_tests` on the untouched functions | **1 error** (`cannot find function dissolving_can_work`), EXIT:101 forwarded (`slice35-unit-red-forwarded.log`) |
| tests / lints / format | `cargo test --offline`, `cargo clippy --all-targets --offline -- -D warnings`, `cargo fmt --check` (forwarded, `BUILD_LOCAL` unset) | **210 passed** (was 209), clippy exit 0, fmt clean after hand-applying the three wraps its diff named (`slice35-unit-forwarded.log`, `slice35-clippy-forwarded.log`, `slice35-fmt-forwarded.log`) |
| recipe tables / census | `tools/slice20-checks.sh` forwarded (step `probe`) | green: all generators/carries, block tags, recipe types ok (`slice35-recipe-tables-forwarded.log`) |
| package, twice | `rm -f Cargo.lock && cargo horizon-mod build` (forwarded) | **384,932 B**, 606 entries, byte-identical twice (`slice35-build.log`, `slice35-build-second.log`, `slice35-reproducible.txt`: CMP_IDENTICAL); the forwarded artifact was copied to the delivered port-root `mekanism.hmod` |
| registry check | forwarded (step `check`) | exit 0 (`slice35-check.log`: `0.2.35`, format pin `11cd4438f756aa5ed1fb90802dfde0cf7a9e38be`) |
| fits, the pin | forwarded (step `check`, `--build 11cd4438…`) | `11cd443 made for`, FITS_EXIT:0 (`slice35-fits.log`); the nightly fits attempt is `slice35-fits-forwarded.log` (`f1bb66f fits`) |
| package gate | `python3 ports/tools/verify-sdk-package.py mekanism` | **1/1**, exit 0, runtime byte-identical (`slice35-verify-package.log`) |
| launcher build | forwarded attempt failed (remote cwd has no `launcher-game.sh`, EXIT:127, `slice35-launcher-build-forwarded.log`), then scoped-local | `native-11cd443-8b68582ee46a`, mekanism 0.2.35 (`slice35-launcher-build.log`) |
| energy-dissolution leg | `tools/e2e-energydissolution.sh` (slot e2e step; forwarded attempt failed logged — EXIT:127 remote path, `slice35-e2e-energydissolution-forwarded.log`, then scoped-local `BUILD_LOCAL=1`) | **PASS + EXIT:0** (`e2e-slice35-energydissolution.log`) |
| energy-dissolution counterfactual | `SELFTEST=energy-slot-dissolution` on the same leg (forwarded attempt EXIT:127, `slice35-e2e-energydissolution-selftest-forwarded.log`, then scoped-local) | **FAIL + EXIT:1** (`e2e-slice35-energydissolution-selftest.log`) |
| crystallizer / washer / factory / gas / smelter / tablet bounded legs | `tools/e2e-energycrystal.sh`, `tools/e2e-energyfluid.sh`, `tools/e2e-energyfactory.sh`, `tools/e2e-energyslotgas.sh`, `tools/e2e-energyslot.sh`, `tools/e2e-energytablet.sh` (scoped-local slot e2e steps, per the slices 30–34 e2e precedent after the logged forwarded e2e failures above) | all **PASS + EXIT:0** on the 0.2.35 bytes (`e2e-slice35-*.log`, mirrored in `ports/_shared/evidence/mekanism-e2e/`) |

Scoped-local steps this slice: the launcher build and the e2e legs
(after the logged forwarded failures above); unit, clippy, fmt,
recipe tables, package builds, the registry check and fits forwarded
with `BUILD_LOCAL` unset. No screenshot was taken (legs are
`--offscreen` with parsed `ctl` replies), so no visual claim is made.

### Harness defects fixed (this port's own, not upstream)

- **The remote fmt does not sync back** (the slices 30–34 pattern):
  the forwarded `cargo fmt` rewrote the remote copy only, so the three
  wraps its `--check` diff named (the `want` product, the two
  `room_in_tank` calls and the import block's re-sort around
  `SULFURIC_ACID`) were applied by hand locally and the forwarded
  `--check` then passed clean.
- **The stale Nov-21 log again:** `e2e-attempt-idle-timeout.log` (no
  EXIT line, sha256 `f60a195c…cc40b`, the same bytes slices 30–34
  rename-preserved) had reappeared in the evidence dir, failing the
  strict log gate. It is rename-preserved again as
  `.log.stale-noexit12`, bytes untouched.

### `## Upstream defects fixed`

None found in the artefact. The jar's slot semantics (needed-capped
top-up a tick before processing, 5,000 a call, dissolution energy slot
last at index 3 after its gas-fill, input and drain slots, acid spent
per tick) and its own 100-tick operation at 400 FE/t are upstream's own.

### Deviations this slice records

- **Gated drain, remaining-ticks acid.** Upstream tops the buffer up
  every tick whether or not the machine can work; this port drains
  only when the operation could spend this tick — a rowed ore at the
  recipe's count, sulfuric acid for the ticks the operation has left
  (one whole operation's spend at progress 0; the lockstep form is
  this per-tick-acid machine's version of the washer/crystallizer
  operation-amount check, whose chemical is spent at the finish), and
  room for the whole dirty-slurry batch. The slice-30/31/32/33/34
  precedent, extended to the dissolution chamber's own checks.
- **Port slot order.** Upstream's dissolution energy slot is index 3
  after its gas-fill, input and drain slots; this port never drew the
  gas-fill or drain slots (the two tanks are the interface), so its
  energy slot appends at `container.1` after the drawn ore slot
  (slices 32–34 precedent).
- **Payload edit, single tablet.** As slices 30–34: only a count-1
  tablet drains.
- **The other four fluid machines unchanged.** The oxidizer, chemical
  infuser, separator and condensentrator draw no energy slot in this
  port yet; their pin surfaces were gated PRESENT in slice 33 (payload
  route) and their drain is the next slices' work. FINDINGS item 9 is
  narrowed to exactly those four.

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices,rust-review,rust-port

### Changelog (0.2.35) — supersedes 0.2.34

> **0.2.35 — the Chemical Dissolution Chamber drains its energy slot on tick.**
> The dissolution chamber gains the energy-battery slot appended after
> its ore slot in its container, and its tick tops the buffer up from
> a tablet there before the neighbour pull and the operation spend —
> upstream's `TileEntityChemicalDissolutionChamber` order, at most the
> buffer room and the tablet charge rate (5,000 FE) a tick, nothing
> from a full buffer or an empty tablet, and nothing unless a rowed
> ore, its acid tank holding the remaining ticks' acid spend and the
> output room could spend that tick. The `/mekanism tablet` commands
> resolve a dissolution chamber's slot from the block at the position.
> Proven in game: a parsed 40,000 FE tablet in a dissolution chamber
> with no cube or cable falls exactly 40,000 FE over one operation
> (100 ticks x 400 FE, the jar's own BASE_TICKS_REQUIRED and usage)
> for 1,000 units of dirty_iron in the output tank (100 units of
> sulfuric acid spent a tick at a time), an empty tablet beside a
> second filled chamber makes nothing, and
> SELFTEST=energy-slot-dissolution fails as required. Package: **606
> entries, 384,932 B**, sha256
> `2512c3b23403f88447d60a79d8d1417bac44748861822788b1831420c711f84c`;
> at pin `11cd443`; 210 tests, clippy `-D warnings` clean.

### `## Next slice`

**Family:** an energy slot (and its drain) for the Chemical Oxidizer
— the next of the narrowed FINDINGS item 9 remainder (four machines).
Upstream its energy slot is index 2 (slice-33 gate); this port draws
the sulfur input slot at 0, so the
energy slot appends at 1 behind `OxidizerPart`'s own can-work check (a
rowed sulfur dust, its gas output tank holding room for the
operation's SO2), with the operation FE re-derived from the jar at the
gate. **Why it fits the tier:** a machines-shaped slot on a Part that
already exists, extending the washer/crystallizer/dissolution slices
along the acid chain; the chemical infuser, separator and
condensentrator follow in the same gate. **In-game assertion:** a
tablet at a parsed charge in a Chemical Oxidizer's energy slot, sulfur
dust in its input slot and no cube or cable beside it: over one
operation the tablet falls by exactly what the buffer lacked, the SO2
lands in its output tank parsed, an empty tablet beside a refilled
oxidizer makes nothing, and a `SELFTEST=energy-slot-oxidizer` flip
must fail.

## Slice 36 — the Chemical Oxidizer drains its energy slot (0.2.36, 2026-12-14)

### The scope authority, quoted

Slice 35's *Next slice* above: an energy slot (and its drain) for the
Chemical Oxidizer, the next of the narrowed FINDINGS item 9 remainder
(four machines), with its assertion quoted there (a tablet at a parsed
charge in a Chemical Oxidizer's energy slot, sulfur dust in its input
slot and no cube or cable beside it: over one operation the tablet
falls by exactly what the buffer lacked, the SO2 lands in its output
tank parsed, an empty tablet beside a refilled oxidizer makes nothing,
and a `SELFTEST=energy-slot-oxidizer` flip must fail).

Adoption note (finish-only respawn after a provider-outage death): the
gate, TDD red/green, package builds and most bounded legs below are the
predecessor's work, adopted after re-verifying them from the logs and
tree on disk; only the tablet bounded leg (EXIT:126 in the
predecessor's last log), this notes section, the FINDINGS narrowing
and the fresh gates were redone here. The delivered package bytes are
unchanged by this section (notes.md and FINDINGS.md are not packed).

### Gate first (jar + pin, logged before any code)

Jar (`slice36-gate-*.log`, verdict `slice36-gate-verdict.log`):
`TileEntityChemicalOxidizer` extends
`TileEntityProgressMachine<ItemStackToChemicalRecipe>`; its constructor
passes `BASE_TICKS_REQUIRED` 100. `MAX_GAS` is 10,000 and its initial
chemical tank is output-only (`BasicChemicalTank.output(10000)`), the
port's own SO2 tank. `getInitialInventory` order:
`InputInventorySlot.at` (26,36) input slot index 0,
`ChemicalInventorySlot.drain(gasTank)` (152,55) output slot index 1,
`EnergyInventorySlot.fillOrConvert` (152,14) energy slot index 2.
`onUpdateServer`: super, then `energySlot.fillContainerOrConvert()`,
then `outputSlot.drainTank()`, then the recipe cache monitor. The fill
is slice 30's rule: min(buffer needed, tablet 5,000 per call, held),
once a tick before that tick's spend.

The 20,000 FE figure, re-derived rather than inherited:
`UsageConfig.chemicalOxidizer` is **200L** and
`StorageConfig.chemicalOxidizer` is **80,000L, 1** (javap on the jar's
config classes, `slice36-gate-jar-UsageConfig-c.log` /
`StorageConfig-c.log`). Upstream's operation is the oxidizer's own
`BASE_TICKS_REQUIRED` 100 x 200 FE/t = **20,000 FE**. The port's
`OXIDIZER_OPERATION` is the same 100 ticks x 200 FE/t, buffer 80,000.
Gas-shape honesty (the gate's deciding question): unlike dissolution's
per-tick acid, oxidizing is **not** per-tick usage. The jar's
`oxidizing/sulfur_dioxide.json` row (1 sulfur dust -> 100
`mekanism:sulfur_dioxide`) carries no `per_tick_usage`, its cache is the
plain `OneInputCachedRecipe.itemToChemical`, and its finish consumes
the item and makes the gas only at completion. The can-work check is
therefore constant across the operation: a rowed sulfur dust at the
recipe's count and room for the whole 100-unit batch in the output
tank, at any progress — the washer/crystallizer finish shape, with no
remaining-ticks lockstep to track.

Pin `11cd443`, oxidizer part: tablet `ITEM_ENERGY` register/read
**PRESENT** (slice 29); the tick payload's own slot stack component
read/write **PRESENT** (`OxidizerPart` reads its sulfur slot through
`event.entity.items`; `drain_energy_slot_at` is the slices 30–35
helper); the buffer through the saved `energy` int **PRESENT**
(`OXIDIZER_CAPACITY` 80,000); its own output gas tank **PRESENT**
(`read_tank`/`write_tank`, `OXIDIZER_TANK` 10,000); neighbour chemical
push **PRESENT** (`push_chemical` after the finish) with no neighbour
peek needed, because the oxidizer pulls no input chemical; container
declaration **PRESENT** today with one slot — appending the energy
slot at 1 is one change in this port, no new pin symbol, and
`/mekanism tablet` resolution needs the oxidizer branch in
`energy_slot_at`. The own-slot capability during its own tick stays
ABSENT as a route (slice 30) — the payload route landed instead. No
`blocked(<symbol>)`. GATE GREEN.

Port-layout note: this port draws the sulfur slot at `container.0`, so
following slices 32–35 (keep the port's drawn indices, append the
energy slot after them) its energy slot is `container.1`. Upstream's
index 2 is the deviation: its preceding drain slot is a container
convenience over the same output tank.

### What the slice ships

- `runtime::oxidizing_can_work` (+1 test; TDD red first,
  `slice36-unit-red-forwarded.log`: 1 error,
  `cannot find function oxidizing_can_work`, EXIT:101 forwarded): a
  rowed sulfur dust at the recipe's count and room for the whole
  100-unit SO2 batch in the gas tank — the pre-energy checks of
  `process_oxidize_tick` at any progress.
- `support::drain_energy_slot_at` called in
  `OxidizerPart::block_entity_tick` before `process_oxidize_tick`, at
  `OXIDIZER_ENERGY_SLOT`, gated on `oxidizing_can_work`; a drained or
  resized tick is never `Unchanged`. The payload resizes to two slots.
  There is no neighbour half to the gate: the oxidizer pulls no input
  chemical, unlike dissolution's peeked acid.
- `oxidizer_container` declares the energy slot after the sulfur slot
  (declared input, slice 29's rule; every face reaches both slots), and
  `/mekanism tablet read|charge|discharge` resolve an oxidizer's slot
  from the block at the position.
- This narrows FINDINGS item 9's fluid remainder to three: the chemical
  infuser, separator and condensentrator remain.

### Coverage — every family this slice ships

| family | status | proof |
|---|---|---|
| tablet in a Chemical Oxidizer energy slot (container.1) at a parsed 20,000 FE, sulfur in container.0, no cube/cable: falls exactly 20,000 over one operation, SO2 out parsed in the gas tank | **tested** | `energy_tablet holds 20000/1000000 FE` before (charging cube removed, read back `minecraft:air`), mid-operation `19200/80000 FE, progress 4/100, input mekanism:dust_sulfur x1, output empty 0/10000`, then `0/80000 FE, progress 0/100, input empty x0, output mekanism:sulfur_dioxide 100/10000`, tablet `0/1000000 FE`, saved `amount` 100 and `energy` 0, chemical `holds mekanism:sulfur_dioxide 100/10000` parsed (`e2e-slice36-energioxidizer.log` S1–S2) |
| empty tablet beside a second oxidizer makes nothing | **tested** | `0/80000 FE, progress 0/100, input mekanism:dust_sulfur x1, output empty 0/10000`, saved `amount`/`energy` read 0, tablet 0, chemical `holds nothing 0/10000` parsed, sulfur untouched in its slot (same leg, S3) |
| the counterfactual can fail | **tested** | `SELFTEST=energy-slot-oxidizer` expects the empty tablet to oxidize -> FAIL + EXIT:1 (`e2e-slice36-energioxidizer-selftest.log`: expected `output mekanism:sulfur_dioxide 100/10000`, got `output empty 0/10000`) |
| slice-35 dissolution unchanged on these bytes | **tested** | `e2e-slice36-energydissolution.log` PASS + EXIT:0 (40,000 -> 0, dirty_iron 1000/10000, acid 1000 -> 900) |
| slice-34 crystallizer unchanged | **tested** | `e2e-slice36-energycrystal.log` PASS + EXIT:0 (80,000 -> 0, one crystal_iron) |
| slice-33 washer unchanged | **tested** | `e2e-slice36-energyfluid.log` PASS + EXIT:0 (40,000 -> 0, one clean_iron) |
| slice-32 factories unchanged | **tested** | `e2e-slice36-energyfactory.log` PASS + EXIT:0 (30,000 -> 0 for three ingots) |
| slice-31 gas machines + infuser drain unchanged | **tested** | `e2e-slice36-energyslotgas.log` PASS + EXIT:0 (injection 80,000 -> 0, purification 40,000 -> 0, infuser 10,000 -> 0) |
| slice-30 smelter energy slot unchanged | **tested** | `e2e-slice36-energyslot.log` PASS + EXIT:0 (10,000 -> 0 parsed) |
| tablet charge/discharge commands unchanged, now incl. the oxidizer | **tested** | `e2e-slice36-energytablet.log` PASS + EXIT:0 (redone by the finish respawn, see Harness defects); oxidizer charging exercised in S1 of the energioxidizer leg (`tablet charge` into container.1, parsed 5,000 a call to 20,000) |
| energy-slot drain on the chemical infuser, separator and condensentrator | **not ported** | gated PRESENT at the pin in slice 33 (payload route, per-part surfaces there) but deferred by this brief's oxidizer minimum; recorded deviation below and FINDINGS item 9 narrowed to exactly these three |

### The ladder (pin `11cd443`; forwarded first, scoped-local only after a logged forwarded failure)

| Step | Command | Result |
|---|---|---|
| runtime tests (RED) | `cargo test --offline` on the test before the function existed | **1 error** (`cannot find function oxidizing_can_work`), EXIT:101 forwarded (`slice36-unit-red-forwarded.log`) |
| tests / lints / format | `cargo test --offline`, `cargo clippy --all-targets --offline -- -D warnings`, `cargo fmt --check` (forwarded, `BUILD_LOCAL` unset) | **212 passed** (was 210), clippy exit 0, fmt clean after hand-applying the four wraps its first diff named (`slice36-unit-forwarded.log`, `slice36-clippy-forwarded.log`, `slice36-fmt-forwarded.log` exit 1, `slice36-fmt-forwarded2.log` exit 0) |
| recipe tables / census | `tools/slice20-checks.sh` forwarded (step `probe`) | green: all generators/carries, block tags, recipe types ok (`slice36-recipe-tables-forwarded.log`) |
| package, twice (and a third) | `rm -f Cargo.lock && cargo horizon-mod build` (forwarded) | **385,859 B**, 606 entries, byte-identical (`slice36-build.log`, `slice36-build-second.log`, `slice36-build-third.log`, `slice36-reproducible.txt`: CMP_IDENTICAL); the forwarded artifact is the delivered port-root `mekanism.hmod` |
| registry check | forwarded (step `check`) | exit 0 (`slice36-check-forwarded.log`: `0.2.36`, format pin `11cd4438f756aa5ed1fb90802dfde0cf7a9e38be`) |
| fits, the pin | forwarded (step `check`, at-pin with `HORIZON_SDK_BASE`) | `11cd443 made for`, FITS_EXIT:0 (`slice36-fits-forwarded.log`) |
| package gate | `python3 ports/tools/verify-sdk-package.py mekanism` | **1/1**, exit 0, runtime byte-identical (`slice36-verify-package.log`) |
| launcher build | forwarded attempt failed (remote cwd has no `launcher-game.sh`, EXIT:127, `slice36-launcher-build-forwarded.log`), then scoped-local | `native-11cd443-10dfd0f409ac`, mekanism 0.2.36 (`slice36-launcher-build.log`) |
| energy-oxidizer leg | `tools/e2e-energioxidizer.sh` (slot e2e step; forwarded attempt failed logged — EXIT:127 remote path, `slice36-e2e-energioxidizer-forwarded.log`, then scoped-local `BUILD_LOCAL=1`) | **PASS + EXIT:0** (`e2e-slice36-energioxidizer.log`) |
| energy-oxidizer counterfactual | `SELFTEST=energy-slot-oxidizer` on the same leg (forwarded attempt EXIT:127, `slice36-e2e-energioxidizer-selftest-forwarded.log`, then scoped-local) | **FAIL + EXIT:1** (`e2e-slice36-energioxidizer-selftest.log`) |
| dissolution / crystallizer / washer / factory / gas / smelter bounded legs | `tools/e2e-energydissolution.sh`, `tools/e2e-energycrystal.sh`, `tools/e2e-energyfluid.sh`, `tools/e2e-energyfactory.sh`, `tools/e2e-energyslotgas.sh`, `tools/e2e-energyslot.sh` (scoped-local slot e2e steps, per the slices 30–35 e2e precedent after the logged forwarded e2e failures above) | all **PASS + EXIT:0** on the 0.2.36 bytes (`e2e-slice36-*.log`, mirrored in `ports/_shared/evidence/mekanism-e2e/`) |
| tablet bounded leg | `tools/e2e-energytablet.sh` (finish respawn: forwarded EXIT:127 remote path, `slice36-e2e-energytablet-forwarded.log`, then scoped-local `BUILD_LOCAL=1` through the launcher env wrapper) | **PASS + EXIT:0** (`e2e-slice36-energytablet.log`) |

Scoped-local steps this slice: the launcher build and the e2e legs
(after the logged forwarded failures above); unit, clippy, fmt,
recipe tables, package builds, the registry check and fits forwarded
with `BUILD_LOCAL` unset. No screenshot was taken (legs are
`--offscreen` with parsed `ctl` replies), so no visual claim is made.

### Harness defects fixed (this port's own, not upstream)

- **The remote fmt does not sync back** (the slices 30–35 pattern):
  the forwarded `cargo fmt` rewrote the remote copy only, so the four
  wraps its `--check` diff named (the `room_in_tank` return, the test
  closure and its dirt assertion, and the import block's re-wrap around
  `oxidizing_can_work`) were applied by hand locally and the forwarded
  `--check` then passed clean.
- **The tablet leg's permission failure:** the predecessor's bounded
  loop invoked `tools/e2e-energytablet.sh` directly; the script is
  mode 0644, so that leg died `Permission denied`, EXIT:126
  (rename-preserved as `e2e-slice36-energytablet-attempt1.log.stale`).
  The finish respawn invoked it through `bash` under the same
  launcher-env wrapper the other legs use — the slice-35 shape — and
  it passed. One further respawn attempt without the wrapper
  (GAME unset, EXIT:1) is preserved as
  `e2e-slice36-energytablet-attempt2.log.stale`.
- **Attempt logs preserved, not deleted:** the oxidizer leg's two
  failed attempts (`saved amount`/`energy` reads on an empty tank) stay
  as `e2e-slice36-energioxidizer-attempt1.log.stale` and
  `attempt2.log.stale`; the Nov-21 `e2e-attempt-idle-timeout.log`
  (no EXIT line, sha256 `f60a195c…cc40b`, the same bytes slices 30–35
  rename-preserved) reappeared in the evidence dir again and is
  rename-preserved again as `.log.stale-noexit14`, bytes untouched.

### `## Upstream defects fixed`

None found in the artefact. The jar's slot semantics (needed-capped
top-up a tick before processing, 5,000 a call, oxidizer energy slot
last at index 2 after its input and drain slots, gas made only at the
finish) and its own 100-tick operation at 200 FE/t are upstream's own.

### Deviations this slice records

- **Gated drain, finish-shaped gas.** Upstream tops the buffer up
  every tick whether or not the machine can work; this port drains
  only when the operation could spend this tick — a rowed sulfur dust
  at the recipe's count and room for the whole SO2 batch. There is no
  remaining-ticks form to keep: nothing gas-side is spent per tick and
  the product is made only at the finish, so the room check is the
  whole operation's at any progress (the washer/crystallizer shape,
  not dissolution's per-tick-acid lockstep). The slice-30/31/32/33/34/35
  precedent.
- **Port slot order.** Upstream's oxidizer energy slot is index 2
  after its input and drain slots; this port never drew the drain
  slot (the gas tank is the interface), so its energy slot appends at
  `container.1` after the drawn sulfur slot (slices 32–35 precedent).
- **Payload edit, single tablet.** As slices 30–35: only a count-1
  tablet drains.
- **The other three fluid machines unchanged.** The chemical infuser,
  separator and condensentrator draw no energy slot in this port yet;
  their pin surfaces were gated PRESENT in slice 33 (payload route)
  and their drain is the next slices' work. FINDINGS item 9 is
  narrowed to exactly those three.

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices,rust-review,rust-port

### Changelog (0.2.36) — supersedes 0.2.35

> **0.2.36 — the Chemical Oxidizer drains its energy slot on tick.**
> The oxidizer gains the energy-battery slot appended after its sulfur
> slot in its container, and its tick tops the buffer up from a tablet
> there before the operation spend — upstream's
> `TileEntityChemicalOxidizer` order, at most the buffer room and the
> tablet charge rate (5,000 FE) a tick, nothing from a full buffer or
> an empty tablet, and nothing unless a rowed sulfur dust and room for
> the whole SO2 batch could spend that tick. The `/mekanism tablet`
> commands resolve an oxidizer's slot from the block at the position.
> Proven in game: a parsed 20,000 FE tablet in an oxidizer with no cube
> or cable falls exactly 20,000 FE over one operation (100 ticks x 200
> FE, the jar's own BASE_TICKS_REQUIRED and usage) for 100 units of
> sulfur_dioxide in its gas tank, an empty tablet beside a second
> oxidizer makes nothing, and SELFTEST=energy-slot-oxidizer fails as
> required. Package: **606 entries, 385,859 B**, sha256
> `bc54826f88df60c933d5b84d141c1f929e084c1f1c7b3ca6bfe7faf63bcda263`;
> at pin `11cd443`; 212 tests, clippy `-D warnings` clean.

### `## Next slice`

**Family:** an energy slot (and its drain) for the Chemical Infuser
— the next of the narrowed FINDINGS item 9 remainder (three machines).
Upstream its energy slot is last after its two gas slots and its
centre item slot (slice-33 gate); this port draws the infuser's two
input tanks and centre tank with no item slots yet, so the gate must
first name the drawn container shape and where the energy slot
appends behind `ChemicalInfuserPart`'s own can-work checks (both
neighbour gases peeked at the row's amounts, the centre tank holding
the row's output), with the operation FE/ticks re-derived from the jar
at the gate. **Why it fits the tier:** a machines-shaped slot on a Part
that already exists, extending the washer/crystallizer/dissolution/
oxidizer slices along the fluid chain; the separator and
condensentrator follow in the same gate. **In-game assertion:** a
tablet at a parsed charge in a Chemical Infuser's energy slot, both
input gases rowed from neighbours parsed and no cube or cable beside
it: over one operation the tablet falls by exactly what the buffer
lacked, the centre output lands parsed, an empty tablet beside a
refilled infuser makes nothing, and a
`SELFTEST=energy-slot-infuser` flip must fail.

## Slice 37 — the Chemical Infuser drains its energy slot (0.2.37, 2026-12-14)

### The scope authority, quoted

Slice 36's *Next slice* above: an energy slot (and its drain) for the
Chemical Infuser, the next of the narrowed FINDINGS item 9 remainder
(three machines), with its assertion quoted there (a tablet at a parsed
charge in a Chemical Infuser's energy slot, both input gases rowed from
neighbours parsed and no cube or cable beside it: over one operation the
tablet falls by exactly what the buffer lacked, the centre output lands
parsed, an empty tablet beside a refilled infuser makes nothing, and a
`SELFTEST=energy-slot-infuser` flip must fail).

### Gate first (jar + pin, logged before any code)

Jar (`slice37-gate-*.log`, verdict `slice37-gate-verdict.log`):
`TileEntityChemicalInfuser` extends `TileEntityRecipeMachine` directly —
no `BASE_TICKS_REQUIRED`, no `setRequiredTicks` anywhere in the class —
so it keeps `CachedRecipe`'s default required ticks (the constructor's
`InvokeDynamic #1:getAsInt` supplier, `lambda$new$1` returning
`iconst_1`, `.java` line 67): **one tick per operation**. Its three tanks
(`.java` lines 130-134) are `BasicChemicalTank.inputModern(10000)` left
and right (insert-only, `containsRecipe` predicate) and
`BasicChemicalTank.output(10000)` centre, and its energy container is
`MachineEnergyContainer.input` (insert-only). `getInitialInventory`
order (`.java` lines 148-152): `ChemicalInventorySlot.fill(leftTank)`
(6,56) index 0 INPUT/MINUS, `ChemicalInventorySlot.fill(rightTank)`
(154,56) index 1 INPUT/MINUS, `ChemicalInventorySlot.drain(centerTank)`
(80,65) index 2 OUTPUT/PLUS — the centre slot is a drain over the centre
tank, not an input — and `EnergyInventorySlot.fillOrConvert(...)`
(154,14) index 3, **last**. There is no item slot of either kind: slots
0-2 are chemical-container conveniences over the three tanks.
`onUpdateServer` (`.java` lines 164-170): super, then
`energySlot.fillContainerOrConvert()`, then the two `fillTank()`s, then
`outputSlot.drainTank()`, then the recipe-cache monitor. The fill is
slice 30's rule: min(buffer needed, tablet 5,000 per call, held), once a
tick before that tick's spend.

The 200 FE figure, re-derived rather than inherited:
`UsageConfig.chemicalInfuser` is **200L** and
`StorageConfig.chemicalInfuser` is **80,000L, 1** (javap on the jar's
config classes, `slice37-gate-jar-UsageConfig-c.log` lines 222-224 /
`StorageConfig-c.log` lines 234-236). Upstream's operation is the
`CachedRecipe` default 1 tick x 200 FE/t = **200 FE**. The port's
`INFUSER_OPERATION` is the same 1 tick x 200 FE/t, buffer 80,000.
Gas-shape honesty (this gate's deciding question): **both gases are
consumed and the product made only at the finish, and the finish is the
operation's only tick** — the jar's two acid rows (1 oxygen + 2 SO2 ->
2 SO3; 1 SO3 + 1 water vapour -> 1 sulfuric acid) carry whole-operation
amounts with no per-tick multiplier, and
`ChemicalChemicalToChemicalCachedRecipe.finishProcessing` (`.java`
lines 111-116: left `use`, right `use`, output `handleOutput`) runs at
completion. So unlike dissolution's per-tick acid there is no
remaining-ticks lockstep, and unlike the oxidizer's 100-tick finish
there is no multi-tick operation to lockstep within: the can-work check
is a row whose two gases are present (in the side tanks at the row
amounts, or peeked at a neighbour for the draw to pull — the slice-35
neighbour-peek precedent) and centre room for the whole output.

Pin `11cd443`, infuser part: tablet `ITEM_ENERGY` register/read
**PRESENT** (slice 29); the tick payload's own slot stack component
read/write **PRESENT** (`drain_energy_slot_at` is the slices 30-36
helper; the Part's payload already carries `items`); the buffer through
the saved `energy` int **PRESENT** (`INFUSER_CAPACITY` 80,000); its own
three tanks **PRESENT** (`read_prefixed_tank` left/right/center, the
`InfuserTanks` handler insert-only at 0/1 and extract-only at 2); a
read-only neighbour chemical peek **PRESENT**
(`neighbour_chemical_present`, the `infuser_draw` pull route read-only);
container declaration **ABSENT today** (the infuser registered no
container at all) — declaring a 1-slot container is one change in this
port using the `oxidizer_container` shape, no new pin symbol, and
`/mekanism tablet` resolution needs the infuser branch in
`energy_slot_at`. The own-slot capability during its own tick stays
ABSENT as a route (slice 30) — the payload route landed instead. No
`blocked(<symbol>)`. GATE GREEN. This corrects slice 33's gate phrasing
("centre item slot"): the jar's centre container slot is a drain.

Port-layout note: this port draws no container slots for the infuser
(its tanks are the interface), so following slices 32-36 (keep the
port's drawn indices, append the energy slot after them; the washer in
slice 33 drew none and its energy slot is `container.0`) its energy slot
is `container.0`. Upstream's index 3 is the deviation: its preceding
slots are chemical-container conveniences over the same three tanks.

### What the slice ships

- `runtime::infusing_gas_can_work` (+1 test; TDD red first,
  `slice37-unit-red-forwarded.log`: 1 error, `cannot find function
  infusing_gas_can_work`, EXIT:101 forwarded): a row's two gases in the
  side tanks at the row amounts (either side order) and room for the
  whole output in the centre tank — the pre-energy checks of
  `process_infuse_tick`.
- `support::drain_energy_slot_at` called in
  `InfuserPart::block_entity_tick` before `infuser_draw` /
  `process_infuse_tick`, at `INFUSER_ENERGY_SLOT`, gated on
  `infusing_gas_can_work` or `infuser_neighbour_can_work` (the same
  checks with both gases peeked at neighbours the draw would pull); a
  drained or resized tick is never `Unchanged`. The payload resizes to
  one slot.
- `infuser_container` declares the energy slot as the port's only slot
  (declared input, slice 29's rule; every face reaches it), and
  `/mekanism tablet read|charge|discharge` resolve an infuser's slot
  from the block at the position.
- This narrows FINDINGS item 9's fluid remainder to two: the separator
  and condensentrator remain.

### Coverage — every family this slice ships

| family | status | proof |
|---|---|---|
| tablet in a Chemical Infuser energy slot (container.0) at a parsed 200 FE, neighbour tanks holding one row's gases parsed (1 oxygen, 2 sulfur_dioxide inserted), no cube/cable: falls exactly 200 over one operation, SO3 out parsed in the centre tank | **tested** | `energy_tablet holds 200/1000000 FE` before (charging cube removed, read back `minecraft:air`), `inserted 1 mekanism:oxygen … (1/64000)` + read-back `holds mekanism:oxygen 1/64000`, `inserted 2 mekanism:sulfur_dioxide … (2/64000)`, then `0/80000 FE, progress 0/1, left empty 0/10000, right empty 0/10000, output mekanism:sulfur_trioxide 2/10000`, tablet `0/1000000 FE`, saved `center_amount` 2 and `energy` 0, both neighbour tanks saved `amount` 0 (`e2e-slice37-energyinfuser.log` S1-S2) |
| empty tablet beside a second infuser with refilled neighbour tanks makes nothing | **tested** | `0/80000 FE, progress 0/1, left empty 0/10000, right empty 0/10000, output empty 0/10000`, saved `center_amount`/`energy` 0, tablet 0, neighbour tanks `holds mekanism:oxygen 1/64000` and `holds mekanism:sulfur_dioxide 2/64000` parsed untouched (same leg, S3) |
| the counterfactual can fail | **tested** | `SELFTEST=energy-slot-infuser` expects the empty tablet to infuse -> FAIL + EXIT:1 (`e2e-slice37-energyinfuser-selftest.log`: expected `output mekanism:sulfur_trioxide 2/10000`, got `output empty 0/10000`) |
| slice-36 oxidizer unchanged on these bytes | **tested** | `e2e-slice37-energioxidizer.log` PASS + EXIT:0 (20,000 -> 0, sulfur_dioxide 100/10000) |
| slice-35 dissolution unchanged | **tested** | `e2e-slice37-energydissolution.log` PASS + EXIT:0 (40,000 -> 0, dirty_iron 1000/10000, acid 1000 -> 900) |
| slice-34 crystallizer unchanged | **tested** | `e2e-slice37-energycrystal.log` PASS + EXIT:0 (80,000 -> 0, one crystal_iron) |
| slice-33 washer unchanged | **tested** | `e2e-slice37-energyfluid.log` PASS + EXIT:0 (40,000 -> 0, one clean_iron) |
| slice-32 factories unchanged | **tested** | `e2e-slice37-energyfactory.log` PASS + EXIT:0 (30,000 -> 0 for three ingots) |
| slice-31 gas machines + infuser drain unchanged | **tested** | `e2e-slice37-energyslotgas.log` PASS + EXIT:0 (injection 80,000 -> 0, purification 40,000 -> 0, infuser 10,000 -> 0) |
| slice-30 smelter energy slot unchanged | **tested** | `e2e-slice37-energyslot.log` PASS + EXIT:0 (10,000 -> 0 parsed) |
| tablet charge/discharge commands unchanged, now incl. the infuser | **tested** | `e2e-slice37-energytablet.log` PASS + EXIT:0; infuser charging exercised in S1 of the energyinfuser leg (`tablet charge` into container.0, parsed 200 to exactly one operation) |
| energy-slot drain on the separator and condensentrator | **not ported** | gated PRESENT at the pin in slice 33 (payload route, per-part surfaces there) but deferred by this brief's infuser minimum; recorded deviation below and FINDINGS item 9 narrowed to exactly these two |

### The ladder (pin `11cd443`; forwarded first, scoped-local only after a logged forwarded failure)

| Step | Command | Result |
|---|---|---|
| runtime tests (RED) | `cargo test --offline` on the test before the function existed | **1 error** (`cannot find function infusing_gas_can_work`), EXIT:101 forwarded (`slice37-unit-red-forwarded.log`) |
| tests / lints / format | `cargo test --offline`, `cargo clippy --all-targets --offline -- -D warnings`, `cargo fmt --check` (forwarded, `BUILD_LOCAL` unset) | **214 passed** (was 212), clippy exit 0, fmt clean after hand-applying the four wraps its first diff named (`slice37-unit-forwarded.log`, `slice37-clippy-forwarded.log`, `slice37-fmt-forwarded.log` exit 1, `slice37-fmt-forwarded2.log` exit 0) |
| recipe tables / census | `tools/slice20-checks.sh` forwarded (step `probe`) | green: all generators/carries, block tags, recipe types ok (`slice37-recipe-tables-forwarded.log`) |
| package, twice | `rm -f Cargo.lock && cargo horizon-mod build` (forwarded) | **387,356 B**, 606 entries, byte-identical twice (`slice37-build.log`, `slice37-build-second.log`, `slice37-reproducible.txt`: CMP_IDENTICAL); the forwarded artifact is the delivered port-root `mekanism.hmod` |
| registry check | forwarded (step `check`, at-pin `HORIZON_SDK_BASE`) | exit 0 (`slice37-check-forwarded.log`: `0.2.37`, format pin `11cd4438f756aa5ed1fb90802dfde0cf7a9e38be`) |
| fits, the pin | forwarded (step `check`, at-pin with `HORIZON_SDK_BASE`) | `11cd443 made for`, FITS_EXIT:0 (`slice37-fits-forwarded.log`) |
| package gate | `python3 ports/tools/verify-sdk-package.py mekanism` | **1/1**, exit 0, runtime byte-identical (`slice37-verify-package.log`) |
| launcher build | forwarded attempt failed (remote cwd has no `launcher-game.sh`, EXIT:127, `slice37-launcher-build-forwarded.log`), then scoped-local (absolute path) | `native-11cd443-67ea42909318`, mekanism 0.2.37 (`slice37-launcher-build.log`) |
| energy-infuser leg | `tools/e2e-energyinfuser.sh` (slot e2e step; forwarded attempt failed logged — EXIT:127 remote path, `slice37-e2e-energyinfuser-forwarded.log`, then scoped-local `BUILD_LOCAL=1`) | **PASS + EXIT:0** (`e2e-slice37-energyinfuser.log`, attempt 1 rename-preserved, see Harness defects) |
| energy-infuser counterfactual | `SELFTEST=energy-slot-infuser` on the same leg (forwarded attempt EXIT:127, `slice37-e2e-energyinfuser-selftest-forwarded.log`, then scoped-local) | **FAIL + EXIT:1** (`e2e-slice37-energyinfuser-selftest.log`) |
| oxidizer / dissolution / crystallizer / washer / factory / gas / smelter / tablet bounded legs | `tools/e2e-energioxidizer.sh`, `tools/e2e-energydissolution.sh`, `tools/e2e-energycrystal.sh`, `tools/e2e-energyfluid.sh`, `tools/e2e-energyfactory.sh`, `tools/e2e-energyslotgas.sh`, `tools/e2e-energyslot.sh`, `tools/e2e-energytablet.sh` (first leg forwarded attempt EXIT:127 logged, `slice37-e2e-energioxidizer-forwarded.log`, then scoped-local slot e2e steps, per the slices 30-36 e2e precedent after the logged forwarded e2e failures above) | all **PASS + EXIT:0** on the 0.2.37 bytes (`e2e-slice37-*.log`, mirrored in `ports/_shared/evidence/mekanism-e2e/`) |

Scoped-local steps this slice: the launcher build, the energy-infuser
leg and its counterfactual, and the eight bounded legs (after the
logged forwarded failures above); unit, clippy, fmt, recipe tables,
package builds, the registry check and fits forwarded with
`BUILD_LOCAL` unset. No screenshot was taken (legs are `--offscreen`
with parsed `ctl` replies), so no visual claim is made.

### Harness defects fixed (this port's own, not upstream)

- **Attempt 1 raced the one-tick operation:**
  `e2e-slice37-energyinfuser-attempt1.log.stale` — after the second gas
  insert the operation had already run during the harness waits, so the
  read-back of the neighbour oxygen tank saw the emptied tank. The
  oxygen read-back moved between the inserts (with only oxygen present
  no row can work, so the read is stable), and the sulfur_dioxide
  insert reply's own `(2/64000)` stands as its parsed proof. Product
  behaviour was the asserted one throughout; the assertion order was
  the defect.
- **The remote fmt does not sync back** (the slices 30-36 pattern):
  the forwarded `cargo fmt` rewrote the remote copy only, so the four
  wraps its `--check` diff named (two test asserts, the import block's
  re-wrap around `infusing_gas_can_work`, and one neighbour-peek line)
  were applied by hand locally and the forwarded `--check` then passed
  clean.
- **The stale Nov-21 log again:** `e2e-attempt-idle-timeout.log` (no
  EXIT line, sha256 `f60a195c6cf43268a1bec823bc5d4ac462930b8de47e87f4fd16dfa7046cc40b`,
  the same bytes slices 30-36 rename-preserved) had reappeared in the
  evidence dir, failing the strict log gate. It is rename-preserved
  again as `.log.stale-noexit15`, bytes untouched.

### `## Upstream defects fixed`

None found in the artefact. The jar's slot semantics (needed-capped
top-up a tick before processing, 5,000 a call, infuser energy slot last
at index 3 after its two chemical-fill slots and its centre drain
slot, both gases spent only at the one-tick finish) and its own 1-tick
operation at 200 FE/t are upstream's own. Slice 33's gate phrasing
called the centre slot an item slot; the jar shows a chemical drain
slot there, and this slice's gate records the correction.

### Deviations this slice records

- **Gated drain, both gases.** Upstream tops the buffer up every tick
  whether or not the machine can work; this port drains only when the
  operation could spend this tick — a row's two gases in the side tanks
  at the row amounts, or peeked at neighbours for the draw, and centre
  room for the whole output. There is no remaining-ticks form: both
  gases are spent at the finish, which is the operation's only tick.
  The slice-30/31/32/33/34/35/36 precedent.
- **Port slot order.** Upstream's infuser energy slot is index 3 after
  its two chemical-fill slots and its centre drain slot; this port drew
  none of those (the three tanks are the interface), so its energy slot
  appends at `container.0` — the first slot it has ever drawn (slices
  32-36 precedent).
- **Payload edit, single tablet.** As slices 30-36: only a count-1
  tablet drains.
- **The other two fluid machines unchanged.** The separator and
  condensentrator draw no energy slot in this port yet; their pin
  surfaces were gated PRESENT in slice 33 (payload route) and their
  drain is the next slices' work. FINDINGS item 9 is narrowed to
  exactly those two.

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices,rust-review,rust-port

### Changelog (0.2.37) — supersedes 0.2.36

> **0.2.37 — the Chemical Infuser drains its energy slot on tick.**
> The infuser gains the energy-battery slot as its container's first
> slot, and its tick tops the buffer up from a tablet there before the
> neighbour pull and the operation spend — upstream's
> `TileEntityChemicalInfuser` order, at most the buffer room and the
> tablet charge rate (5,000 FE) a tick, nothing from a full buffer or
> an empty tablet, and nothing unless a row's two gases are in its side
> tanks or peeked at a neighbour and its centre tank has room for the
> whole output. The `/mekanism tablet` commands resolve an infuser's
> slot from the block at the position.
> Proven in game: a parsed 200 FE tablet in an infuser with no cube or
> cable falls exactly 200 FE over one operation (1 tick x 200 FE, the
> jar's own CachedRecipe default and usage) for 2 units of
> sulfur_trioxide in the centre tank (1 oxygen + 2 sulfur_dioxide drawn
> from neighbour tanks), an empty tablet beside a second refilled
> infuser makes nothing, and SELFTEST=energy-slot-infuser fails as
> required. Package: **606 entries, 387,356 B**, sha256
> `e4db9488a7f19abdd255cbc63cd4b8ff826e22179c1dd377f64bbe09dd128f87`;
> at pin `11cd443`; 214 tests, clippy `-D warnings` clean.

### `## Next slice`

**Family:** an energy slot (and its drain) for the Electrolytic
Separator — the next of the narrowed FINDINGS item 9 remainder (two
machines). Upstream its energy slot sits last after its container
slots; this port draws no container slots for the separator (its water
tank and two gas tanks are the interface), so the gate must first name
the drawn container shape from the jar and where the energy slot
appends behind `SeparatorPart`'s own can-work checks (its water tank
holding the row's water, its gas tanks holding room for the row's
hydrogen and oxygen), with the operation FE/ticks re-derived from the
jar at the gate. **Why it fits the tier:** a machines-shaped slot on a
Part that already exists, extending the washer/crystallizer/
dissolution/oxidizer/infuser slices along the fluid chain; the
condensentrator follows in the same gate. **In-game assertion:** a
tablet at a parsed charge in a Separator's energy slot, its water tank
filled parsed and no cube or cable beside it: over one operation the
tablet falls by exactly what the buffer lacked, hydrogen and oxygen
land parsed in the neighbour tanks, an empty tablet beside a refilled
separator makes nothing, and a `SELFTEST=energy-slot-separator` flip
must fail.

## Slice 38 — the Electrolytic Separator drains its energy slot, and the package re-cuts at 7ec3f5b (0.2.38, 2026-12-14)

### The scope authority, quoted

Slice 37's *Next slice* above: an energy slot (and its drain) for the
Electrolytic Separator, with its assertion quoted there (a tablet at a
parsed charge in a Separator's energy slot, its water tank filled parsed
and no cube or cable beside it: over one operation the tablet falls by
exactly what the buffer lacked, hydrogen and oxygen land parsed in the
neighbour tanks, an empty tablet beside a refilled separator makes
nothing, and a `SELFTEST=energy-slot-separator` flip must fail). This
slice also carries the recut the brief names expressly: the package
moves from its `11cd443` pin identity to the new campaign pin
`7ec3f5b46c2cd06bff377e8080bffef3e7edff19` in the same version
(0.2.37 @11cd443 → 0.2.38 @7ec3f5b), runtime carry-over rules unchanged.

### Recut first (before any separator behaviour)

Before: `horizon = "11cd4438f756aa5ed1fb90802dfde0cf7a9e38be"`, package
0.2.37 (387,356 B, sha256
`e4db9488a7f19abdd255cbc63cd4b8ff826e22179c1dd377f64bbe09dd128f87`,
214 tests). After: `horizon =
"7ec3f5b46c2cd06bff377e8080bffef3e7edff19"` (mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0` unchanged), `.horizon/sdk`
staged from `ports/_shared/sdk/7ec3f5b/` by the repin tool's staging
shape (sdk.json + surface.json, `api/` replaced whole incl. the new
`horizon-simd` crate, `build` = the new commit) — done by hand because
`ports/tools/repin-port.sh` still hardcodes the 11cd443 pin at dispatch
(the adoption was in flight; `var/migration/repin-execution-7ec3f5b.md`
was absent and the slice proceeded on the owner's override, with the
local pin checkout, SDK and launcher 0.2.109 verified locally).
Runtime tests at the new pin **before** any separator code: **214
passed, EXIT:0 forwarded** (`slice38-recut-unit-forwarded.log`) — zero
signature-break adaptations were needed; the enumerated breaking subset
at 7ec3f5b touches nothing this port uses. The first forwarded package
build failed on the stale remote tool (`calls.json: unknown asset kind
"calls"`, EXIT:1, `slice38-build.log`); after the remote
`cargo-horizon-mod` was rebuilt from the pin checkout, two forwarded
builds succeeded byte-identical (see Ladder). A scoped-local build
attempt likewise failed EXIT:1 on the then-stale local PATH binary
(`slice38-build-local.log`); the local binary was rebuilt from the pin
mid-slice and a bare `check` probe then passed. Boot docs for this
slice were read from `ports/_shared/pins/horizon-7ec3f5b/docs/`
(modpacks/mods/native-mods), substituting for the brief's 11cd443
paths as the brief's recut-first step requires.

### Gate first (jar + pin, logged before any code)

Jar (`slice38-gate-*.log`, verdict `slice38-gate-verdict.log`):
`TileEntityElectrolyticSeparator` extends `TileEntityRecipeMachine`
directly — no `BASE_TICKS_REQUIRED`, no `setRequiredTicks` — so it
keeps `CachedRecipe`'s default required ticks (`lambda$new$1` returning
`iconst_1`): **one tick per operation**, like the infuser (slice 37),
not dissolution's per-tick spend (slice 35) and not a multi-tick finish
(oxidizer slice 36): the fluid is spent and both gases made only at
the finish, which is the operation's only tick. Its fluid tank is
`BasicFluidTank.input(24000, …)` and its two chemical tanks are
`BasicChemicalTank.output(2400)` each. `getInitialInventory` order
(`.java` lines 203-207): `FluidInventorySlot.fill(fluidTank)` (26,35)
index 0 INPUT, `ChemicalInventorySlot.drain(leftTank)` (59,52) index 1
OUTPUT, `ChemicalInventorySlot.drain(rightTank)` (101,52) index 2
OUTPUT, `EnergyInventorySlot.fillOrConvert(...)` (143,35) index 3,
**last**. There is no item slot of either kind: slots 0-2 are
fluid/chemical-container conveniences over the three tanks.
`onUpdateServer` (`.java` lines 223-233): super, then
`energySlot.fillContainerOrConvert()`, then `fluidSlot.fillTank()`,
then the two `drainTank()`s, then the recipe-cache monitor. The fill is
slice 30's rule: min(buffer needed, tablet 5,000 per call, held), once
a tick before that tick's spend.

The 400 FE figure, re-derived rather than inherited: there is no
`UsageConfig` entry for the separator. `MekanismBlockTypes` wires
`withEnergyConfig(storage, usage)` where the usage lambda
(`lambda$static$34`) is `2 × ChemicalUtil.hydrogenEnergyDensity()`, and
the density reads the `chemical_fuel` data map, whose jar value for
hydrogen is `energy: 200` — so usage is **400 FE/t**.
`StorageConfig.electrolyticSeparator` is **160,000L** (javap offset
270-279). Upstream's operation is therefore 1 tick × 400 FE/t = **400
FE**, recipe multiplier 1 on the water row (`separator/water.json`:
2 mB water → 2 hydrogen + 1 oxygen, whole-operation amounts). The
port's `SEPARATOR_OPERATION` is the same 1 tick × 400 FE/t, buffer
160,000. Gas-shape honesty (the gate's deciding question): **both
gases are made and the fluid spent only at the finish, and the finish
is the operation's only tick** — so unlike dissolution's per-tick acid
there is no remaining-ticks lockstep, and the can-work check is a
rowed fluid at the row amount (2 mB water) with room for both whole
gas batches in the output tanks, with **no neighbour half**: the
separator pulls no input chemical, it pushes both gases to neighbours
after the finish (the oxidizer slice-36 shape).

Pin `7ec3f5b`, separator part: tablet `ITEM_ENERGY` register/read
**PRESENT** (slice 29); the tick payload's own slot stack component
read/write **PRESENT** (`drain_energy_slot_at` is the slices 30-37
helper; the Part's payload already carries `items`); the buffer through
the saved `energy` int **PRESENT** (`SEPARATOR_CAPACITY` 160,000); its
own water tank **PRESENT** (`read_washer_fluid`, the 24,000 mB fill-only
`separator_fluids` declaration) and its two gas tanks **PRESENT**
(`read_separator_tanks`, `SeparatorTanks` output-only); neighbour
chemical push **PRESENT** (`push_chemical` after the finish) with no
neighbour peek needed; container declaration **ABSENT today** (the
separator registered no container) — declaring a 1-slot container is
one change in this port using the `infuser_container` shape, no new pin
symbol, and `/mekanism tablet` resolution needs the separator branch
in `energy_slot_at`. The own-slot capability during its own tick stays
ABSENT as a route (slice 30) — the payload route landed instead. No
`blocked(<symbol>)`. GATE GREEN.

Port-layout note: this port draws no container slots for the separator
(its water tank and two gas tanks are the interface), so following
slices 32-37 (keep the port's drawn indices, append the energy slot
after them; washer slice 33 and infuser slice 37 drew none and their
energy slots are `container.0`) its energy slot is `container.0`.
Upstream's index 3 is the deviation: its preceding slots are
fluid/chemical-container conveniences over the same three tanks.

### What the slice ships

- `runtime::separating_can_work` (+1 test; TDD red first,
  `slice38-unit-red-forwarded.log`: errors, `cannot find function
  separating_can_work`, EXIT:101 forwarded): a rowed fluid at the row
  amount and room for both whole gas batches — the pre-energy checks
  of `process_separate_tick`.
- `support::drain_energy_slot_at` called in
  `SeparatorPart::block_entity_tick` before `process_separate_tick`,
  at `SEPARATOR_ENERGY_SLOT`, gated on `separating_can_work`; a drained
  or resized tick is never `Unchanged`. The payload resizes to one
  slot. There is no neighbour half to the gate: the separator pulls no
  input chemical, unlike dissolution's peeked acid.
- `separator_container` declares the energy slot as the port's only
  slot (declared input, slice 29's rule; every face reaches it), and
  `/mekanism tablet read|charge|discharge` resolve a separator's slot
  from the block at the position.
- This narrows FINDINGS item 9's fluid remainder to one: the rotary
  condensentrator remains.
- The recut above: pin identity `11cd443 → 7ec3f5b` with the SDK staged
  at the new pin and runtime tests green at the new pin before the
  separator work; no code adapted for signature breaks (none arose).

### Coverage — every family this slice ships

| family | status | proof |
|---|---|---|
| tablet in a Separator energy slot (container.0) at a parsed 400 FE, water tank filled parsed (1,000 mB), no cube/cable (removed cube read back `minecraft:air`): falls exactly 400 over one operation, hydrogen/oxygen parsed in neighbour tanks | **tested** | `energy_tablet holds 400/1000000 FE` before, `inserted 1000 minecraft:water … (1000/24000)`, then `0/160000 FE, progress 0/1, water 998/24000 mB, left empty 0/2400, right empty 0/2400`, tablet `0/1000000 FE`, saved `energy` 0, west tank `holds mekanism:oxygen 1/64000` (saved `amount` 1), south tank `holds mekanism:hydrogen 2/64000` (saved `amount` 2) (`e2e-slice38-energyseparator.log` S1–S2) |
| empty tablet beside a second refilled separator makes nothing | **tested** | `0/160000 FE, progress 0/1, water 1000/24000 mB, left empty 0/2400, right empty 0/2400`, saved `energy` absent-or-0, tablet 0, both neighbour tanks `holds nothing 0/64000` parsed untouched (same leg, S3) |
| the counterfactual can fail | **tested** | `SELFTEST=energy-slot-separator` expects the empty tablet to separate -> FAIL + EXIT:1 (`e2e-slice38-energyseparator-selftest.log`: expected `water 998/24000 mB`, got `water 1000/24000 mB`) |
| slice-37 infuser unchanged on these bytes | **tested** | `e2e-slice38-energyinfuser.log` PASS + EXIT:0 (200 -> 0, sulfur_trioxide 2/10000) |
| slice-36 oxidizer unchanged | **tested** | `e2e-slice38-energioxidizer.log` PASS + EXIT:0 (20,000 -> 0, sulfur_dioxide 100/10000) |
| slice-35 dissolution unchanged | **tested** | `e2e-slice38-energydissolution.log` PASS + EXIT:0 (40,000 -> 0, dirty_iron 1000/10000) |
| slice-34 crystallizer unchanged | **tested** | `e2e-slice38-energycrystal.log` PASS + EXIT:0 (80,000 -> 0, one crystal_iron) |
| slice-33 washer unchanged | **tested** | `e2e-slice38-energyfluid.log` PASS + EXIT:0 (40,000 -> 0, one clean_iron) |
| slice-32 factories unchanged | **tested** | `e2e-slice38-energyfactory.log` PASS + EXIT:0 (30,000 -> 0 for three ingots) |
| slice-31 gas machines + infuser drain unchanged | **tested** | `e2e-slice38-energyslotgas.log` PASS + EXIT:0 (injection 80,000 -> 0, purification 40,000 -> 0, infuser 10,000 -> 0) |
| slice-30 smelter energy slot unchanged | **tested** | `e2e-slice38-energyslot.log` PASS + EXIT:0 (10,000 -> 0 parsed) |
| tablet charge/discharge commands unchanged, now incl. the separator | **tested** | `e2e-slice38-energytablet.log` PASS + EXIT:0; separator charging exercised in S1 of the energyseparator leg (`tablet charge` into container.0, parsed 400 to exactly one operation) |
| energy-slot drain on the condensentrator | **not ported** | FINDINGS item 9 narrowed to exactly this one |

### The ladder (pin `7ec3f5b`; queue-checked placement per step)

The launcher game for every e2e leg below is
`native-7ec3f5b-d3287e239f3a`, built by the pin-built launcher at
`ports/_shared/bin/launcher-pinbuilt-7ec3f5b/horizon-launcher` via
`HORIZON_LAUNCHER_OVERRIDE` (the released 0.2.109 launcher refuses the
new SDK `calls` asset, exit 10 — upstream version skew, not a port
bug; game bytes are from pin sources), `Compiling mekanism (1 of 1)`
(`slice38-launcher-build3.log`).

| Step | Command | Result |
|---|---|---|
| recut unit (new pin, before separator code) | `cargo test --offline` forwarded (BUILD_LOCAL unset) | **214 passed**, EXIT:0 (`slice38-recut-unit-forwarded.log`) |
| runtime tests (RED) | `cargo test --offline` on the test before the function existed | **errors** (`cannot find function separating_can_work`), EXIT:101 forwarded (`slice38-unit-red-forwarded.log`) |
| tests / lints / format | `cargo test --offline`, `cargo clippy --all-targets --offline -- -D warnings`, `cargo fmt --check` (forwarded, BUILD_LOCAL unset) | **215 passed** (was 214), clippy exit 0, fmt clean after hand-applying the one wrap its first diff named (`slice38-unit-forwarded.log`, `slice38-clippy-forwarded.log`, `slice38-fmt-forwarded.log` exit 1, `slice38-fmt-forwarded2.log` exit 0) |
| recipe tables / census | `tools/slice20-checks.sh` forwarded (step `probe`) | green: all generators/carries, block tags, recipe types ok (`slice38-recipe-tables-forwarded.log`) |
| package, twice | `rm -f Cargo.lock && cargo horizon-mod build` forwarded (after the remote tool rebuild; the pre-rebuild forwarded attempt EXIT:1 and a scoped-local attempt EXIT:1 on the then-stale local tool are logged) | **388,389 B**, 606 entries, byte-identical twice (`slice38-build-forwarded2.log`, `slice38-build-forwarded3.log`, `slice38-reproducible.txt`: CMP_IDENTICAL) |
| registry check | forwarded (step `check`, at-pin `HORIZON_SDK_BASE` = `sdk/7ec3f5b/channel`) | exit 0 (`slice38-check-forwarded.log`: `0.2.38`, format pin `7ec3f5b46c…`) |
| fits, the pin | forwarded (step `check`, at-pin with `HORIZON_SDK_BASE`) | `7ec3f5b made for`, FITS_EXIT:0 (`slice38-fits-forwarded.log`) |
| package gate | `python3 ports/tools/verify-sdk-package.py mekanism` | **1/1**, exit 0, runtime byte-identical (`slice38-verify-package.log`) |
| launcher build | forwarded attempt EXIT:7 (remote Nightly not 7ec3f5b, no 26.3 install remotely, `slice38-launcher-build-forwarded.log`); scoped-local attempt 1 EXIT:10 (`calls` refused by released launcher, `slice38-launcher-build.log`); attempt 2 never granted a slot (EXIT:75 after the 120-minute wait, `slice38-launcher-build2.log`); attempt 3 with `HORIZON_LAUNCHER_OVERRIDE` = pin-built launcher (`ports/_shared/bin/launcher-pinbuilt-7ec3f5b/horizon-launcher --version` runs) | `native-7ec3f5b-d3287e239f3a`, mekanism 0.2.38 compiled 1 of 1, LAUNCHER_EXIT:0 (`slice38-launcher-build3.log`) |
| energy-separator leg | `tools/e2e-energyseparator.sh` (slot e2e step; forwarded attempt failed logged — remote Nightly not 7ec3f5b / no exported game, LEG_EXIT:1, `slice38-e2e-energyseparator-forwarded.log`, then scoped-local `BUILD_LOCAL=1` with `HORIZON_LAUNCHER_OVERRIDE` env) | **PASS + EXIT:0** (`e2e-slice38-energyseparator.log`, attempt 1 rename-preserved, see Harness defects) |
| energy-separator counterfactual | `SELFTEST=energy-slot-separator` on the same leg (forwarded attempt LEG_EXIT:1 logged, `slice38-e2e-energyseparator-selftest-forwarded.log`, then scoped-local) | **FAIL + EXIT:1** (`e2e-slice38-energyseparator-selftest.log`) |
| infuser / oxidizer / dissolution / crystallizer / washer / factory / gas / smelter / tablet bounded legs | `tools/e2e-energyinfuser.sh`, `tools/e2e-energioxidizer.sh`, `tools/e2e-energydissolution.sh`, `tools/e2e-energycrystal.sh`, `tools/e2e-energyfluid.sh`, `tools/e2e-energyfactory.sh`, `tools/e2e-energyslotgas.sh`, `tools/e2e-energyslot.sh`, `tools/e2e-energytablet.sh` (scoped-local slot e2e steps after the logged forwarded e2e failures above) | all **PASS + EXIT:0** on the 0.2.38 bytes (`e2e-slice38-*.log`, mirrored in `ports/_shared/evidence/mekanism-e2e/`) |

Placement note: every compile step above forwarded with `BUILD_LOCAL`
unset after the queue check (local slots saturated, waiting list
non-trivial; remote 8 slots). The scoped-local package-build attempt
predates the remote tool rebuild and is recorded above as a failure,
not used as evidence; the launcher step's scoped-local attempts use
the exact-step exception (forwarded EXIT:7 logged).

### Harness defects fixed (this port's own, not upstream)

- **Attempt 1 asserted a saved key the idle separator never writes:**
  `slice38-e2e-energyseparator-attempt1.log.stale` (EXIT:1) — S3's
  `expect_saved … energy 0` found no `energy` key, because the idle
  separator's tick answers `Unchanged` (the declared container already
  sized its payload, so no resize forces a write) and its payload edits
  are discarded; absent reads as the 0 the info line shows. The
  assertion now accepts exactly absent-or-0, and the attempt log is
  rename-preserved, bytes untouched. Product behaviour was the asserted
  one throughout (S1/S2 numbers identical in both attempts).
- **The pin-tool saga (campaign, not this port):** the 7ec3f5b SDK's
  `calls` asset kind was refused by the pre-rebuild remote and local
  `cargo-horizon-mod` binaries and by released launcher 0.2.109
  (exit 10) — upstream version skew at a pin move. All three refusals
  are logged above; the remote tool was rebuilt from the pin checkout
  mid-slice, the local one likewise, and the launcher legs ran on the
  pin-built launcher via `HORIZON_LAUNCHER_OVERRIDE`. A forwarded-failure
  log from before such a fix does not justify scoped-local for later
  steps: each remaining step re-tried forwarded first (the e2e legs'
  forwarded attempts failed fresh on the remote's non-7ec3f5b Nightly,
  logged per leg above).

### `## Upstream defects fixed`

None found in the artefact. The jar's slot semantics (needed-capped
top-up a tick before processing, 5,000 a call, separator energy slot
last at index 3 after its fluid-fill and two chemical-drain slots,
both gases made only at the one-tick finish) and its own derived
400 FE/t (2 × the hydrogen fuel density, no UsageConfig entry) are
upstream's own.

### Deviations this slice records

- **Gated drain, finish-shaped gases.** Upstream tops the buffer up
  every tick whether or not the machine can work; this port drains
  only when the operation could spend this tick — a rowed fluid at the
  row amount and room for both whole gas batches. There is no
  remaining-ticks form: the fluid is spent and both gases made only at
  the finish, which is the operation's only tick (the infuser
  slice-37 shape, not dissolution's per-tick lockstep). The
  slice-30/31/32/33/34/35/36/37 precedent.
- **Port slot order.** Upstream's separator energy slot is index 3
  after its fluid-fill and two chemical-drain slots; this port drew
  none of those (the three tanks are the interface), so its energy
  slot appends at `container.0` — the first slot it has ever drawn
  (slices 32-37 precedent).
- **Payload edit, single tablet.** As slices 30-37: only a count-1
  tablet drains.
- **The condensentrator unchanged.** It draws no energy slot in this
  port yet; its pin surfaces are the next slice's gate. FINDINGS item
  9 is narrowed to exactly that one machine.
- **Recut tooling.** `repin-port.sh` still hardcodes the 11cd443 pin,
  so the SDK staging was replicated by hand at the new constants;
  the pin is an identity field and the staging is cache, not package
  content — `uses.json` at the new pin is the check/fits evidence.

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

### Changelog (0.2.38) — supersedes 0.2.37

> **0.2.38 — the Electrolytic Separator drains its energy slot on tick,
> and the package re-cuts at Horizon 7ec3f5b.** The separator gains the
> energy-battery slot as its container's first slot, and its tick tops
> the buffer up from a tablet there before the operation spend —
> upstream's `TileEntityElectrolyticSeparator` order, at most the
> buffer room and the tablet charge rate (5,000 FE) a tick, nothing
> from a full buffer or an empty tablet, and nothing unless a rowed
> fluid at the row amount and room for both whole gas batches could
> spend that tick. The `/mekanism tablet` commands resolve a
> separator's slot from the block at the position. The same version
> re-cuts the package from pin `11cd443` to
> `7ec3f5b46c2cd06bff377e8080bffef3e7edff19` (launcher 0.2.109, mixins
> unchanged): runtime tests green at the new pin before the separator
> work, no signature-break adaptations.
> Proven in game: a parsed 400 FE tablet in a separator with no cube or
> cable falls exactly 400 FE over one operation (1 tick x 400 FE, the
> jar's 2 x hydrogen density) for 2 hydrogen and 1 oxygen in neighbour
> tanks and 2 mB of water spent, an empty tablet beside a second
> refilled separator makes nothing, and
> SELFTEST=energy-slot-separator fails as required.
> Package: **606 entries, 388,389 B**, sha256
> `2e235638d020cec5cbe782765de7e0df9284ff6f4e53a5beff653c7605bc52d7`;
> at pin `7ec3f5b`; 215 tests, clippy `-D warnings` clean.

### `## Next slice`

**Family:** an energy slot (and its drain) for the rotary
Condensentrator — the last of the narrowed FINDINGS item 9 remainder
(one machine). Upstream its energy slot sits last after its container
slots; this port draws no container slots for the condensentrator (its
water tank and gas tank are the interface, in both modes), so the gate
must first name the drawn container shape from the jar and where the
energy slot appends behind `CondensentratorPart`'s own can-work checks
in **both** directions (fluid → gas: a rowed fluid at the row amount
and room for the whole gas batch; gas → fluid: a rowed gas at the row
amount and room for the whole water batch — the mode-aware part the
separator never needed), with the operation FE/ticks re-derived from
the jar at the gate (50 FE/t × 1 tick on this port's current figures,
to be re-derived, not inherited). **Why it fits the tier:** a
machines-shaped slot on a Part that already exists, extending the
washer/crystallizer/dissolution/oxidizer/infuser/separator slices
along the fluid chain; it closes item 9. **In-game assertion:** a
tablet at a parsed charge in a Condensentrator's energy slot, its
water tank filled parsed and no cube or cable beside it: over one
operation the tablet falls by exactly what the buffer lacked (50 FE),
the water vapour lands parsed in the neighbour (or its own) tank, an
empty tablet beside a refilled condensentrator makes nothing, and a
`SELFTEST=energy-slot-condensentrator` flip must fail.

## Slice 39 — the rotary Condensentrator drains its energy slot, in both directions (0.2.39, 2026-12-14)

### The scope authority, quoted

Slice 38's *Next slice* above: an energy slot (and its drain) for the
rotary Condensentrator, the last of the narrowed FINDINGS item 9
remainder (one machine), with its both-directions assertion quoted
there (a tablet at a parsed charge in a Condensentrator's energy slot,
its water tank filled parsed and no cube or cable beside it: over one
operation the tablet falls by exactly what the buffer lacked, the
water vapour lands parsed in the neighbour tank, an empty tablet
beside a refilled condensentrator makes nothing, and a
`SELFTEST=energy-slot-condensentrator` flip must fail).

### Gate first (jar + pin, logged before any code)

Jar (`slice39-gate-*.log`, verdict `slice39-gate-verdict.log`):
`TileEntityRotaryCondensentrator` extends `TileEntityRecipeMachine`
directly — no `BASE_TICKS_REQUIRED`, no `setRequiredTicks` anywhere in
the class — so it keeps `CachedRecipe`'s default required ticks
(`lambda$new$1` returning `iconst_1`): **one tick per operation in
both modes**. The input is spent and the product made only at the
finish, which is the operation's only tick. Its two tanks are
`BasicChemicalTank.createModern(10000, …)` (gas) and
`BasicFluidTank.create(10000, …)` (water), and its energy container is
`MachineEnergyContainer.input` (insert-only).
`getInitialInventory` order (`.java` lines 184-196):
`ChemicalInventorySlot.rotaryDrain(gasTank)` (5,25) index 0 INPUT,
`ChemicalInventorySlot.rotaryFill(gasTank)` (5,56) index 1 OUTPUT,
`FluidInventorySlot.rotary(fluidTank)` (155,25) index 2 INPUT,
`OutputInventorySlot.at` (155,56) index 3, and
`EnergyInventorySlot.fillOrConvert(...)` (155,5) index 4, **last**.
The rotary* slots flip fill/drain with the mode supplier — indices
0-3 are container conveniences over the same two tanks, one per
direction per tank; there is no item slot of either kind.
`onUpdateServer` (`.java` lines 201-211): super, then
`energySlot.fillContainerOrConvert()` (line 202), then the mode
branch (fluid fill + gas drain, or gas fill + fluid drain), then the
recipe-cache monitor. The fill is slice 30's rule: min(buffer needed,
tablet 5,000 per call, held), once a tick before that tick's spend.

The 50 FE figure, re-derived rather than inherited:
`UsageConfig.rotaryCondensentrator` is **50L** (javap offset 190, a
plain UsageConfig entry — unlike the separator's density-derived
400) and `StorageConfig.rotaryCondensentrator` is **20,000L**
(offset 200). Upstream's operation is therefore 1 tick × 50 FE/t =
**50 FE** in either direction. The port's `CONDENSENTRATOR_OPERATION`
is the same 1 tick × 50 FE/t, buffer 20,000. Shape honesty (the
gate's deciding question): **both directions spend and make only at
the finish, which is the operation's only tick** — the jar's water
row is one 1:1 record (1 mB water ↔ 1 unit water vapour, whole
amounts, no per-tick field), so unlike dissolution's per-tick acid
there is no remaining-ticks lockstep in either mode, and the
can-work check is mode-aware: fluid → gas needs a rowed fluid at the
row amount and room for the whole vapour batch; gas → fluid needs a
rowed gas at the row amount and room for the whole water batch. No
neighbour half in either direction: the machine pulls no input, and
pushes its gas product to neighbours only in fluid → gas mode.

Pin `7ec3f5b`, condensentrator part: tablet `ITEM_ENERGY`
register/read **PRESENT** (slice 29); the tick payload's own slot
stack component read/write **PRESENT** (`drain_energy_slot_at` is the
slices 30-38 helper; the Part's payload already carries `items`); the
buffer through the saved `energy` int **PRESENT**
(`CONDENSENTRATOR_CAPACITY` 20,000); the mode read **PRESENT**
(`read_condensentrator_mode`, saved `mode` byte); its own water tank
**PRESENT** (`read_washer_fluid`, the 10,000 mB `condensentrator_fluids`
declaration) and gas tank **PRESENT** (`read_tank`, the mode-gated
`CondensentratorTanks` handler); can-work checks **PRESENT** both
directions (`process_condensentrate_tick`'s pre-energy checks);
neighbour push **PRESENT** in fluid → gas mode with no neighbour peek
needed; container declaration **ABSENT today** (no `block_container`
registered) — declaring a 1-slot container is one change in this port
using the `separator_container` shape, no new pin symbol, and
`/mekanism tablet` resolution needs the condensentrator branch in
`energy_slot_at`. The own-slot capability during its own tick stays
ABSENT as a route (slice 30) — the payload route landed instead. No
`blocked(<symbol>)`. GATE GREEN, both directions.

Port-layout note: this port draws no container slots for the
condensentrator (its water tank and gas tank are the interface in
both modes), so following slices 32-38 its energy slot is
`container.0`. Upstream's index 4 is the deviation: its preceding
slots are mode-flipping gas/fluid container conveniences over the
same two tanks.

### What the slice ships

- `runtime::condensentrating_can_work` (+1 test; TDD red first,
  `slice39-unit-red-forwarded.log`: errors, `cannot find function
  condensentrating_can_work`, EXIT:101 forwarded): the mode-aware
  pre-energy checks of `process_condensentrate_tick` — fluid → gas
  rowed fluid + room for the whole vapour batch; gas → fluid rowed
  gas + room for the whole water batch (incl. the wrong-fluid room-0
  case), pinned in both directions.
- `support::drain_energy_slot_at` called in
  `CondensentratorPart::block_entity_tick` before
  `process_condensentrate_tick`, at `CONDENSENTRATOR_ENERGY_SLOT`,
  gated on `condensentrating_can_work` in whichever direction the
  mode runs; a drained or resized tick is never `Unchanged`. The
  payload resizes to one slot. There is no neighbour half to the
  gate: the condensentrator pulls no input in either mode.
- `condensentrator_container` declares the energy slot as the port's
  only slot (declared input, slice 29's rule; every face reaches it),
  and `/mekanism tablet read|charge|discharge` resolve a
  condensentrator's slot from the block at the position.
- This closes FINDINGS item 9: every machine this port ships now
  drains its energy slot the same way, both condensentrator
  directions included.

### Coverage — every family this slice ships

| family | status | proof |
|---|---|---|
| tablet in a Condensentrator energy slot (container.0) at a parsed 50 FE, water filled parsed (1,000 mB), no cube/cable (removed cubes read back `minecraft:air`): falls exactly 50 fluid → gas, vapour parsed in a neighbour tank | **tested** | `energy_tablet holds 50/1000000 FE` before, `inserted 1000 minecraft:water … (1000/10000)`, then `0/20000 FE, progress 0/1, water 999/10000 mB, gas empty 0/10000, mode decondensentrating`, tablet `0/1000000 FE`, saved `energy` 0, south tank `holds mekanism:water_vapor 1/64000` (saved `amount` 1), west tank untouched (`e2e-slice39-energycondensentrator.log` S1–S2) |
| the same tablet fall gas → fluid: parsed vapour in, parsed water out in its own fluid tank | **tested** | mode toggled first (saved `mode` byte 0 read back), `inserted 1 mekanism:water_vapor … (1/10000)`, then `0/20000 FE, progress 0/1, water 1/10000 mB, gas empty 0/10000, mode condensentrating`, tablet `0/1000000 FE`, fluid read `holds minecraft:water 1/10000`, saved `fluids[0].Amount` 1 and gas saved `amount` 0 (same leg, S3) |
| empty tablet beside a third refilled condensentrator makes nothing | **tested** | `0/20000 FE, progress 0/1, water 1000/10000 mB, gas empty 0/10000, mode decondensentrating`, saved `energy` absent-or-0, tablet 0, both neighbour tanks `holds nothing 0/64000` parsed untouched (same leg, S4) |
| the counterfactual can fail | **tested** | `SELFTEST=energy-slot-condensentrator` expects the empty tablet to convert -> FAIL + EXIT:1 (`e2e-slice39-energycondensentrator-selftest.log`: expected `water 999/10000 mB`, got `water 1000/10000 mB`) |
| slice-38 separator unchanged on these bytes | **tested** | `e2e-slice39-energyseparator.log` PASS + EXIT:0 (400 -> 0, 2 hydrogen + 1 oxygen) |
| slice-37 infuser unchanged | **tested** | `e2e-slice39-energyinfuser.log` PASS + EXIT:0 (200 -> 0, sulfur_trioxide 2/10000) |
| slice-36 oxidizer unchanged | **tested** | `e2e-slice39-energioxidizer.log` PASS + EXIT:0 (20,000 -> 0, sulfur_dioxide 100/10000) |
| slice-35 dissolution unchanged | **tested** | `e2e-slice39-energydissolution.log` PASS + EXIT:0 (40,000 -> 0, dirty_iron 1000/10000) |
| slice-34 crystallizer unchanged | **tested** | `e2e-slice39-energycrystal.log` PASS + EXIT:0 (80,000 -> 0, one crystal_iron) |
| slice-33 washer unchanged | **tested** | `e2e-slice39-energyfluid.log` PASS + EXIT:0 (40,000 -> 0, one clean_iron) |
| slice-32 factories unchanged | **tested** | `e2e-slice39-energyfactory.log` PASS + EXIT:0 (30,000 -> 0 for three ingots) |
| slice-31 gas machines + infuser drain unchanged | **tested** | `e2e-slice39-energyslotgas.log` PASS + EXIT:0 (injection 80,000 -> 0, purification 40,000 -> 0, infuser 10,000 -> 0) |
| slice-30 smelter energy slot unchanged | **tested** | `e2e-slice39-energyslot.log` PASS + EXIT:0 (10,000 -> 0 parsed) |
| tablet charge/discharge commands unchanged, now incl. the condensentrator | **tested** | `e2e-slice39-energytablet.log` PASS + EXIT:0; condensentrator charging exercised in S1 of the energycondensentrator leg (`tablet charge` into container.0, parsed 50 to exactly one operation in each direction) |

### The ladder (pin `7ec3f5b`; queue-checked placement per step)

The launcher game for every e2e leg below is
`native-7ec3f5b-baa1704355c1`, built by the pin-built launcher at
`ports/_shared/bin/launcher-pinbuilt-7ec3f5b/horizon-launcher` via
`HORIZON_LAUNCHER_OVERRIDE` (the released 0.2.109 launcher refuses the
SDK `calls` asset — upstream version skew, not a port bug; game bytes
are from pin sources), `Compiling mekanism (1 of 1)`
(`slice39-launcher-build.log`). Adoption note (finish-only resume
after the 2026-12-14 campaign pause): the gate, RED/green, package
builds, launcher build, main leg and selftest above are the stopped
session's verified work, re-verified from their logs on resume; only
the bounded legs, this section's completion and the fresh gates were
run here. The delivered package bytes are unchanged by the resume.

| Step | Command | Result |
|---|---|---|
| runtime tests (RED) | `cargo test --offline` on the test before the function existed | **errors** (`cannot find function condensentrating_can_work`), EXIT:101 forwarded (`slice39-unit-red-forwarded.log`) |
| tests / lints / format | `cargo test --offline`, `cargo clippy --all-targets --offline -- -D warnings`, `cargo fmt --check` (forwarded, BUILD_LOCAL unset) | **216 passed** (was 215), clippy exit 0, fmt clean after hand-applying the import rewrap its first diff named (`slice39-unit-forwarded.log`, `slice39-clippy-forwarded.log`, `slice39-fmt-forwarded.log` exit 1, `slice39-fmt-forwarded2.log` exit 0) |
| recipe tables / census | `tools/slice20-checks.sh` forwarded (step `probe`) | green: all generators/carries, block tags, recipe types ok (`slice39-recipe-tables-forwarded.log`) |
| package, twice | `rm -f Cargo.lock && cargo horizon-mod build` forwarded (pin-built tools on both machines) | **389,475 B**, byte-identical twice (`slice39-build.log`, `slice39-build-second.log`, `slice39-reproducible.txt`: CMP_IDENTICAL) |
| registry check | forwarded (step `check`, at-pin `HORIZON_SDK_BASE` = `sdk/7ec3f5b/channel`) | exit 0 (`slice39-check-forwarded.log`: `0.2.39`, format pin `7ec3f5b46c…`) |
| fits, the pin | forwarded (step `check`, at-pin with `HORIZON_SDK_BASE`) | `7ec3f5b made for`, FITS_EXIT:0 (`slice39-fits-forwarded.log`) |
| package gate | `python3 ports/tools/verify-sdk-package.py mekanism` | **1/1**, exit 0, runtime byte-identical (`slice39-verify-package.log`, rerun on resume after this section's Skills line) |
| launcher build | forwarded attempt EXIT:7 (remote Nightly not 7ec3f5b, `slice39-launcher-build-forwarded.log`), then scoped-local with `HORIZON_LAUNCHER_OVERRIDE` = pin-built launcher | `native-7ec3f5b-baa1704355c1`, mekanism 0.2.39 compiled 1 of 1, LAUNCHER_EXIT:0 (`slice39-launcher-build.log`) |
| energy-condensentrator leg | `tools/e2e-energycondensentrator.sh` (slot e2e step; forwarded attempt failed logged — remote Nightly not 7ec3f5b / no exported game, LEG_EXIT:1, `slice39-e2e-energycondensentrator-forwarded.log`, then scoped-local `BUILD_LOCAL=1` with `HORIZON_LAUNCHER_OVERRIDE` env) | **PASS + EXIT:0** (`e2e-slice39-energycondensentrator.log`) |
| energy-condensentrator counterfactual | `SELFTEST=energy-slot-condensentrator` on the same leg (forwarded attempt LEG_EXIT:1 logged, `slice39-e2e-energycondensentrator-selftest-forwarded.log`, then scoped-local) | **FAIL + EXIT:1** (`e2e-slice39-energycondensentrator-selftest.log`) |
| separator / infuser / oxidizer / dissolution / crystallizer / washer / factory / gas / smelter / tablet bounded legs | `tools/e2e-energyseparator.sh`, `tools/e2e-energyinfuser.sh`, `tools/e2e-energioxidizer.sh`, `tools/e2e-energydissolution.sh`, `tools/e2e-energycrystal.sh`, `tools/e2e-energyfluid.sh`, `tools/e2e-energyfactory.sh`, `tools/e2e-energyslotgas.sh`, `tools/e2e-energyslot.sh`, `tools/e2e-energytablet.sh` (forwarded attempt on the first bounded leg failed logged — remote Nightly not 7ec3f5b, LEG_EXIT:1, `slice39-e2e-energyseparator-forwarded.log` — then scoped-local slot e2e steps with the override env, proven slices 38-39 pattern) | all **PASS + EXIT:0** on the 0.2.39 bytes (`e2e-slice39-*.log`, mirrored in `ports/_shared/evidence/mekanism-e2e/`) |

Placement note: every compile step above forwarded with
`BUILD_LOCAL` unset after the queue check (local slots saturated,
waiting list non-trivial; remote 8 slots). Scoped-local steps are
only the launcher build (exact-step exception, forwarded EXIT:7
logged) and the e2e legs (forwarded attempts logged per leg, then
scoped-local with the override env — the runner keeps absolute-path
offscreen legs local by design).

### `## Upstream defects fixed`

None found in the artefact. The jar's slot semantics (needed-capped
top-up a tick before processing, 5,000 a call, condensentrator energy
slot last at index 4 after its mode-flipping gas and fluid slots, both
directions spent/made only at the one-tick finish) and its own
50 FE/t usage are upstream's own.

### Deviations this slice records

- **Gated drain, mode-aware.** Upstream tops the buffer up every tick
  whether or not the machine can work; this port drains only when the
  operation could spend this tick in the direction its mode runs — a
  rowed fluid at the row amount and room for the whole vapour batch,
  or a rowed gas at the row amount and room for the whole water
  batch. There is no remaining-ticks form in either direction: both
  are spent/made only at the finish, the operation's only tick. The
  slice-30…38 precedent, mode-aware for the first time.
- **Port slot order.** Upstream's condensentrator energy slot is
  index 4 after its two mode-flipping gas slots and two fluid slots;
  this port drew none of those (the two tanks are the interface), so
  its energy slot appends at `container.0` — the first slot it has
  ever drawn (slices 32-38 precedent).
- **Payload edit, single tablet.** As slices 30-38: only a count-1
  tablet drains.
- **Item 9 closed.** The condensentrator was its last remainder;
  every machine this port ships now drains its energy slot behind
  its own can-work checks. FINDINGS item 9 records the closure.

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

### Changelog (0.2.39) — supersedes 0.2.38

> **0.2.39 — the rotary Condensentrator drains its energy slot on tick,
> in both directions.** The condensentrator gains the energy-battery
> slot as its container's first slot, and its tick tops the buffer up
> from a tablet there before the operation spend — upstream's
> `TileEntityRotaryCondensentrator` order, at most the buffer room and
> the tablet charge rate (5,000 FE) a tick, nothing from a full buffer
> or an empty tablet, and nothing unless the machine could spend in
> the direction its mode runs that tick: a rowed fluid and room for
> the whole vapour batch (fluid → gas), or a rowed gas and room for
> the whole water batch (gas → fluid). The `/mekanism tablet`
> commands resolve a condensentrator's slot from the block at the
> position. This closes the machine energy-slot family (FINDINGS
> item 9).
> Proven in game in both directions: a parsed 50 FE tablet in a
> condensentrator with no cube or cable falls exactly 50 FE over one
> operation (1 tick x 50 FE, the jar's UsageConfig figure) — fluid →
> gas spends 1 mB of water for 1 parsed water vapour in a neighbour
> tank, gas → fluid spends 1 parsed vapour for 1 mB of water in its
> own tank — an empty tablet beside a third refilled condensentrator
> makes nothing, and SELFTEST=energy-slot-condensentrator fails as
> required.
> Package: **606 entries, 389,475 B**, sha256
> `aaa955456099dfc8b4459433694e91b5c99d935d3a6502375c83bedf49587d92`;
> at pin `7ec3f5b`; 216 tests, clippy `-D warnings` clean.

### `## Next slice`

**Family:** speed and energy upgrades on the fluid/chemical machines
— the slice-22 remainder (`blocked(process_*_tick upgrade semantics)`
for the washer, crystallizer, dissolution chamber, oxidizer,
infuser, separator and condensentrator, whose per-operation
fluid/chemical semantics the shared-core upgrade formulas never
composed with). **Why it fits the tier:** a machines-shaped extension
of shipped Parts (slice 22 shipped upgrades on the shared core and
the factories; item 9's energy slots are now closed on every machine,
so the upgrade gate can be per-Part against each one's re-derived
ticks/FE formula). **In-game assertion:** one Speed Upgrade installed
in a Chemical Washer finishes its washing operation in the jar-formula
tick count at the jar-formula FE/tick, parsed (buffer before/after,
progress, clean slurry out), with an unupgraded washer beside it
spending the plain 40,000 FE; an energy-upgrade leg reads the raised
buffer parsed; a `SELFTEST=upgrades-fluid` flip must fail. Gate each
Part's formula from the jar first; a Part whose semantics do not
compose is `blocked(<symbol>)` precise, not faked.

## Slice 40 — SPEED/ENERGY upgrades on the Crystallizer and Oxidizer (0.2.40, 2026-12-15)

### The scope authority, quoted

Slice 39's *Next slice* above: speed and energy upgrades on the
fluid/chemical machines, the slice-22 remainder
(`blocked(process_*_tick upgrade semantics)` for washer, crystallizer,
dissolution chamber, oxidizer, infuser, separator and
condensentrator), gate each Part's formula from the jar first; a Part
whose semantics do not compose is `blocked(<symbol>)` precise, not
faked.

### Gate first (per-Part jar formulas, logged before any code)

Jar (`slice40-gate-*.log`, verdict `slice40-gate-verdict.log`). The
shared formulas are slice 22's (`MekanismUtils.getTicks` =
trunc(base × 10^(-speedFraction)), `getEnergyPerTick` =
ceil(base × 10^(2·speedFraction − energyFraction)), `getMaxEnergy` =
trunc(base × 10^(energyFraction)), multiplier 10, caps 8/8), applied
upstream through two distinct paths, and the gate splits on them:

- `TileEntityProgressMachine.recalculateUpgrades` (SPEED):
  `ticksRequired = getTicks(baseTicksRequired)`,
  `operationsPerTick = getOperationsPerTick(baseTicks, 1)`;
  `TileEntityMekanism.recalculateUpgrades` (SPEED or ENERGY):
  `MachineEnergyContainer.updateEnergyPerTick()` per container.
  `TileEntityElectricMachine.createNewCachedRecipe` calls
  `setRequiredTicks(()->getTicksRequired)`.
- RecipeMachine-direct tiles (washer, infuser, separator,
  condensentrator) never call `setRequiredTicks` (washer's
  `createNewCachedRecipe` body checked line by line; TwoInputCachedRecipe
  constructor likewise) → CachedRecipe's default **1 tick**
  (`lambda$new$1 = iconst_1`); their SPEED override only sets
  `baselineMaxOperations = (int)2^speed` (the ops-per-tick cap).

| Part | Class path | Base (re-derived) | SPEED composition | ENERGY composition | Verdict |
|---|---|---|---|---|---|
| Chemical Washer | RecipeMachine direct, ticks = 1 upstream | port model 200 t × 200 FE/t (slice-8 shipped) | ops/tick cap only | FE/tick + buffer scale | `blocked(process_wash_tick upgrade semantics)` — 1-tick ops-per-tick semantics do not compose with the port's shipped 200-tick progress model without rewriting the washer operation |
| Chemical Crystallizer | ProgressMachine, BASE_TICKS 200 | 200 t × 400 FE/t, 160,000 buffer | ticks 200→149 @1 (`getTicks`), opsPerTick provably 1 (ticksD ≥ 20) | usage 400→300 @1, buffer →213,363 | **composes — landed** |
| Chemical Dissolution Chamber | ProgressMachine, BASE_TICKS 100 | 100 t × 400 FE/t, acid per tick | ticks scale, but override recomputes `injectUsage = getGasPerTickMeanMultiplier` on SPEED/CHEMICAL — acid/tick scales too | container scaling | `blocked(process_dissolve_tick upgrade semantics)` — injectUsage multiplier + unmodelled randomizedConsumption do not compose with the deterministic per-tick acid spend / slice-35 drain gate |
| Chemical Oxidizer | ProgressMachine, BASE_TICKS 100 | 100 t × 200 FE/t, 80,000 buffer | ticks 100→74 @1, opsPerTick provably 1 (ticksD ≥ 10) | usage 200→149 @1 energy, buffer →106,681 | **composes — landed** |
| Chemical Infuser | RecipeMachine direct, ticks = 1 | 1 t × 200 FE/t | ops/tick cap 2^s only | FE/tick + buffer scale | `blocked(process_infuse_tick upgrade semantics)` — throughput semantics absent (usage-only partial composition would misstate it) |
| Electrolytic Separator | RecipeMachine direct; FixedUsageEnergyContainer | 1 t × 400 FE/t | `FixedUsageEnergyContainer.updateEnergyPerTick()` resets to base (no scaling); only ops cap + dumpRate change | nothing scales | `blocked(process_separate_tick upgrade semantics)` — FE/tick deliberately unscaled upstream |
| Rotary Condensentrator | RecipeMachine direct, ticks = 1 both modes | 1 t × 50 FE/t | ops/tick cap only | FE/tick + buffer scale | `blocked(process_condensentrate_tick upgrade semantics)` — as infuser, both directions |

Landed scope is therefore the **Chemical Crystallizer and Chemical
Oxidizer only** — the brief's washer-first presumption does not
survive the jar (artefact wins; the washer verdict and its evidence
are recorded above, not faked). Both landed Parts compose at slice
22's exact composition point: `upgraded_machine(saved, operation,
capacity)` in the tick, `declare_upgraded_energy` for the buffer,
`supports_upgrades` admitting them, progress clamped to the upgraded
ticks, energy-slot drain capped at the upgraded buffer, info
denominator/ticks upgraded with the segment.

### What the slice ships

- `supports_upgrades` admits `CRYSTALLIZER` and `OXIDIZER` (+1 test;
  TDD red first, `slice40-unit-red-forwarded.log`: 216 passed, **1
  failed** — the new verdict test; green after implementation).
  The five blocked Parts stay refused by name.
- `CrystallizerPart` / `OxidizerPart` ticks run
  `upgraded_machine(...)`: upgraded ticks/FE-per-tick, buffer clamped
  and drained at the upgraded capacity, neighbour draw gated on the
  upgraded usage (crystallizer), progress clamped to upgraded ticks.
- Both energy buffers declared via `declare_upgraded_energy`
  (per-block-entity handler reading saved counts, slice 22's shape).
- Info lines report the upgraded capacity/ticks denominator plus the
  `, speed s/8, energy e/8` segment (byte-identical at zero counts).

### Coverage — every family this slice ships

| family | status | proof |
|---|---|---|
| Speed Upgrade in a Chemical Crystallizer finishes in exactly 149 ticks at 712 FE/t parsed vs plain 200 at 400 | **tested** | frozen tick-stepping: after 148 ticks A `progress 148, FE 712`, B `progress 148, FE 20800`; tick 149 A items `crystal_iron`, FE 0, B `progress 149, FE 20400` no crystal; tick 200 B `crystal_iron`, FE 0 = 200×400 spent (`e2e-slice40-fluidupgrades.log` U4) |
| Speed Upgrade in a Chemical Oxidizer finishes in exactly 74 ticks at 356 FE/t vs plain 100 at 200 | **tested** | after 73 ticks D `progress 73, FE 356`, E `progress 73, FE 5400`; D FE 0 + `output mekanism:sulfur_dioxide 100/10000`, E `progress 74, FE 5200`; E finishes at 100 with 100 SO2, FE 0 (same leg, U5) |
| Energy Upgrade raised buffers read parsed (213,363 / 106,681 denominators) | **tested** | installs consumed from the hand parsed (`installed 1 energy upgrade at 8 64 0 (speed 0/8, energy 1/8)` etc.); info `0/213363 FE, progress 0/200`, `0/106681 FE, progress 0/100`, speed denominators `progress 0/149` and `0/74` with segments (same leg, U1–U2) |
| the counterfactual can fail | **tested** | `SELFTEST=upgrades-fluid` expects A still working at tick 149 -> FAIL + EXIT:1 naming observed progress 0, FE 0 of 106088 (`e2e-slice40-fluidupgrades-selftest.log`) |
| washer/dissolution/infuser/separator/condensentrator upgrades | **blocked(process_*_tick upgrade semantics)** | gate table above; install still refused by name (`supports_upgrades` false; unit test `the_crystallizer_and_oxidizer_take_upgrades_the_other_fluid_machines_stay_blocked`) |
| condensentrator + bounded energy legs unchanged on these bytes | **tested** | `e2e-slice40-energycondensentrator.log` PASS + EXIT:0 (50→0 both directions) and separator/infuser/oxidizer/dissolution/crystallizer/washer/factory/gas/smelter/tablet legs each PASS + EXIT:0 on the 0.2.40 bytes |

### The ladder (pin `7ec3f5b`; queue-checked placement per step)

The launcher game for every e2e leg below is
`native-7ec3f5b-7f2d71c37d2e`, built by the **released** launcher
0.2.110 via `launcher-game.sh build mekanism --rebuild` (calls-tolerant;
the pin-built override was not needed this slice), `Compiling
mekanism (1 of 1)` (`slice40-launcher-build-released.log`).

| Step | Command | Result |
|---|---|---|
| runtime tests (RED) | `cargo test --offline` on the new verdict test before implementation | **216 passed, 1 failed** (the new test), EXIT:101 forwarded (`slice40-unit-red-forwarded.log`) |
| tests / lints / format | `cargo test --offline`, `cargo clippy --all-targets --offline -- -D warnings`, `cargo fmt --check` (forwarded, BUILD_LOCAL unset) | **217 passed** (was 216), clippy exit 0, fmt clean after hand-applying the one wrap its first diff named (`slice40-unit-forwarded.log`, `slice40-clippy-forwarded.log`, `slice40-fmt-forwarded.log` exit 1, `slice40-fmt-forwarded2.log` exit 0) |
| recipe tables / census | `tools/slice20-checks.sh` forwarded (step `probe`) | green EXIT:0 (`slice40-recipe-tables-forwarded.log`) |
| package, twice | `rm -f Cargo.lock && cargo horizon-mod build` forwarded | **390,457 B**, byte-identical twice (`slice40-build.log`, `slice40-build-second.log`, `slice40-reproducible.txt`: CMP_IDENTICAL) |
| registry check | forwarded (step `check`, at-pin `HORIZON_SDK_BASE` = `sdk/7ec3f5b/channel`) | exit 0 (`slice40-check-forwarded.log`: `0.2.40`, format pin `7ec3f5b46c…`) |
| fits, the pin | forwarded (step `check`, at-pin with `HORIZON_SDK_BASE`) | `7ec3f5b made for`, FITS_EXIT:0 (`slice40-fits-forwarded.log`) |
| package gate | `python3 ports/tools/verify-sdk-package.py mekanism` | **1/1**, exit 0, runtime byte-identical (`slice40-verify-package.log`) |
| launcher build | forwarded attempt EXIT:7 (remote Nightly not 7ec3f5b, `slice40-launcher-build-forwarded.log`), then released launcher 0.2.110 scoped-local (calls-tolerant; no override needed) | `native-7ec3f5b-7f2d71c37d2e`, mekanism 0.2.40 compiled 1 of 1, LAUNCHER_EXIT:0 (`slice40-launcher-build-released.log`) |
| fluid-upgrades leg | `tools/e2e-fluidupgrades.sh` (slot e2e step; forwarded attempt failed logged — far-side export build EXIT:7, remote Nightly unsynced, `slice40-e2e-fluidupgrades-forwarded.log` — then scoped-local on the released launcher's exported game) | **PASS + EXIT:0** (`e2e-slice40-fluidupgrades.log`) |
| fluid-upgrades counterfactual | `SELFTEST=upgrades-fluid` on the same leg (forwarded attempt logged, `slice40-e2e-fluidupgrades-selftest-forwarded.log`, then scoped-local) | **FAIL + EXIT:1** (`e2e-slice40-fluidupgrades-selftest.log`: expected still working at 149, observed progress 0, FE 0 of 106088) |
| condensentrator + bounded energy legs | `tools/e2e-energycondensentrator.sh`, `tools/e2e-energyseparator.sh`, `tools/e2e-energyinfuser.sh`, `tools/e2e-energioxidizer.sh`, `tools/e2e-energydissolution.sh`, `tools/e2e-energycrystal.sh`, `tools/e2e-energyfluid.sh`, `tools/e2e-energyfactory.sh`, `tools/e2e-energyslotgas.sh`, `tools/e2e-energyslot.sh`, `tools/e2e-energytablet.sh` (scoped-local slot e2e steps on the released export after the logged forwarded failures) | all **PASS + EXIT:0** on the 0.2.40 bytes (`e2e-slice40-*.log`, mirrored in `ports/_shared/evidence/mekanism-e2e/`) |

Placement note: every compile step forwarded with `BUILD_LOCAL`
unset after the queue check (local slots saturated, waiting list
non-trivial; remote 8 slots). The launcher build ran released-first
scoped-local (forwarded EXIT:7 logged; released 0.2.110 accepted the
SDK — the pin-built override was not needed this slice). E2E legs:
forwarded attempts logged per exact leg (EXPORT_BUILD_EXIT:7,
remote Nightly unsynced — the known far-side gap), then scoped-local
legs on the released launcher's exported game.

### `## Upstream defects fixed`

None found in the artefact. The five blocked verdicts are upstream
semantics (1-tick ops-per-tick caps, FixedUsage's deliberate
no-scaling override, dissolution's injectUsage multiplier), not
defects; the port records them precise rather than composing a
look-alike.

### Deviations this slice records

- **Washer presumption corrected by the artefact.** The brief's
  Washer-first assertion presumed speed scaling of the port's
  200-tick wash operation. The jar proves the washer is a
  RecipeMachine-direct tile with requiredTicks 1: speed changes only
  the ops-per-tick cap and FE/tick. Landing shared-core tick scaling
  on the port's 200-tick model would claim jar ticks (149) the jar
  never produces for this machine, so the washer stays
  `blocked(process_wash_tick upgrade semantics)` and the proof legs
  run on the two Parts that compose exactly. (The port's base washer
  200-tick model itself is slice 8's shipped behaviour, unchanged
  here.)
- **Per-Part, not port-wide.** Only the crystallizer and oxidizer
  admit upgrades; `/mekanism upgrade` on the other five fluid
  machines is still refused by name, and their ticks/buffers are
  byte-identical behaviour to 0.2.39.
- **Operations-per-tick.** For the two landed Parts it is provably 1
  at every speed count (base ticks 200/100 → ticksD ≥ 20/10 ≥ 1), so
  the port's one-operation-per-tick tick is exact, not a cap.

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

### Changelog (0.2.40) — supersedes 0.2.39

> **0.2.40 — SPEED/ENERGY upgrades on the Chemical Crystallizer and
> Chemical Oxidizer.** The two ProgressMachine fluid machines now
> take the slice-22 upgrades exactly like the shared core: installed
> counts scale ticks (`base × 10^(-speed/8)`), FE/tick
> (`ceil(base × 10^(2·speed/8 − energy/8))`) and buffer
> (`base × 10^(energy/8)`) — one Speed Upgrade crystallizes in 149
> ticks at 712 FE/t and oxidizes sulfur in 74 ticks at 356 FE/t; one
> Energy Upgrade reads 213,363 / 106,681 FE buffers. The washer,
> dissolution chamber, infuser, separator and condensentrator stay
> blocked with precise per-tick upgrade symbols (their jar semantics
> are ops-per-tick caps at 1 tick, a fixed-usage energy override, and
> an acid multiplier respectively — gate table in notes).
> Proven in game under a frozen, tick-stepped game: one Speed Upgrade
> finishes a crystallizer operation in exactly 149 ticks at 712 FE/t
> (106,088 FE) against the plain crystallizer's 200 ticks at 400 FE/t
> (80,000 FE), and an oxidizer operation in exactly 74 ticks at
> 356 FE/t (26,344 FE) against 100 at 200 FE/t (20,000 FE); Energy
> Upgrades read their raised buffers parsed (213,363 and 106,681 FE);
> SELFTEST=upgrades-fluid fails naming the observed progress/FE.
> Package: **606 entries, 390,457 B**, sha256
> `b235785396f2db8c5493a7c722cf1e08fea12ec3235f8cb543b5b1db7504636e`;
> at pin `7ec3f5b`; 217 tests, clippy `-D warnings` clean.

### `## Next slice`

**Family:** the Thermal Distillation Tower — FINDINGS item 7's
remaining capability machine (Tower/TileEntityThermalEvaporationTower
family: brine → dirty water + salt via heat, needs the fluid +
chemical capabilities this port now publishes, plus a multiblock
shape gate). **Why it fits the tier:** a machines-shaped slice on
capabilities already proven (horizon:fluids tanks, chemical push/pull,
per-tick fluid semantics from washer/dissolution slices), gated first
per the parity rule — multiblock formation must be asserted in game,
not just registration. **In-game assertion:** a formed tower fed brine
parsed through its fluid tank produces dirty water and salt in parsed
amounts over one operation at the jar's FE/tick, an unformed or
wrong-shape control produces nothing, and a
`SELFTEST=thermal-distillation` flip must fail. Behind it: the
Digital Miner (deep tier) and the GUI/config/side-config family
(FINDINGS items 5-6).

## Slice 41 — Thermal Evaporation Tower: gate-only audit close, blocked (2026-12-15)

### The scope authority, quoted

Slice 40's *Next slice* above: the Thermal Distillation Tower with
its formed-tower assertion. The gate (first, logged) ran before any
code; its verdict closes the slice audit-only. No version bump, no
package change (0.2.40 bytes re-measured below).

### Gate first (jar + pin, logged before any code)

Jar (`slice41-gate-*.log`, verdict `slice41-gate-verdict.log`):

- **Correction to the brief's recipe:** the tower is the
  `mekanism:evaporating` FluidToFluid multiblock —
  `recipe/evaporating/brine.json`: 10 mB `minecraft:water` → 1 mB
  `mekanism:brine` (plus a lithium row). There is no salt item
  output and no FE operation: `EvaporationMultiblockData` carries
  input/output `VariableCapacityFluidTank`s and a
  `VariableHeatCapacitor`, no energy container; the recipe monitor
  processes unpowered. "Dirty water + salt" is a different Mekanism
  step, not this tower.
- **Shape** (`EvaporationValidator extends CuboidStructureValidator`):
  cuboid **4×3×4 min to 4×18×4 max** (static MIN/MAX, .java 25-26);
  exactly one controller (`foundController` conflict fail); frame =
  `thermal_evaporation_block`; corners IGNORED, edges INNER. Blocks:
  `thermal_evaporation_block/_controller/_valve` (jar shaped recipes
  over steel/copper/advanced circuit) — none registered in this port.
- **Tanks/process:** input capacity = height ×
  `evaporationFluidPerTank` (64,000 mB/block default) via
  `VariableCapacityFluidTank.input(supplier)`; output capacity =
  `evaporationOutputTankCapacity` (default Integer.MAX_VALUE).
  Tick: environment heat simulation + adjacent heat capacitors,
  `tempMultiplier` from temperature (capped 3000, /300 ×
  `evaporationTempMultiplier` 0.4 × height/18), then
  `updateAndProcess()` with temp-derived requiredTicks/baseline
  suppliers (`lambda$createNewCachedRecipe$5/$6`). Heat config:
  dissipation 0.02, solarMultiplier 0.2, heatCapacity 100.
- **Pin surfaces absent (SDK grep this gate):** `multiblock` — 0 hits
  in `ports/_shared/sdk/7ec3f5b/crates/**` + `surface.json` (no
  formation protocol/validator/controller state); heat — 0 hits for
  HeatCapacitor (no heat capability or temperature route); brine —
  no such fluid registered (port runtime: "brine has no fluid in
  this game"). Present but insufficient alone: fixed-capacity
  `horizon:fluids` tanks, chemical push/pull, per-tick fluid
  semantics. No in-port multiblock precedent (grep: 0 hits).

### Verdicts (coverage — every family this slice gates)

| family | status | proof |
|---|---|---|
| tower blocks (block/controller/valve) + recipes | **blocked(multiblock-formation-api)** | gate verdict; SDK grep 0 multiblock surfaces; blocks unregistered |
| formation (4×3×4..4×18×4 cuboid, single controller) | **blocked(multiblock-formation-api)** | `EvaporationValidator` cites above; no formation/controller-state surface at pin |
| brine fluid + evaporating recipe (10 water → 1 brine) | **blocked(brine-fluid)** | jar `recipe/evaporating/brine.json`; no brine fluid registered/resolvable in this port |
| heat drive (biome/solar/lava capacitors, tempMultiplier) | **blocked(heat)** | `EvaporationMultiblockData` tick + GeneralConfig evaporation defaults; SDK grep 0 heat surfaces |
| variable-capacity tanks (height × 64,000 input) | **blocked(multiblock-formation-api)** | `VariableCapacityFluidTank` height supplier; a fixed ModFluidTanks declaration cannot express it |
| 0.2.40 package unchanged (audit-only close) | **tested** | sha256 re-measured `b235785396f2db8c5493a7c722cf1e08fea12ec3235f8cb543b5b1db7504636e` (390,457 B), identical before/after — no src/content touched this slice; verify-package + both gates rerun green (below) |

### The ladder (audit-only close)

| Step | Command | Result |
|---|---|---|
| gate (jar + pin greps) | `javap` on tower/validator/config classes + SDK surface greps | verdict above (`slice41-gate-verdict.log`) |
| unchanged proof | `sha256sum ports/mekanism/mekanism.hmod` | `b235785396f2db8c5493a7c722cf1e08fea12ec3235f8cb543b5b1db7504636e`, 390,457 B = published 0.2.40 bytes |
| package gate | `python3 ports/tools/verify-sdk-package.py mekanism` | **1/1**, exit 0 (`slice41-verify-package.log`) |
| gates | `check-slice.py mekanism --strict`; `check-e2e-logs.py mekanism + mekanism-e2e --strict`; `check-skills.py --notes` | all exit 0 (below in report) |

No builds/tests/e2e ran this slice: with no surface to land against,
re-running the 0.2.40 ladder would only re-prove unchanged bytes;
the unchanged-proof sha + package gate + fresh slice/log gates are
the brief's audit-close acceptance.

### `## Upstream defects fixed`

None. The brief's brine→dirty-water+salt/FE assertion was a
brief-side misdescription of the jar tower (water→brine, heat-driven,
no FE, no salt), corrected by the artefact at the gate and recorded
here rather than implemented as briefed.

### Deviations this slice records

- **Audit-only close.** Formation scan + height-variable tanks +
  heat simulation is a new deep-tier subsystem, not a minimal
  machines slice on existing Parts; the brief's audit-only fallback
  applies verbatim. Revisit when the pin gains a multiblock/
  formation surface (re-gate `blocked(multiblock-formation-api)`,
  `blocked(heat)`, `blocked(brine-fluid)` at that pin first).

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

### `## Next slice`

**Family:** the Digital Miner — FINDINGS item 7's remaining deep-tier
machine (block + turtle-like mining arm: config screen, ore
whitelist/blacklist, silk-touch/fortune/enchant handling, energy per
block broken). **Why it fits the tier:** deep, but gated first per
the parity rule exactly as slices 40-41: jar semantics per part
(mining rule, energy/block, job-state machine) against pin surfaces
(block-entity tick + block break/place helpers + energy buffer),
with any absent surface recorded `blocked(<symbol>)` precise rather
than faked. **In-game assertion:** a placed Digital Miner with a
parsed ore whitelist breaks exactly its target ore blocks in its
radius/window spending the jar FE/block (buffer before/after parsed),
a non-whitelisted block beside it untouched, and a
`SELFTEST=digital-miner` flip must fail. Behind it: GUI/config/
side-config family (FINDINGS items 5-6).

## Slice 42 — the Digital Miner's whitelist mining core (0.2.41, 2026-12-15)

### The scope authority, quoted

Slice 41's *Next slice* above: the Digital Miner, FINDINGS item 7's
remaining deep-tier machine, gated first per part exactly as slices
40-41 — jar semantics (mining rule, energy/block, job-state machine,
whitelist/blacklist, silk-touch) against pin surfaces, absent
surfaces `blocked(<symbol>)` precise rather than faked.

### Gate first (jar + pin, logged before any code)

Jar (`slice42-gate-*.log`, verdict `slice42-gate-verdict.log`):
`TileEntityDigitalMiner` (69 KB class) extends `TileEntityMekanism`;
`MinerEnergyContainer extends MachineEnergyContainer` (storage from
`StorageConfig.digitalMiner` = **50,000**, base usage from
`UsageConfig.digitalMiner` = **1,000**). `minerEnergyPerTick` =
`getEnergyPerTick` (the slice-22 formula) × `minerSilkMultiplier`
(default **12**) when silk-touch is on. `DEFAULT_RADIUS = 10`,
`minerMaxRadius` default **32**, `minerTicksPerMine` default **80**
(`delayLength` from config in the constructor). The job machine:
`ThreadMinerSearch` scans asynchronously into an `oresToMine`
chunk→BitSet queue; `tryMineBlock` pops targets (descending index),
`getOffsetForIndex(start, index, diameter)` walks x fastest, then y,
then z (`diameter = 2·radius+1`, start = (x−radius, minY, z−radius));
skips air and the `MINER_BLACKLIST` tag (jar values `[]`); asks the
enabled `MinerFilter`s (whitelist/blacklist/inverse forms);
`getDrops` rolls loot with a **fresh fully-charged Atomic
Disassembler** tool (+ SILK_TOUCH enchant iff the silk toggle is on;
no fortune anywhere); `canInsert(drops)` simulates the output
inventory; only then breaks (`setReplace` places the inverse
replacement when configured) and routes drops to inventory/eject/
overflow. There is no fortune toggle in the jar miner.

Pin `7ec3f5b` surfaces: BE tick + saved compound + payload slots
**PRESENT**; BE-driven break **PRESENT** —
`LevelRef::destroy_block(host, pos, drop, tool, collect)` +
`LevelRef::block_drops` preview (actuallyadditions' digger/
breakerplacer prove the route in-port, incl. the registrar
`item_key` tool pattern); energy insert-only buffer **PRESENT**;
level height bounds **PRESENT** (`LevelRef::height`);
enchantment application to a constructed stack **ABSENT** as a
proven surface (EI applies enchantments event-side via
`GetEnchantmentLevelEvent`, not stack-side) →
`blocked(enchantment-application)` for silk-touch. Chunk-loader
tickets exist in the surface but the thread-searcher/chunk-load job
is out of the minimal subset (recorded deviation below).

### What the slice ships (minimal whitelist core)

- `runtime` miner rules (+6 tests; TDD red first,
  `slice42-unit-red-forwarded.log`: errors, constants missing,
  EXIT:101 forwarded): `miner_offset` (jar index mapping),
  `miner_radius_clamped` (1..=32), `miner_matches` (exact-id),
  `miner_should_attempt` (80-tick cadence edges),
  `miner_drops_fit` / `miner_insert_drops` (merge-or-empty simulate
  + leftover split).
- `MinerPart` tick: counter increments per tick; on the attempt tick
  it scans its cylinder (radius around the block, full level height)
  in jar index order from its saved cursor (synchronous subset
  replacing the thread searcher), previews the first whitelisted
  block's drops with a plain netherite pickaxe tool, and — drops fit
  the nine output slots and buffer ≥ **1,000 FE** — breaks it,
  spends exactly 1,000 FE, inserts drops (leftovers spawn at the
  mined block), advances the cursor. No whitelist / no energy / no
  room / destroy refused: nothing spent, cursor holds at the target.
- Block + BE + 50,000 FE insert-only buffer + 9-slot output container
  (no menu), jar art carried by `tools/carry_digitalminer.py`, jar
  blockstate authored to the barrel template's facing×open over the
  idle model, self-drop loot, stand-in shaped recipe on the jar
  pattern, lang + creative-tab + pickaxe-tag entries.
- `/mekanism miner whitelist add|remove|clear|list` and
  `/mekanism miner radius <n>` commands (the mode/upgrade harness
  precedent for upstream's config screen), saved on the BE as
  `miner_whitelist` / `miner_radius` / `miner_counter` /
  `miner_cursor`; `/mekanism info` reports buffer, counter, radius,
  whitelist and first output.

### Coverage — every family this slice ships

| family | status | proof |
|---|---|---|
| placed miner parsed state (radius 2 + whitelist readback) | **tested** | `miner: radius set to 2`, whitelist adds parsed, list readback `radius 2 whitelist 2 [minecraft:iron_ore, minecraft:gold_ore]`, B `radius 10 whitelist 0 []`, info line agrees (`e2e-slice42-digitalminer.log` S1) |
| breaks exactly whitelisted ores at 1,000 FE/block, drops in slots | **tested** | after mining: iron(2,64,0)=`minecraft:air`, gold(0,64,2)=`minecraft:air`, buffer 5,000→3,000 parsed, saved Items `[{raw_iron x1 Slot 0}, {raw_gold x1 Slot 1}]` (same leg, S2) |
| non-whitelisted neighbours untouched | **tested** | diamond(1,64,1)=`minecraft:diamond_ore`, stone(0,64,-2)=`minecraft:stone` after mining (same leg, S2) |
| empty-whitelist miner makes nothing | **tested** | B's iron ore still stands, buffer untouched 5,000, whitelist empty parsed (same leg, S3) |
| the counterfactual can fail | **tested** | `SELFTEST=digital-miner` expects B to have mined -> FAIL + EXIT:1 naming observed block `minecraft:iron_ore`, buffer 5000 of 5000 (`e2e-slice42-digitalminer-selftest.log`, forwarded far-side, EXPORT_BUILD_EXIT:0) |
| silk-touch | **blocked(enchantment-application)** | gate verdict; no proven stack-enchant construction surface |
| fortune | **not applicable (jar)** | jar miner has no fortune toggle; fresh disassembler per mine |
| thread searcher / chunk loading / eject+overflow / replacement placement / MinerFilter tags+inverse / upgrades | **not ported (subset deviations)** | gate verdict scope statement |
| upgrades + bounded energy legs unchanged on these bytes | **tested** | `e2e-slice42-fluidupgrades.log` PASS + EXIT:0 (149t/712, 74t/356, denominators parsed) and condensentrator/separator/infuser/oxidizer/dissolution/crystallizer/washer/factory/gas/smelter/tablet legs each PASS + EXIT:0 on the 0.2.41 bytes (forwarded far-side via ensure-export) |

### The ladder (pin `7ec3f5b`; queue-checked placement per step)

The launcher game for every e2e leg below is
`native-7ec3f5b-df1cf0f90519`, built by the **released** launcher
0.2.110 via `launcher-game.sh build mekanism --rebuild`
(calls-tolerant; the pin-built override was not needed), `Compiling
mekanism (1 of 1)` (`slice42-launcher-build-released2.log`). The
main leg's first attempt ran on pre-fix bytes (scan-mapping defect,
rename-preserved) — all leg rows below are the final-bytes runs.

| Step | Command | Result |
|---|---|---|
| runtime tests (RED) | `cargo test --offline` on the miner tests before the rules existed | **errors** (constants/functions missing), EXIT:101 forwarded (`slice42-unit-red-forwarded.log`) |
| tests / lints / format | `cargo test --offline`, `cargo clippy --all-targets --offline -- -D warnings`, `cargo fmt --check` (forwarded, BUILD_LOCAL unset) | **223 passed** (was 217), clippy exit 0, fmt clean after hand-applying the wraps its first diff named (10 hunks: imports + test/code wraps; `slice42-fmt-forwarded.log` exit 1, `slice42-fmt-forwarded2.log` exit 0 with 0 diffs) |
| recipe tables / census | `tools/slice20-checks.sh` forwarded (step `probe`) | green EXIT:0 — 47 declared blocks in pickaxe tag with loot (`slice42-recipe-tables-forwarded.log`) |
| package, twice | `rm -f Cargo.lock && cargo horizon-mod build` forwarded (×2 pre-fix at 406,246 B `86929488…`, superseded by the scan-fix rebuild ×2 at 406,434 B) | **406,434 B**, byte-identical twice on final bytes (`slice42-build2.log`, `slice42-build-second2.log`, `slice42-reproducible.txt`: CMP_IDENTICAL) |
| registry check | forwarded (step `check`, at-pin `HORIZON_SDK_BASE` = `sdk/7ec3f5b/channel`) | exit 0 on final bytes (`slice42-check-forwarded2.log`: `0.2.41`, 406,434 B sha256 `8b8df362…`, format pin `7ec3f5b46c…`) |
| fits, the pin | forwarded (step `check`, at-pin with `HORIZON_SDK_BASE`) | `7ec3f5b made for`, FITS_EXIT:0 (`slice42-fits-forwarded2.log`) |
| package gate | `python3 ports/tools/verify-sdk-package.py mekanism` | **1/1**, exit 0, runtime byte-identical (`slice42-verify-package.log`) |
| launcher build | forwarded attempt EXIT:7 (remote Nightly not 7ec3f5b, `slice42-launcher-build-forwarded.log`), then released launcher 0.2.110 scoped-local (×2: pre-fix `native-7ec3f5b-e592e9eb5c24`, final bytes `native-7ec3f5b-df1cf0f90519` in `slice42-launcher-build-released2.log`) | mekanism 0.2.41 compiled 1 of 1, LAUNCHER_EXIT:0 both builds (no override used) |
| digital-miner leg | `tools/e2e-digitalminer.sh` (forwarded attempts logged — EXPORT_BUILD_EXIT:7 pre-fix and on final bytes; attempt 1 on pre-fix bytes failed the scan (ore unmined), rename-preserved `slice42-e2e-digitalminer-attempt1.log.stale`, scan-mapping fix in `MinerPart`) | **PASS + EXIT:0** on final bytes (`e2e-slice42-digitalminer.log`) |
| digital-miner counterfactual | `SELFTEST=digital-miner` (forwarded far-side on final bytes after the runner fix, EXPORT_BUILD_EXIT:0) | **FAIL + EXIT:1** (`e2e-slice42-digitalminer-selftest.log`) |
| upgrades + bounded energy legs | `tools/e2e-fluidupgrades.sh`, `tools/e2e-energycondensentrator.sh`, `tools/e2e-energyseparator.sh`, `tools/e2e-energyinfuser.sh`, `tools/e2e-energioxidizer.sh`, `tools/e2e-energydissolution.sh`, `tools/e2e-energycrystal.sh`, `tools/e2e-energyfluid.sh`, `tools/e2e-energyfactory.sh`, `tools/e2e-energyslotgas.sh`, `tools/e2e-energyslot.sh`, `tools/e2e-energytablet.sh` (forwarded far-side via ensure-export after the mid-slice orchestrator placement correction; the three gas/smelter/tablet legs' slot wrappers exited 2 on pull-back noise with PASS + EXIT:0 leg lines intact) | all **PASS + EXIT:0** on the 0.2.41 bytes (`e2e-slice42-*.log`, mirrored in `ports/_shared/evidence/mekanism-e2e/`) |

Placement note: every compile step forwarded with `BUILD_LOCAL`
unset after the queue check (local slots saturated, waiting list
non-trivial; remote 8 slots). The launcher build ran released-first
scoped-local (forwarded EXIT:7 logged; released 0.2.110 accepted the
SDK — no override needed). E2E legs: forwarded attempts logged per
exact leg (EXPORT_BUILD_EXIT:7, remote Nightly unsynced — the known
far-side gap), then scoped-local on the released export.

### `## Upstream defects fixed`

None found in the artefact. The jar miner's semantics (thread
searcher, filter manager, silk multiplier, replacement placement)
are upstream's own; the subset deviations below are scope, recorded
rather than corrected.

### Deviations this slice records

- **Synchronous scan for the thread searcher.** Upstream scans on a
  worker thread into a per-chunk queue and loads target chunks; this
  subset scans synchronously in the BE tick from a saved cursor
  (loaded chunks only, ascending jar index order instead of the
  queue's descending pops). Observable only in scan latency/order
  under huge radii, not in which blocks eventually break.
- **Exact-id whitelist.** Upstream's `MinerFilter`s match items and
  tags with inverse mode; this subset matches exact block ids only
  (no inverse, no tag filters), set by command instead of the
  config screen (the mode/upgrade harness precedent, state saved on
  the BE in this port's own keys).
- **No silk-touch.** `blocked(enchantment-application)`: the jar
  enchants a fresh disassembler stack per mine; no proven surface
  here applies enchantments to a constructed stack. Fortune does
  not exist jar-side for the miner (recorded, not a gap).
- **No eject/pull/overflow, no replacement placement, no upgrades.**
  Drops route to the miner's own nine slots only (leftovers spawn at
  the mined block); a full inventory refuses the mine (upstream's
  `canInsert` parity). Upgrades compose upstream
  (`MachineEnergyContainer`) but are out of this minimal subset;
  `supports_upgrades` stays false for the miner.
- **Full-height default window.** The saved window defaults to the
  level's height bounds (upstream's GUI-set minY/maxY fields are not
  carried); radius is the jar's clamped 1..=32.

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

### Changelog (0.2.41) — supersedes 0.2.40

> **0.2.41 — the Digital Miner's whitelist mining core.** A Digital
> Miner block (jar art carried, stand-in recipe on the jar pattern)
> with a 50,000 FE buffer and nine output slots: every 80 ticks it
> scans its cylinder in the jar's index order for the first
> whitelisted block (exact-id whitelist + radius, default 10 clamp
> 32, set by `/mekanism miner` commands and saved on the block
> entity), previews its drops with a plain pickaxe, and breaks it
> for exactly 1,000 FE into its slots when they fit — non-whitelisted
> blocks untouched, an empty whitelist mines nothing. Silk-touch is
> `blocked(enchantment-application)`; the thread searcher, chunk
> loading, eject routes, replacement placement and upgrades are
> recorded subset deviations (gate verdict in notes).
> Proven in game: a parsed whitelist (iron+gold, radius 2) breaks
> exactly the whitelisted ores spending 1,000 FE each (5,000 → 3,000),
> drops in its output slots, non-whitelisted neighbours untouched;
> an empty-whitelist miner beside the same ore makes nothing, and
> SELFTEST=digital-miner fails naming the observed block/buffer.
> Package: **606 entries, 406,434 B**, sha256
> `8b8df36294e08d3efab276ddf626224e5d5129b20b9c7a1ccafe4101ea93239e`;
> at pin `7ec3f5b`; 223 tests, clippy `-D warnings` clean.

### `## Next slice`

**Family:** GUI/config/side-config (FINDINGS items 5-6) — the port's
remaining systems surface: upstream's machine GUIs with side
configuration, redstone control modes and the Configurator, against
the pin's screen/menu/side-config surfaces (gate first per Part:
which screens/side-config states the pin can declare and sync, and
which stay command-only harness precedents like mode/upgrade/miner).
**Why it fits the tier:** machines-shaped, on Parts that already
exist; each screen or side-config state that lands must be asserted
in game (opened screen parsed + a config change taking effect),
not just registered. **In-game assertion:** one machine's side
configuration changed through its real screen path (or the licensed
command fallback where the pin has no screen surface, stated per
Part) gates its fluid/energy/item transfer on that face exactly —
blocked face moves nothing, configured face moves the parsed amount
— and a `SELFTEST=side-config` flip must fail. Behind it: remaining
deep-tier families from the ledger (jetpacks/armour are separate
ports; fusion reactor is MekanismGenerators' campaign).
