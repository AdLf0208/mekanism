# Mekanism — upstream analysis for slices 1–2

Ported from **Mekanism 10.7.19.85** (`mekanism/Mekanism`, **MIT**), the exact
ATM10 jar (`Mekanism-1.21.1-10.7.19.85.jar`, Modrinth SHA-1
`b78945c40cfe7640408f3fd1e44da385a8c8b805`). Behaviour was read from the
upstream **tag `v1.21.1-10.7.19.85`** (commit
`a00109e4856fd38b9c5b3dd7f22ce4a59cd65a80`, 2026-04-10), i.e. the source of the
installed jar, cloned read-only to `ports/_shared/upstream/mekanism`.

Files read (analysis only; the Rust is a clean-room rewrite):

| Area | Files |
|---|---|
| smelter | `common/tile/machine/TileEntityEnergizedSmelter.java`, `common/tile/prefab/TileEntityElectricMachine.java`, `common/tile/prefab/TileEntityProgressMachine.java`, `common/tile/prefab/TileEntityRecipeMachine.java`, `src/api/java/mekanism/api/recipes/cache/{CachedRecipe,CachedRecipeHelper,OneInputCachedRecipe}.java` |
| enrichment chamber (slice 2) | `common/tile/machine/TileEntityEnrichmentChamber.java` (same electric/progress/recipe prefabs), `src/api/java/mekanism/api/recipes/inputs/InputHelper.java`, `src/api/java/mekanism/api/recipes/outputs/OutputHelper.java`, `src/api/java/mekanism/api/recipes/cache/{CachedRecipe,CachedRecipeHelper}.java` |
| energy of a machine | `common/capabilities/energy/MachineEnergyContainer.java`, `common/block/attribute/AttributeEnergy.java`, `common/config/{UsageConfig,StorageConfig}.java` |
| energy cube | `common/tile/TileEntityEnergyCube.java`, `common/block/BlockEnergyCube.java`, `common/capabilities/energy/EnergyCubeEnergyContainer.java`, `common/tier/EnergyCubeTier.java` |
| cable | `common/content/network/transmitter/UniversalCable.java`, `common/tile/transmitter/TileEntityUniversalCable.java`, `common/tier/CableTier.java`, `common/util/CableUtils.java`, `common/content/network/EnergyNetwork.java` |
| recipes | `common/recipe/MekanismRecipeType.java` (`getRecipesUncached`, the `SMELTING` branch), the jar's `data/mekanism/recipe/**` |

## Slice-1 behaviour (upstream truth)

### Energized Smelter

- **Energy**: usage **50 FE/t** (`UsageConfig.energizedSmelter` default 50),
  buffer **20 000 FE** (`StorageConfig.energizedSmelter`). The buffer's default
  when unset is `usage × 20 × 20` ticks = two operations, which is exactly
  20 000. Input only: a machine's `EnergyContainer` is built with
  `notExternal` as the extract predicate, so nothing can pull energy *out* of
  a machine; insertion is allowed on every side.
- **Speed**: `BASE_TICKS_REQUIRED = 10 * 20 = 200` ticks per operation
  (`TileEntityElectricMachine`). One operation therefore costs
  `200 × 50 = 10 000 FE`.
- **Progress semantics** (`CachedRecipe.process` + `CachedRecipeHelper`):
  - energy is spent **every tick while operating** (`useEnergy(operations)`),
    and one `operatingTicks` is added per tick;
  - at `operatingTicks >= 200` the machine consumes **one input item** and
    produces the recipe output, then resets progress to 0
    (`finishProcessing` → `inputHandler.use` + `outputHandler.handleOutput`);
  - **no energy** (`stored / 50 == 0`): `NOT_ENOUGH_ENERGY`, operations 0 →
    the machine goes inactive and **progress is held** (it is not reset);
  - **no/wrong input** (`mismatchedRecipe()` → operations −1): progress **is
    reset to 0**;
  - **output full**: `NOT_ENOUGH_OUTPUT_SPACE`, operations 0 → progress is
    held, no energy spent (energy is only taken when operations > 0);
  - the input is read with `getRecipeInput` each tick (the ingredient's stack
    size does not matter; one item is consumed per operation).
- **Output**: one `ItemStack` — a stack of the recipe's result, so the count
  is whatever the recipe says (1 for every vanilla smelting recipe).
- **Recipes**: the smelter's recipe type is `mekanism:smelting`, but
  `MekanismRecipeType.getRecipesUncached` **adds every `minecraft:smelting`
  recipe** to that type (synthesised as a one-item-to-item recipe), so the
  Energized Smelter smelts anything a furnace can. The jar ships **no**
  `"type": "mekanism:smelting"` files (verified: 0 matches in
  `data/mekanism/recipe/**`), so in ATM10 its recipe set is exactly the
  furnace smelting set of the pack. The port therefore carries the **26.3
  vanilla smelting table** (73 recipe files, generated into
  `mixins/mekanism/smelting.rs` by `tools/gen_smelting.py`).
- **Slots**: input, output and an energy slot (a battery item charges the
  machine). The energy slot is out of slice 1 (no item energy in the ATM10
  jar's basic tier here); the menu is the vanilla furnace menu with 3 slots:
  slot 0 input, slot 1 unused (was the fuel slot), slot 2 output.

### Basic Energy Cube

- **Storage 4 000 000 FE**, **output/transfer 4 000 FE/t** (`EnergyCubeTier`
  `BASIC(4_000_000, 4_000)`). Both insert and extract are unlimited from
  automation (the tier rate only limits the internal item-charging path), so
  the port caps one call at the tier rate (4 000) — a documented deviation
  that keeps the buffer inside `i32` and matches the cable tier.
- The cube **does not tick**: it is storage only.
- Right-click opens a GUI (energy gauge); the port exposes the amount through
  `/mekanism info` instead (no custom screen in slice 1).

### Basic Universal Cable

- A cable is a **buffered transmitter**: `BasicEnergyContainer` with capacity
  = `CableTier.BASIC.getCableCapacity()` = **8 000**; the buffer is the
  cable's throughput. `pullFromAcceptors` pulls up to
  `min(capacity, needed)` from every side whose connection type is PULL, and
  `EnergyNetwork` emits the buffer to the non-pull acceptors each tick.
- Cables connect to each other into one network whose capacity is the sum of
  the cable buffers, so a line relays up to 8 000 FE/t per cable and the
  network's stored energy is shared.
- The port keeps a **per-cable 8 000 buffer** and, on the cable's own block
  entity tick, **pulls from every adjacent energy provider and pushes into
  every adjacent acceptor** (both capped by the 8 000 buffer). A line of
  cables therefore relays hop by hop (up to N hops per tick when the game
  ticks them in order), not as one instantaneous network — a documented
  deviation from the shared `EnergyNetwork` buffer.
- Redstone control, side configuration, connection visuals and the
  `Configurator` are out of slice 1.

### Enrichment Chamber (slice 2)

- **Energy**: usage **50 FE/t** (`UsageConfig.enrichmentChamber`, default 50),
  buffer **20 000 FE** (`StorageConfig.enrichmentChamber`, default 20 000).
  Like every machine its `EnergyContainer` only takes energy (the extract
  predicate is `notExternal`), so nothing can pull energy out of it.
- **Speed**: `BASE_TICKS_REQUIRED = 10 * 20 = 200` ticks
  (`TileEntityElectricMachine`, the same base the smelter uses), so one
  operation costs `200 × 50 = 10 000 FE`.
- **Recipe type**: `mekanism:enriching` (`MekanismRecipeType.ENRICHING`,
  `ItemStackToItemStackRecipe`), **not** the smelter's type and with no
  vanilla recipes added (unlike `SMELTING`, `getRecipesUncached` adds nothing
  to `ENRICHING`).
- **Input count matters**: `InputHelper.use(recipeInput, operations)` shrinks
  the slot by `recipeInput.getCount() * operations`, and
  `calculateOperationsCanSupport` divides the stack by that count; too few
  items is `NOT_ENOUGH_INPUT`, which **resets the progress** (it does not hold
  it). The raw-ore recipes take **3** items per operation, everything else 1.
- **Progress/output semantics**: the same `CachedRecipe` code path as the
  smelter (energy per operating tick, one `operatingTicks` step, consume and
  produce at 200; hold on no energy or no output room; reset on a mismatched
  recipe or too few items).
- **Recipes** (jar `data/mekanism/recipe/`, all `mekanism:enriching`):
  - ore → dust: `processing/<material>/dust/from_ore.json`, input
    `#c:ores/<material>` ×1, output **2** dust (iron, gold, copper; also
    osmium/tin/lead/uranium, whose items this slice does not register);
  - raw ore: `from_raw_ore.json`, `#c:raw_materials/<material>` ×**3** →
    **4** dust;
  - raw block: `from_raw_block.json`, `#c:storage_blocks/raw_<material>` ×1 →
    **12** dust;
  - vanilla-item enrichings: `#c:ores/coal` → 2 coal, diamond → 2,
    emerald → 2, lapis → 12, quartz → 2, redstone → 12,
    `#c:ores/netherite_scrap` (ancient debris) → 2 scrap;
  - conversions with only vanilla items: `#c:gravels` → flint,
    `#c:sands` → gravel, `#c:gunpowders` → flint (the port carries these
    three as well, since both sides exist).
  - **Tags**: the pack's `c:` tags hold modded members the port does not
    register, so `tools/gen_enriching.py` expands each tag to the members
    26.3 has and drops a row whose output the port does not register
    (dusts/dyes/`enriched_*`/`salt`/`string`/`hdpe`).
- **Dusts → ingots**: the jar's `processing/<material>/ingot/from_dust_smelting.json`
  are plain `minecraft:smelting` recipes (dust → 1 ingot, 200 ticks), so they
  belong to the smelter's recipe set, not the chamber's; the port adds the
  three it carries (iron, gold, copper) to its smelting lookup.
- **Block**: `BlockFactoryMachine`, hardness 3.5 / resistance 16 (the machine
  family's numbers the smelter also uses), the upstream `facing`/`active`
  states (the port's barrel template has `facing`/`open`, so it keeps the
  idle front — the same deviation the smelter records), and the carried
  `machine` model with the chamber's own textures (front, front_active, left,
  right, back, top, bottom).
- **Menu**: the same three slots as the smelter (input 0, unused 1, output 2)
  shown through the vanilla furnace menu; upstream's own screen is out of
  scope.

## Horizon API at the pin (corrects ARCHITECTURE.md §3's note)

`ARCHITECTURE.md` §3 records "there is no FE hook yet". At the campaign pin
`1d63e0a5` that is **no longer true** — API **142**
(`docs/native-mods.md:1194`) adds:

- `native_block_entity_energy(block, &mut Option<ModEnergyBuffer>)` — declare a
  block entity's energy buffer (`capacity`, `max_insert`, `max_extract`,
  insert/extract faces); the amount is the int **`energy`** in the entity's
  saved compound, exactly the "energy in the BE's NBT" shape the architecture
  ruling wants, so the amount survives a save and the block's own tick reads
  it;
- `native_energy(dimension, pos, face)`, `native_energy_insert(pos, face,
  amount, simulate)`, `native_energy_extract(dimension, pos, face, amount,
  simulate)`, `native_move_energy(...)` (`crates/horizon-client/src/game/
  machines/native_energy.rs`).

The port uses it for the buffer declaration and for the cable's cross-block
moves; the cable's own buffer is read and written through the `&mut
ModBlockEntity` its tick receives, because the engine takes a ticking block
entity out of the world (`native_energy_at` returns `None` for it,
`native_energy.rs:71-79`). This is a *capability the campaign note did not
know about*, not a change of shape: the energy still lives in the block
entity's NBT and the cable still balances it on its own tick.

## Next slices (planned gap list)

1. ~~**The four missing crystals**~~ — **done in slice 10** (`crystal_{lead,osmium,tin,uranium}`, the
   four crystallizing rows now run). The washer's slurries all continue into a crystal and a shard
   (slice 11) and the four metals' ore chain closes through clump → dirty dust → dust → ingot (slice
   12); the whole smelting table is swept (slice 13). Next: **the storage-block and nugget family for
   the four metals** (`processing/<m>/storage_blocks/from_ingots.json`, `nugget/from_ingot.json`,
   `ingot/from_block.json`, `ingot/from_nuggets.json` in the jar, plus the `c:storage_blocks/<m>` art)
   — block-entity-free content with loot tables and shaped/shapeless recipes.
2. **Ore-processing chain, remaining**: the **Osmium Compressor** (needs osmium and a refined-ingot
   chain), the **Chemical Dissolution Chamber** (needs sulfuric acid + an ore-shard family) and the
   **Chemical Oxidizer** (item → gas). The dissolution chamber is the one the brief allowed as a
   stretch and is the next real machine; it needs `mekanism:sulfuric_acid` (already a registered
   chemical) plus a per-material ore → slurry table.
3. **Factories, higher tiers and the rest of the family**: advanced/elite/ultimate factories, the
   creative cube, the advanced cables' tiers.
4. **Tiers**: advanced/elite/ultimate energy cubes and cables (same code, different constants — a tier
   table).
5. **Config and upgrades**: `config/mekanism/…` usage/storage values, speed/energy upgrades
   (`ticksRequired`, `energyPerTick` multipliers — done slices 22/40 for the composing
   machines), redstone control — crystallizer done (slice 45: disabled/high/low/pulse saved
   per BE, neighbour signal read per tick via `has_neighbor_signal`, operation holds frozen
   while inactive; other machines pending), side configuration — washer fluid faces (slice
   43) plus crystallizer chemical faces and separator/condensentrator gas faces (slice 44:
   saved per-face config via `/mekanism side` commands, side-aware per-BE handlers gating
   external transfers) and smelter item faces (slice 45: per-BE ITEMS handler ahead of the
   game provider; other item machines still static container faces), the
   Configurator (**blocked(configurator-item)**, slice 43), ejector (not ported).
6. **GUI/screen**: Mekanism's own machine GUIs, energy gauges; the pin's vanilla furnace menu stands in
   for the item machines. Custom screens **blocked(custom-screen)** at pin 7ec3f5b (slice 43
   gate: only vanilla container menus open; no custom menu/screen/packet surface) — config
   state lands via commands instead (mode/upgrade/miner/side precedents).
7. **Machines that need new capabilities or resources**: Metallurgic Infuser (done, slice 24),
   Electrolytic Separator (done, slice 18), Thermal Evaporation Tower — **blocked** at pin
   7ec3f5b (slice 41 audit-only close: `blocked(multiblock-formation-api)`,
   `blocked(heat)`, `blocked(brine-fluid)` — jar tower is water→brine heat multiblock
   4×3×4..4×18×4, no FE/salt; pin has no multiblock/heat surfaces), Digital Miner — whitelist
   mining core done (slice 42: saved exact-id whitelist + radius, 80-tick attempts,
   1,000 FE/block, nine output slots; silk-touch `blocked(enchantment-application)`,
   thread searcher/chunk-loading/eject/replacement/upgrades subset deviations).
8. **Deep tier**: jetpack/armour (`Mekanism Tools`), teleporters, the Digital Miner's renderer, the
   fusion reactor (Mekanism Generators), multiblocks; all out of scope here.
9. **Item energy**: the energy tablet and the machine energy slot need `native_item_energy_buffer`
   (API 307) plus a battery item. Done in slices 29–35: the tablet answers
   `horizon:item_energy` (1,000,000 FE, 5,000 a call), the three item
   machines drain a tablet in slot 1 on tick (slice 30), and the gas
   machines and the Metallurgic Infuser drain theirs the same way, gated
   on the operation's gas or infuse chemical being present that tick
   (slice 31). The factories drain theirs the same way — the energy slot
   after the process slots, one top-up a tick for the shared buffer,
   gated on any process being able to spend (slice 32). The Chemical
   Washer drains its energy slot the same way (slice 33: the one slot
   this port draws for it, gated on water and a rowed dirty slurry).
   The Chemical Crystallizer drains its the same way (slice 34: the
   energy slot appended after its output slot at container.1, upstream
   index 2 after its chemical-fill slot, gated on a rowed clean slurry
   at the operation's 200 units and output room; its own 200-tick
   operation at 400 FE/t is the jar's figure, not a port invention).
   The Chemical Dissolution Chamber drains its the same way (slice 35:
   the energy slot appended after its ore slot at container.1, upstream
   index 3 after its gas-fill, input and drain slots, gated on a rowed
   ore, its acid tank holding the remaining ticks' acid spend — one
   whole operation's spend, `acid_per_tick` x 100 ticks, at progress 0 —
   and output room; its own 100-tick operation at 400 FE/t is the jar's
   figure, re-derived at the gate).
   The Chemical Oxidizer drains its the same way (slice 36:
   the energy slot appended after its sulfur slot at container.1, upstream
   index 2 after its input and drain slots, gated on a rowed sulfur dust
   and room for the whole 100-unit SO2 batch — the gas is made only at the
   finish, so no per-tick lockstep; its own 100-tick operation at 200 FE/t
   (20,000 FE) and 80,000 FE buffer are the jar's figures, re-derived at
   the gate).
   The Chemical Infuser drains its the same way (slice 37:
   the energy slot appended at container.0, upstream index 3 after its
   two chemical-fill slots and its centre drain slot — the centre slot
   is a drain, not an item slot — gated on a row's two gases in its side
   tanks or peeked at a neighbour and centre room for the whole output;
   its own 1-tick operation at 200 FE/t (200 FE) and 80,000 FE buffer
   are the jar's figures, re-derived at the gate).
   The Electrolytic Separator drains its the same way (slice 38:
   the energy slot appended at container.0, upstream index 3 after its
   fluid-fill slot and its two chemical-drain slots, gated on a rowed
   fluid at the row amount and room for both whole gas batches; its
   own 1-tick operation at 400 FE/t (2 x the hydrogen fuel density,
   no UsageConfig entry) and 160,000 FE buffer are the jar's figures,
   re-derived at the gate).
   The rotary Condensentrator drains its the same way (slice 39:
   the energy slot appended at container.0, upstream index 4 after its
   mode-flipping gas and fluid slots, gated mode-aware on a rowed
   input at the row amount and room for the whole output batch in the
   direction its mode runs; its own 1-tick operation at 50 FE/t
   (50 FE) and 20,000 FE buffer are the jar's figures, re-derived at
   the gate).
   **Item 9 is closed**: every machine this port ships now drains its
   energy slot behind its own can-work checks.

Done since this list was written: the Purification Chamber (slice 6), the five basic factories
(slice 7), the Chemical Washer (slice 8), the Chemical Crystallizer (slice 9), the four missing
crystals (slice 10), the crystal → shard leg (slice 11), the four metals' ore chain with the first
enriching sweep (slice 12), and the smelting sweep plus the four ingot → dust rows (slice 13).

## Slice boundary (what this port ships, slices 1–2)

- `.hmod`: `mekanism:energized_smelter`, `mekanism:enrichment_chamber`,
  `mekanism:basic_energy_cube`, `mekanism:basic_universal_cable` and the
  `mekanism:dust_{iron,gold,copper}` items — block/item declarations, carried
  models/textures/blockstates/lang, the vanilla-shaped self-drop loot tables,
  the upstream crafting recipes (carried as-is; their Mekanism ingredients do
  not exist yet, recorded as a gap), a creative tab.
- `.hnmod`: the four block entities, both machines' energy + progress + slots
  and furnace menu, the cube's 4 M FE buffer, the cable's 8 000 FE/t transfer,
  and `/mekanism info|energy|progress`.
- Unit-tested pure core: `process_tick` (the shared machine operation),
  `cable_plan`, energy clamping, the smelting and enriching tables.

## Slice 4 — the chemical capability (upstream analysis)

Read for this slice (analysis only; the Rust is a clean-room rewrite):

| Area | Files |
|---|---|
| the tank | `common/tile/TileEntityChemicalTank.java`, `common/tier/ChemicalTankTier.java`, `common/capabilities/chemical/ChemicalTankChemicalTank.java`, `common/registries/MekanismBlockTypes.java` (`createChemicalTank`, `createMachine`) |
| the chemical registry | `common/registries/MekanismChemicals.java` (the 32 named chemicals), `common/ChemicalConstants.java` |
| the stack's saved shape | `src/api/java/mekanism/api/chemical/ChemicalStack.java` (`MAP_CODEC`: `{id, amount}`), `common/attachments/containers/chemical/AttachedChemicals.java` (`mekanism:chemicals`, a list of tanks) |
| the item | `common/item/ItemGaugeDropper.java`, `common/config/GearConfig.java` (`gaugeDropperCapacity`, `gaugeDroppedTransferRate`), `common/attachments/containers/chemical/ComponentBackedChemicalTank.java` |
| the capability | `common/capabilities/Capabilities.java` (`Capabilities.CHEMICAL`, block and item), `src/api/java/mekanism/api/chemical/IChemicalHandler.java` |

Numbers carried: tank **64,000** units (`ChemicalTankTier.BASIC`: 64 × `BUCKET_VOLUME`) and
**1,000/t** out (the port ships no ejector, so the tier's output rate is not used yet);
gauge dropper **16,000** capacity and **250** per call (`GearConfig` defaults); tank block
hardness **3.5** / resistance **16** with **no `active` and no `facing` state**
(`createMachine` minus `AttributeStateActive`); the tank's shape is a **custom inset**
(`BlockShapes.CHEMICAL_TANK`) the port does not carry.

Where the rewrite differs (and why):

- upstream's tanks are `IChemicalTank` objects inside the block entity with a holder per
  side; the port keeps the one tank in the block entity's **saved compound** and answers the
  capability from it, which is the SDK's own fixture shape (`test:chemical`) and survives a
  save because `merge_data` marks the chunk;
- the gauge dropper's payload is upstream's **attachment** (`mekanism:chemicals`, a list of
  stacks) with a fluid tank beside it; the port stores one chemical in the **item component**
  `mekanism:chemical` as `{id, amount}` (the stack's own codec shape) — one tank, no fluid
  side, which is this slice's scope;
- the chemicals are ids only: upstream registers each as a `Chemical` with a texture, a tint
  and (for gases) a bucket-like item; the port carries the names for validation and ships no
  chemical item.

Refinement of "Next slices" 1 and 6: the **gas capability they were blocked on now exists**
(`mekanism:chemical`), so the Purification Chamber, Ore Washer and Chemical Injection Chamber
are unblocked on the capability and blocked only on their own machines and on the chemicals as
items; the Metallurgic Infuser and Electrolytic Separator likewise.

## Slice 5 — the Chemical Injection Chamber (upstream analysis)

Read for this slice (analysis only; the Rust is a clean-room rewrite):

| Area | Files |
|---|---|
| the machine | `common/tile/machine/TileEntityChemicalInjectionChamber.java`, `common/tile/prefab/TileEntityAdvancedElectricMachine.java` |
| the per-tick gas | `src/api/java/mekanism/api/recipes/cache/ItemStackConstantChemicalToObjectCachedRecipe.java` (`ChemicalUsageMultiplier.constantUse`), `src/api/java/mekanism/api/recipes/inputs/InputHelper.java` (`getConstantInputHandler`, `ChemicalInputHandler`) |
| the recipe | `src/api/java/mekanism/api/recipes/ItemStackChemicalToItemStackRecipe.java` (`per_tick_usage`), the jar's `data/mekanism/recipe/injecting/**` and `processing/<material>/shard/**` |
| the numbers | `common/config/UsageConfig.java` (`chemicalInjectionChamber`, `400L`), `common/config/StorageConfig.java` (`160_000L, 1`) |
| the block | `common/registries/MekanismBlockTypes.java` (`createMachine`), `assets/mekanism/blockstates/chemical_injection_chamber.json` |

Numbers carried: **400 FE/t** usage, **160,000 FE** storage, the shared **200**-tick operation
(**80,000 FE** each), and the machine's own **210**-unit gas tank (`MAX_GAS`). The gas is spent
**per tick** — `recipe.chemical_input.amount × 1` each tick for 200 ticks — because the jar's
constant-usage multiplier starts at `baseTotalUsage (= ticks required) / remaining ticks = 1` and
that multiplier is then multiplied by the recipe's amount. A gas the recipe does not take, or less
than one tick of it, **holds** the progress (the constant-usage handler overrides `resetProgress` to
`updateOperations(0)`); it does not reset it.

Where the rewrite differs (and why):

- upstream's tank is filled by automation **pushing** into the chemical capability and the machine
  only runs from its buffer; the port keeps the same 210-unit insert-only buffer and lets the machine
  **pull** one tick's gas from an adjacent handler through `mekanism:chemical` — the slice is the
  capability's consumer, and pulling makes the draw exactly `200 × per_tick`;
- `randomizedConsumption` (upstream default `true`, a statistical gas usage) is not modelled: the
  port has no config and spends the deterministic `constantUse` amount — same expected cost;
- the block is the barrel template's `facing`×`open` rather than `facing`×`active` (the other
  machines' recorded deviation); the `_active` model and textures are carried, unused.

Recipe table: the jar's **91** injecting recipes, **72** carried — an item tag expands per member
and a chemical tag is one row naming every member (`mekanism:water_vapor` = water vapour **or**
steam). The **22** skipped are printed by `tools/gen_injecting.py`: `c:bricks/normal`,
`c:gunpowders` (its output `mekanism:dust_sulfur` is not registered), `c:crystals/*`, the
lead/osmium/tin/uranium ore and raw tags, the plutonium pellet, and the `from_crystal` rows — every
one an item or an output this port does not register.

*(Slice 11 later carried the seven `from_crystal` rows: once the port registered the crystals, the
`c:crystals/<material>` tag has this port's `mekanism:crystal_<material>` as its 26.3 member, and the
four missing shards joined iron/gold/copper. The table is **79 rows of 91** now; the 15 skipped are
the two no-member tags, the twelve lead/osmium/tin/uranium ore/raw rows and the plutonium pellet.)*

The slice closes the "injection chamber" half of *Next slices* 1; the purification chamber and ore
washer remain, and the shards → clumps → dirty dust → dust path from here needs exactly those two.

## Slice 8 — the Chemical Washer (upstream analysis)

Read for this slice from the upstream **tag `v1.21.1-10.7.19.85`** (commit
`a00109e4856fd38b9c5b3dd7f22ce4a59cd65a80`), analysis only — the Rust is a clean-room rewrite, and
the jar's own data (`data/mekanism/recipe/processing/*/slurry/clean.json`) is the recipe source:

| Area | Files |
|---|---|
| the machine | `common/tile/machine/TileEntityChemicalWasher.java` |
| the recipe | `src/api/java/mekanism/api/recipes/FluidChemicalToChemicalRecipe.java`, `src/api/java/mekanism/api/recipes/cache/TwoInputCachedRecipe.java`, `CachedRecipe.java`, `CachedRecipeHelper.java`, `inputs/InputHelper.java` |
| the numbers | `common/config/UsageConfig.java` (`chemicalWasher`, `200L`), `common/config/StorageConfig.java` (`chemicalWasher`, `80_000L, 1`) |
| the slurries | `common/registries/MekanismChemicals.java` (`PROCESSED_RESOURCES` → `registerSlurry`), `common/registration/impl/ChemicalDeferredRegister.java`, `common/resource/PrimaryResource.java` |
| the block | `common/registries/MekanismBlockTypes.java`, `assets/mekanism/blockstates/chemical_washer.json`, `assets/mekanism/models/block/chemical_washer.json` |

Numbers carried: usage **200 FE/t**, storage **80,000 FE**, the shared **200**-tick operation
(**40,000 FE**), the water tank **10,000 mB** (`MAX_FLUID = 10 * BUCKET_VOLUME`, `BasicFluidTank.input`
— fill only, and only fluids some washing recipe takes, which is water), and the two slurry tanks of
**10,000** each (`MAX_SLURRY`, `inputModern` in / `output` out). The jar's seven washing rows are
**5 mB of water + 1 unit of a dirty slurry → 1 unit of its clean slurry** for copper, gold, iron,
lead, osmium, tin and uranium; the pack's CraftTweaker script only changes the *uranium* row to 10 mB,
which the port does not apply (no script support), so uranium is 5 mB here — a recorded deviation.

Where the rewrite differs (and why):

- upstream's washer is filled by automation pushing into its tanks; the port ships **no pipes**, so
  the machine **pulls** one operation's dirty slurry from an adjacent `mekanism:chemical` handler —
  the same recorded deviation the injection and purification chambers carry, and it draws only when it
  could complete an operation (the slice-7 gas-sip defect, guarded from the start);
- the water is the **game's own** `horizon:fluids` tank (`ModFluidTanks` + the entity's `fluids`
  list), not a port-defined key: `FluidResource` is one of the SDK's shared resource types, so the
  capability is answerable across packages and the e2e's read names `the game`;
- the four upstream slots (a fluid-container slot, its output, a slurry-output slot and an energy
  slot) are not carried: the tanks are the interface, and `/mekanism fluid read|insert`,
  `/mekanism chemical insert|drain-tank` and `/mekanism info` are the harness's path;
- both inputs are consumed at the operation's **finish** (`TwoInputCachedRecipe` overrides no
  `useResources`), which the port keeps and the persistence phase pins (a mid-operation washer still
  holds its water and slurry);
- the block's model and seven textures are the jar's **own** (28 elements, `cutout`); the jar's block
  has no `active` state at all, so the barrel template's unused `open` state is the only stand-in.

## Slice 9 — the Chemical Crystallizer (upstream analysis)

Read for this slice from the upstream **tag `v1.21.1-10.7.19.85`** (commit
`a00109e4856fd38b9c5b3dd7f22ce4a59cd65a80`), analysis only — the Rust is a clean-room rewrite, and the
jar's own data (`data/mekanism/recipe/processing/*/crystal/from_slurry.json` and
`recipe/crystallizing/*.json`) is the recipe source:

| Area | Files |
|---|---|
| the machine | `common/tile/machine/TileEntityChemicalCrystallizer.java`, `common/tile/prefab/TileEntityProgressMachine.java`, `TileEntityRecipeMachine.java` |
| the recipe | `src/api/java/mekanism/api/recipes/ChemicalCrystallizerRecipe.java`, `recipes/BasicChemicalCrystallizerRecipe.java`, `recipes/cache/OneInputCachedRecipe.java` (`crystallizing`), `recipes/cache/CachedRecipe.java`, `recipes/inputs/InputHelper.java` |
| the numbers | `common/config/UsageConfig.java:68` (`chemicalCrystallizer`, `400L`), `common/config/StorageConfig.java:86` (`160_000L, 1`), `TileEntityChemicalCrystallizer.java:61-62` (`MAX_CHEMICAL`, `BASE_TICKS_REQUIRED`) |
| the tank | `BasicChemicalTank.inputModern(MAX_CHEMICAL, this::containsRecipe, …)` (`:94`) — the predicate that refuses a chemical with no row |
| the block | `common/registries/MekanismBlockTypes.java` (`createMachine`), `assets/mekanism/blockstates/chemical_crystallizer.json` (`facing` only), `assets/mekanism/models/block/chemical_crystallizer.json` (`neoforge:composite`) |

Numbers carried: usage **400 FE/t**, storage **160,000 FE**, the shared **200**-tick operation
(**80,000 FE**, so the buffer holds exactly two), the tank **10,000** units
(`MAX_CHEMICAL = 10 * BUCKET_VOLUME`, insert-only, predicate `containsRecipe`), and the three
`processing/<material>/crystal/from_slurry.json` rows this port can finish —
**200 units of `clean_<m>` → 1 `crystal_<m>`** for copper, gold and iron, the slurry taken at the
operation's finish (`OneInputCachedRecipe.finishProcessing` → `inputHandler.use`).

The jar's ten `mekanism:crystallizing` recipes are: the three ore slurries above, `clean_{lead,osmium,
tin,uranium}` (dropped: those crystal items are not registered), `brine` → `salt` and `lithium` →
`dust_lithium` (dropped: not registered), and `antimatter` → `pellet_antimatter` (dropped). That is
the gap the next slice can close for four of them.

Where the rewrite differs (and why):

- upstream fills the tank through automation and has a **chemical-container input slot**; the port
  ships no pipes and no container slot, so the machine **pulls one operation's slurry** from an
  adjacent `mekanism:chemical` handler — and only when it could finish that operation (the crystal
  fits the output slot), the slice-7 gas-sip guard;
- the energy is the port's `block_energy` (insert-only faces) rather than
  `MachineEnergyContainer.input`, and the item/chemical/energy slot trio is not carried;
- the jar's model is a `neoforge:composite` (cutout + translucent children) and is flattened to one
  `cutout` model by `tools/carry_crystallizer.py`; the glass therefore draws cutout;
- the jar's block has `facing` only (no `active`), so the barrel template's unused `open` state stands
  in and nothing is lost visually beyond the template's shape;
- the shaped recipe uses vanilla stand-ins (obsidian, amethyst, redstone, iron block), the precedent
  of the fifteen earlier ones, because the real ingredients are not registered.

## Slice 10 — the four missing crystals (upstream analysis)

Read for this slice from the upstream **tag `v1.21.1-10.7.19.85`** (commit
`a00109e4856fd38b9c5b3dd7f22ce4a59cd65a80`), analysis only — the Rust stays a clean-room rewrite and
the jar's own data is the recipe source:

| Area | Files |
|---|---|
| the four recipes | `data/mekanism/recipe/processing/{lead,osmium,tin,uranium}/crystal/from_slurry.json` |
| the four items' art | `assets/mekanism/models/item/crystal_<m>.json`, `assets/mekanism/textures/item/crystal_<m>.png` |
| the four names | `assets/mekanism/lang/en_us.json` (`item.mekanism.crystal_<m>`) |
| the tags they belong to | `data/c/tags/item/crystals/<m>.json` (not carried: this port declares no `c:` item tags) |

Numbers carried: `{"amount": 200, "chemical": "mekanism:clean_<m>"}` → `{"count": 1, "id":
"mekanism:crystal_<m>"}` for each of the four, i.e. exactly slice 9's row shape. With them the jar's
ten `mekanism:crystallizing` recipes split as seven carried slurry rows and three dropped non-slurry
rows (`lithium` → `dust_lithium`, `brine` → `salt`, `antimatter` → `pellet_antimatter`), which is
`gen_crystallizing.py`'s `10 / 7 / 3` header.

Where the rewrite differs (and why):

- the crystals are **plain items** (the `minecraft:gunpowder` template, stack 64) with the jar's own
  textures/models — no `mekanism:crystal` component and no custom behaviour, the same deviation
  slice 9 recorded for iron/gold/copper;
- the port does not declare the `c:crystals/<m>` item tags the jar ships, so other mods cannot ask
  for "any lead crystal" by tag here; a later slice would add them with the dusts;
- the enricher leg (`crystal_<m>` → `shard_<m>`, and later `dust_<m>`) is **not** opened, because
  `mekanism:shard_{lead,osmium,tin,uranium}` and `mekanism:dust_{lead,osmium,tin,uranium}` are not
  registered; `gen_enriching.py` keeps dropping those rows (gap 1 after slice 10).

## Slice 11 — the crystal → shard leg (upstream analysis)

Read for this slice from the upstream **tag `v1.21.1-10.7.19.85`** (commit
`a00109e4856fd38b9c5b3dd7f22ce4a59cd65a80`) and from the installed jar
`Mekanism-1.21.1-10.7.19.85.jar` (SHA-1 `b78945c40cfe7640408f3fd1e44da385a8c8b805`) — analysis
only; the Rust is a clean-room rewrite and the recipe source is the jar's data:

- `data/mekanism/recipe/processing/{copper,gold,iron,lead,osmium,tin,uranium}/shard/from_crystal.json`
  — `type: mekanism:injecting`, `item_input: {count: 1, tag: c:crystals/<material>}`,
  `chemical_input: {amount: 1, chemical: mekanism:hydrogen_chloride}`, `per_tick_usage: true`,
  `output: {count: 1, id: mekanism:shard_<material>}`. Seven files, one per washer material — the
  leg upstream runs after the crystallizer (`shard → clump → dirty dust → dust → ingot`);
- `data/c/tags/item/crystals/<material>.json` and `data/mekanism/tags/item/crystals.json` — the tag
  the recipe names; the jar's members are its own crystals;
- `assets/mekanism/{textures/item,models/item}/shard_<material>.*` — the seven shard items' art;
- `item.mekanism.shard_<material>` in `assets/mekanism/lang/en_us.json`;
- `data/mekanism/recipe/processing/<material>/ingot/from_dust_smelting.json` — where the chain would
  end (`mekanism:ingot_lead`, `ingot_osmium`, `ingot_tin`, `ingot_uranium`), which is why the
  optional dust items do not close the leg here.

Behaviour extracted: the operation is the shared `ItemStackChemicalToItemStack` machine — 400 FE/t ×
200 ticks = 80,000 FE, one unit of gas **per tick** through `ChemicalUsageMultiplier.constantUse`
(200 units an operation), the item consumed when the operation finishes, one output stack of one.
No new machine, state or predicate: the crystal is an ordinary input item with a row.

Where the rewrite differs (and why):

- `c:crystals/<material>` is expanded by `tools/gen_injecting.py` to this port's
  `mekanism:crystal_<material>` — the only crystal item the game has here — and the port still does
  not declare the jar's item tags (recorded as a gap in `notes.md`); the machine's table is Rust, so
  gameplay does not depend on the tag;
- the four new shards are plain items on the `minecraft:gunpowder` template (stack 64), the same
  deviation every item in this port records, with `tools/carry_shards.py` carrying their art
  reproducibly;
- the 12 ore/raw injecting rows for lead, osmium, tin and uranium stay out: 26.3 has no such ore.

## Slice 16 — the 12-row dissolution sweep (0.2.15, 2026-11-24)

No upstream analysis: this slice closes the parity gap the dissolution-chamber slice (15) recorded,
`notes.md` *Gaps after slice 15* item 1. The jar's twelve carried dissolution rows — the three
vanilla ores in stone and deepslate form, the three raw ores at three items each, and the three raw
blocks at two acid units a tick — are now each run in a real chamber through `tools/dissolve_sweep.py`,
asserting the item count, the per-tick acid, the declared slurry and amount, the 40,000 FE an
operation and the source tank's exact acid loss. The upstream numbers were already read and pinned
in slice 15 (`TileEntityChemicalDissolutionChamber.java`, `UsageConfig.java:66`,
`StorageConfig.java:82-83` and the jar's `from_ore`/`from_raw_ore`/`from_raw_block.json`); nothing
in them changed.

## Slice 21 — energy cube and cable tiers (0.2.21, 2026-12-11)

Read from the installed jar `Mekanism-1.21.1-10.7.19.85.jar` (SHA-1
`b78945c40cfe7640408f3fd1e44da385a8c8b805`) with `javap` on the tier enums' static initializers
(analysis only; evidence `../_shared/evidence/mekanism/slice21-javap-energycubetier.log` and
`slice21-javap-cabletier.log`):

- `mekanism/common/tier/EnergyCubeTier.class`: `BASIC(4_000_000, 4_000)`,
  `ADVANCED(16_000_000, 16_000)`, `ELITE(64_000_000, 64_000)`, `ULTIMATE(256_000_000, 256_000)`,
  `CREATIVE(Long.MAX_VALUE, Long.MAX_VALUE)` — storage and per-call rate **×4 per tier**.
- `mekanism/common/tier/CableTier.class`: `BASIC(8_000)`, `ADVANCED(128_000)`, `ELITE(1_024_000)`,
  `ULTIMATE(8_192_000)` — buffer **×16 per tier**.

This corrects the ×2/×3 ladder recorded in slice 20's assertion text (8,000,000 / 24,000): measured
from the jar, it wins. Numbers carried: the four cube storages/rates and the four cable buffers
above, as `CUBE_TIERS`/`CABLE_TIERS` in `src/runtime.rs`.

Where the rewrite differs (recorded deviations, unchanged in kind from slice 1):

- a cube's per-call insert/extract is capped at its tier rate (upstream automation is unlimited),
  so a cube→cable hop moves at most the tier rate per tick — measured 16,000 FE a tick for an
  advanced cube, 4,000 for a basic one, under one-tick stepping; a cable charged with its own
  buffer delivers the whole buffer in one tick (128,000 advanced, 8,000 basic);
- the creative cube tier is not ported; higher-tier blocks ship without recipes (their jar recipes
  need unregistered alloy/circuit tiers), as with the earlier machines' recorded stand-in gap;
- cables relay hop by hop through per-cable buffers (slice 1's deviation), now per tier.

This closes *Next slices* item 4. Item 5 (config and upgrades) is next.

## Slice 22 — speed and energy upgrades (0.2.22, 2026-12-11)

Read from the installed jar `Mekanism-1.21.1-10.7.19.85.jar` (SHA-1
`b78945c40cfe7640408f3fd1e44da385a8c8b805`) with `javap` on the upgrade
classes and `MekanismUtils` (analysis only; evidence
`../_shared/evidence/mekanism/slice22-javap-*.log`):

- `mekanism/api/Upgrade.class`: SPEED (maxStack **8**) and ENERGY (maxStack
  **8**) come first in the enum, so their saved ordinals are **0 and 1**;
  `saveMap`/`buildMap` write the saved map as the `upgrades` list of
  `{type: ordinal, amount}` compounds. The other kinds are FILTER (1),
  CHEMICAL (8), MUFFLING (1), ANCHOR (1), STONE_GENERATOR (1).
- `mekanism/common/util/MekanismUtils.class`: `fractionUpgrades` is
  `installed / getMax`; `getTicksD` is `base * maxUpgradeMultiplier^(-speedFraction)`
  and `getTicks` truncates it (`MathUtils.clampToInt`, a `d2i` cast, minimum
  1); `getEnergyPerTick` is `ceil(base * maxUpgradeMultiplier^(2*speedFraction -
  energyFraction))` (`ceilToLong`); `getMaxEnergy` is
  `base * maxUpgradeMultiplier^(energyFraction)` truncated (`clampToLong`).
- `mekanism/common/config/GeneralConfig.class`: `maxUpgradeMultiplier`
  defaults to **10** (range 1..2^31-1).
- `mekanism/common/tile/component/TileComponentUpgrade.class`: install goes
  through an upgrade inventory slot over 20 ticks (`UPGRADE_TICKS_REQUIRED`),
  `addUpgrades` installs at most the room to `getMax`, and the supported set
  is the tile's `getSupportedUpgrade()`. Removal is upstream's GUI uninstall.
- The items: `mekanism:upgrade_speed` / `mekanism:upgrade_energy` (lang
  "Speed Upgrade" / "Energy Upgrade"), `item/generated` models over the jar's
  own textures; the recipes are the jar's `G/A#A/G` pattern over
  `c:dusts/{osmium,gold}` (both registered here), `mekanism:alloys/infused`
  (not registered — the port's stand-in is iron, the machine recipes'
  precedent) and `c:glass_blocks/cheap` (glass).

Numbers carried: multiplier 10, caps 8/8, the three formulas above, and the
saved `{type, amount}` list shape. For the smelter (200 ticks, 50 FE/t,
20,000 FE) one Speed Upgrade is 149 ticks at 89 FE/t (13,261 FE an
operation); one Energy Upgrade raises the buffer to 26,670 FE.

Where the rewrite differs (recorded deviations):

- install/remove are `/mekanism upgrade speed|energy [remove]` commands
  (the port's harness precedent for the Configurator's mode toggle): the
  machines draw the vanilla furnace menu, which has no upgrade slot, and the
  factories draw no menu at all. Install takes one item from the main hand
  in the same transaction as the count write; upstream's 20-tick slot delay
  is not modelled. A creative hand gives without losing, as the gauge
  dropper's exchange does.
- the buffer capacity is answered by a per-block-entity energy handler
  reading the saved counts, because the declared buffer's capacity is fixed
  per block; the stored amount stays the saved `energy` int.
- supported here: the three item machines, the two gas machines and the five
  basic factories (the shared operation core). The washer, crystallizer,
  dissolution chamber, oxidizer, infuser, separator and condensentrator keep
  their own per-operation fluid/chemical semantics and are blocked for this
  slice; cubes and cables take none. Gas machines spend their deterministic
  per-tick gas over the (shorter) upgraded tick count; upstream's
  randomized-consumption mean multiplier is the standing recorded deviation.

## Slice 24 — the Metallurgic Infuser and the alloy family (0.2.24, 2026-12-12)

Read from the installed jar `Mekanism-1.21.1-10.7.19.85.jar` (SHA-1
`b78945c40cfe7640408f3fd1e44da385a8c8b805`) with `javap` and its data files
(analysis only; evidence `../_shared/evidence/mekanism/slice24-jar-infuser.log`):

- `mekanism/common/tile/machine/TileEntityMetallurgicInfuser.class`:
  `BASE_TICKS_REQUIRED` **200**, `MAX_INFUSE` **1000** (the infusion tank,
  `BasicChemicalTank` at 1000 units, predicate `containsRecipeBA` over the
  input item), slots infusion-fill / input / output / energy, and the recipe
  cache chosen by `recipe.perTickUsage()`: the jar's rows are all
  `per_tick_usage: false`, so they run `TwoInputCachedRecipe` — both inputs
  consumed **at the finish**, not per tick.
- `UsageConfig.metallurgicInfuser` **50** FE/t and
  `StorageConfig.metallurgicInfuser` **20,000** FE: one operation is
  200 x 50 = **10,000 FE**, buffer two operations — the smelter's numbers.
- The alloy family is three items, not four: `mekanism:alloy_infused`
  (copper ingot + **10** `mekanism:redstone`), `mekanism:alloy_reinforced`
  (infused alloy + **20** `mekanism:diamond`), `mekanism:alloy_atomic`
  (reinforced alloy + **40** `mekanism:refined_obsidian`). There is no basic
  alloy item: `mekanism:alloys/basic` is the tag holding redstone itself, and
  `alloys/infused|reinforced|atomic` chain through `c:alloys/advanced|elite|
  ultimate`. 37 `mekanism:metallurgic_infusing` recipes in all; the 20 this
  port can run are the three alloys and the vanilla conversions (gilded
  blackstone 100 gold, clay/dirt/mossy/sand with bio and fungi), the other 17
  (control circuits, bronze, enriched iron, steel, netherite dust, the
  Biomes We've Gone compat rows) name outputs or inputs this port does not
  register (`tools/gen_metallurgic.py` prints each skip).
- The block: `facing`-only blockstate over its own element model (no `active`
  state), self-drop loot in the jar, and a shaped recipe `IFI/ROR/IFI` over
  iron ingots, a furnace, redstone and an osmium ingot — every ingredient this
  port registers, so the block crafts from the jar's own pattern.

This closes *Next slices* item 7 (the infuser half). Upgrades on it stay
`blocked(process_*_tick upgrade semantics)` — slice 22's shipped verdict,
unchanged — as does every machine GUI/side-config surface.

## Slice 25 — the control-circuit tiers (0.2.25, 2026-12-12)

Read from the installed jar `Mekanism-1.21.1-10.7.19.85.jar` (SHA-1
`b78945c40cfe7640408f3fd1e44da385a8c8b805`; evidence
`../_shared/evidence/mekanism/slice25-jar-circuits.log`):

- `data/mekanism/recipe/control_circuit/basic.json` — osmium ingot (`c:ingots/osmium`)
  + **20** `mekanism:redstone` -> `mekanism:basic_control_circuit`;
- `infused_advanced.json` — basic circuit (`c:circuits/basic`) + **60** redstone ->
  `advanced_control_circuit`; `infused_elite.json` — advanced + **120** diamond ->
  `elite_control_circuit`; `infused_ultimate.json` — elite + **240** refined obsidian ->
  `ultimate_control_circuit`. Every row `per_tick_usage: false`, so each runs on slice
  24's infuser Part unchanged (200 ticks, 50 FE/t, 10,000 FE, both inputs at the finish).
- The shaped paths beside them (`advanced/elite/ultimate.json`, `ACA` over the alloy and
  the previous circuit) are jar recipes this slice does not carry — recorded, not faked.
- The items: `item/generated` models over the jar's own textures, lang
  `item.mekanism.<tier>_control_circuit`, and the `c:circuits/<tier>` tags (one circuit
  each) under a `c:circuits` tag naming all four.

Numbers carried: the four (input, chemical, amount) rows above, as generated rows of
`tools/gen_metallurgic.py` (24 rows from the jar's 37 infusing recipes, 14 skipped with
printed reasons — bronze, enriched iron/steel, netherite and refined-obsidian dusts, and
the Biomes We've Gone compat rows).

Where the rewrite differs (recorded deviations):

- the circuits are plain items on the `minecraft:gunpowder` template, the alloys' shape;
- no shaped circuit recipe ships, so the infuser's infused rows are the only way up the
  circuit chain here.

This closes *Next slices* item 3's remainder (the circuit tiers). What it unblocks is the
tier crafting recipes of slices 21 and 23, whose `blocked(alloy/circuit tiers not
registered)` had exactly these items missing.

## Slice 26 — the tier crafting recipes (0.2.26, 2026-12-12)

Read from the installed jar `Mekanism-1.21.1-10.7.19.85.jar` (SHA-1
`b78945c40cfe7640408f3fd1e44da385a8c8b805`; evidence
`../_shared/evidence/mekanism/slice26-jar-tiercrafting.log`), analysis only:

- `data/mekanism/recipe/factory/<tier>/<kind>.json` — 27 rows, nine kinds (smelting,
  enriching, crushing, injecting, purifying, combining, compressing, infusing, sawing) at
  advanced/elite/ultimate, all type `mekanism:mek_data`, pattern `ACA/IPI/ACA`,
  `A` = `mekanism:alloys/<infused|reinforced|atomic>`, `C` = `c:circuits/<tier>`,
  `I` = `c:ingots/osmium` (advanced), `c:ingots/gold` (elite) or `c:gems/diamond`
  (ultimate), `P` = the previous tier's factory of the same kind.
- `data/mekanism/recipe/control_circuit/{advanced,elite,ultimate}.json` — type
  `minecraft:crafting_shaped`, pattern `ACA`, `A` = the tier alloy tag, `C` = the
  previous tier's circuit tag.
- The tag chain behind the grids: `mekanism:alloys/infused` -> `#c:alloys/advanced` ->
  `mekanism:alloy_infused` (likewise reinforced/elite, atomic/ultimate);
  `c:circuits/<tier>` -> the one circuit item.

Numbers carried: the 30 rows above as generated by `tools/gen_tierrecipes.py` — **18
carried** (the five shipped factory kinds at three tiers, plus the three shaped
circuits), **12 blocked** with printed reasons (combining, compressing, infusing and
sawing: their factory blocks and previous-tier ingredients are not registered in this
port). This closes slice 23's `blocked(alloy/circuit tiers not registered)` coverage row.

Where the rewrite differs (recorded deviations):

- the jar's `mekanism:mek_data` type becomes 26.3 `minecraft:crafting_shaped` and each tag
  ingredient becomes its one registered member as a bare id — the port's shaped-recipe
  form since the basic factories; the factory upgrades carry no data components to lose;
- the shaped circuit recipes now ship beside slice 25's infused circuit rows, so both of
  upstream's paths up the circuit chain exist here;
- the basic factory recipes keep their slice-7 stand-in ingredients (out of this slice's
  scope).


## Slice 28 — the universal-cable tier recipes (0.2.28, 2026-12-13)

Read from the installed jar `Mekanism-1.21.1-10.7.19.85.jar` (SHA-1
`b78945c40cfe7640408f3fd1e44da385a8c8b805`; evidence
`../_shared/evidence/mekanism/slice28-jar-cabletiers.log`), analysis only:

- `data/mekanism/recipe/transmitter/universal_cable/<tier>.json` —
  advanced/elite/ultimate, type `minecraft:crafting_shaped`, pattern
  `PPP/PAP/PPP`: eight of the previous tier's cable (`P` is an item id)
  around the tier alloy tag (`A`: `mekanism:alloys/infused`,
  `reinforced`, `atomic`), result count **8**.
- `data/mekanism/recipe/energy_cube/<tier>.json` — the same three tiers,
  type `mekanism:mek_data`, pattern `AEA/IPI/AEA`: `A` the tier alloy tag,
  `E` two `mekanism:energy_tablet`, `I` the tier ingot or gem
  (`c:ingots/osmium`, `c:ingots/gold`, `c:gems/diamond`), `P` the previous
  tier's cube, result count 1.
- The tag chain behind the grids: `mekanism:alloys/infused` ->
  `#c:alloys/advanced` -> `mekanism:alloy_infused` (likewise
  reinforced/elite, atomic/ultimate).

Numbers carried: the 6 rows above as generated by
`tools/gen_cabletiers.py` — **3 carried** (the cable tiers: previous-tier
cables registered since slice 21, alloys since slice 24), **3 blocked**
with printed reasons (the cube tiers: `E: ingredient
mekanism:energy_tablet is not registered in this port`; the tablet has no
horizon item or block declaration in this port). This closes slice 21's
higher-cable recipe row; the cube rows are the energy tablet's, which is
*Next slices* item 9.

Where the rewrite differs (recorded deviations):

- each alloy tag becomes its one registered member as a bare id — the
  port's shaped-recipe form since slice 26; the cable rows need no type
  conversion (the jar already types them `minecraft:crafting_shaped`);
- the basic cable and basic cube recipes keep their slice-1 stand-in
  ingredients; only the advanced/elite/ultimate cable tiers are carried.

## Slice 29 — the Energy Tablet and the energy-cube tiers (0.2.29, 2026-12-13)

Read from the installed jar `Mekanism-1.21.1-10.7.19.85.jar` (SHA-1
`b78945c40cfe7640408f3fd1e44da385a8c8b805`; evidence
`../_shared/evidence/mekanism/slice29-gate-*.log`), analysis only, with
`javap` on the registration and config classes:

- `mekanism/common/registries/MekanismItems.class`: `ENERGY_TABLET` is an
  `ItemEnergized` with rarity `UNCOMMON`, carrying a `ContainerType.ENERGY`
  container whose creator (`lambda$static$5`) is
  `EnergyContainersBuilder.addBasic(alwaysTrue, alwaysTrue,
  tabletChargeRate, tabletMaxEnergy)` — insert and extract both allowed,
  the one rate the per-call limit in both directions.
- `mekanism/common/config/GearConfig.class`: `tabletMaxEnergy` defaults to
  **1,000,000** and `tabletChargeRate` to **5,000**.
- `mekanism/common/item/ItemEnergized.class`: the energy bar shows at
  count 1 and its width is the stored/max ratio; the filled variant is the
  creative-tab entry.
- `data/mekanism/recipe/energy_tablet.json` — `RIR/AIA/RIR` over the
  infused-alloy tag, `c:ingots/gold` and `c:dusts/redstone`, result one
  tablet; and the sibling `recipe/energy_cube/<tier>.json` rows of slice 28
  (`AEA/IPI/AEA`, two tablets each), whose only unregistered ingredient was
  the tablet itself.

Numbers carried: capacity **1,000,000 FE**, **5,000 FE per call** either
way, as `TABLET_CAPACITY`/`TABLET_CHARGE_RATE` in `src/runtime.rs`, and the
four recipes as generated by `tools/gen_tablet.py` and
`tools/gen_cabletiers.py` (now 6 carried of 6). This closes *Next slices*
item 9's tablet half.

Where the rewrite differs (recorded deviations):

- the charge lives in one int component, `mekanism:energy`, answered by
  the SDK's stock `ItemComponentEnergy` handler for the game's
  `horizon:item_energy` — upstream's attachment is a list of containers
  (`energy_containers`), this tablet has exactly one;
- the machines' middle slot is now a declared container input (it is
  upstream's battery/energy slot), so a capability exchange into a tablet
  there stays in that slot; upstream drains a tablet in the slot into the
  machine on its tick, this port moves energy only through the
  `/mekanism tablet charge|discharge` harness commands (the
  gauge-dropper precedent) — no tick behaviour changed;
- the basic cube recipe keeps its slice-1 stand-in ingredients; the tablet
  is carried at count 1 on the `gunpowder` template with the jar's own
  model and texture.

## Slice 30 — the machine energy slot drains its tablet (0.2.30, 2026-12-13)

Read from the installed jar `Mekanism-1.21.1-10.7.19.85.jar` (SHA-1
`b78945c40cfe7640408f3fd1e44da385a8c8b805`; evidence
`../_shared/evidence/mekanism/slice30-gate-*.log`), analysis only, with
`javap` on the machine and slot classes:

- `TileEntityElectricMachine.onUpdateServer`: super first, then
  `energySlot.fillContainerOrConvert()` every server tick, then the recipe
  cache processes. The slot is `EnergyInventorySlot.fillOrConvert(...)`.
- `EnergyInventorySlot.fillContainerOrConvert`: empty slot or a buffer with
  `getNeeded() <= 0` returns at once (a full buffer preserves the tablet).
  `fillContainerFromItem` simulates `extractEnergy(needed)` on the item's
  strict handler, simulate-inserts into the machine container, then executes
  the accepted amount both ways. A zero extract falls through to
  `ENERGY_CONVERSION` recipes (not the tablet path). So the per-tick draw is
  min(buffer needed, the tablet container's per-call extract rate 5,000,
  held), before that tick's operation spend; the operation then spends
  50 FE/tick from the topped-up buffer. Cable/external insertion is
  independent and can only shrink `needed`; there is no ordering priority
  beyond that cap. An empty tablet moves 0 and the operation holds its
  progress with the ore untouched.
- Numbers carried: the same 5,000/tick cap and needed cap, as
  `energy_slot_move` in `src/runtime.rs`. With a 0 buffer and a 10,000 FE
  tablet the moves are 5,000 + 5,000 over the first two ticks and the
  tablet falls exactly one operation's 10,000 FE.

Where the rewrite differs (recorded deviations):

- the drain is gated on the operation being able to spend this tick
  (`machine_can_work`: recipe present, enough input, output room), where
  upstream tops the buffer up even when idle — the neighbour-pull precedent
  the gas and washer machines already record, and the reason slice 29's
  command leg (a smelter holding no ore) is unchanged;
- the drain reads and rewrites the tablet on the tick payload (its own
  block entity answers through the placeholder while it ticks, so no
  capability place reaches it), for a single tablet only — a stack's
  component edited whole would charge every tablet in it;
- only the three item machines (smelter, chamber, crusher) drain this
  slice; the gas machines, the Metallurgic Infuser, the factories and the
  fluid machines keep slice 29's command-only movement. This closes
  *Next slices* item 9's machine half; the gas/infuser remainder is the
  next slice.

## Slice 31 — the gas machines and the Metallurgic Infuser drain their energy slot (0.2.31, 2026-12-13)

Read from the installed jar `Mekanism-1.21.1-10.7.19.85.jar` (SHA-1
`b78945c40cfe7640408f3fd1e44da385a8c8b805`; evidence
`../_shared/evidence/mekanism/slice31-gate-*.log`), analysis only, with
`javap` on the machine classes:

- `TileEntityAdvancedElectricMachine` (the Chemical Injection Chamber's and
  Purification Chamber's superclass; neither subclass overrides
  `onUpdateServer`): super, then `energySlot.fillContainerOrConvert()`,
  then the gas slot's `fillTankOrConvert()`, then the recipe cache
  processes. Its chemical tank is 210 units.
- `TileEntityMetallurgicInfuser` (extends `TileEntityProgressMachine`
  directly, with its own `energySlot`): super, then
  `energySlot.fillContainerOrConvert()`, then the infusion slot's
  `fillTankOrConvert()`, then the recipe cache processes.
- The fill itself is slice 30's: per tick, before that tick's process, the
  draw is min(buffer needed, the tablet container's 5,000 per-call rate,
  held); a full buffer or an empty tablet moves 0. The process then spends
  per operating tick (injection 400 FE/t for 200 ticks, purification
  200 FE/t, infuser 50 FE/t) and, for the gas machines, one tick's gas;
  the infuser spends its chemical at the finish. A gas-less or
  chemical-less operation holds (gas) or resets (infuser) and spends no
  energy, with the ore and the tank untouched.

Where the rewrite differs (recorded deviations, slice 30's shape extended):

- the drain is gated on the operation being able to spend this tick,
  prerequisites included (`gas_can_work` / `infusing_can_work`: recipe,
  enough input, output room, and this tick's gas in the tank — or, where
  the port pulls from a neighbour instead of upstream's container slot,
  the same checks with the chemical a neighbour actually holds, peeked
  read-only through `mekanism:chemical`). Upstream tops the buffer up
  even when idle or gas-less; this port's neighbour-pull precedent (gas,
  washer, crystallizer draw only when they could work) keeps a stalled
  machine from siphoning a tablet it cannot spend;
- the drain runs before the port's neighbour pull (`top_up_tank` /
  `metallurgic_draw`), preserving upstream's fill-before-process order in
  the port's pull shape: a 0 buffer draws its first 5,000 and can then
  pull and spend that same tick;
- the drain reads and rewrites the tablet on the tick payload, single
  tablets only (slice 30's deviation, unchanged);
- the factories and the fluid machines keep command-only movement: they
  draw no energy slot in this port. This closes *Next slices* item 9's
  gas/infuser remainder; the factory/fluid energy slot is the next
  slice's gate.
