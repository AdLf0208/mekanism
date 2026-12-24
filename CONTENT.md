# Carried content

> **SDK layout (2026-11-18):** these files live at the port root as
> `assets/mekanism/` and `data/mekanism/` (plus `data/minecraft/tags/` and
> `data/c/tags/`) and are **inside the one `.hmod`** with the code.

Everything here comes out of the ATM10 jar `Mekanism-1.21.1-10.7.19.85.jar`
(MIT; Modrinth SHA-1 `b78945c40cfe7640408f3fd1e44da385a8c8b805`, the pack's own
file). Upstream behaviour was read from tag `v1.21.1-10.7.19.85` (commit
`a00109e4856fd38b9c5b3dd7f22ce4a59cd65a80`) for analysis only; the models,
textures, lang and data are carried from the jar, the code is a rewrite.

## Census (port tree, 0.2.62)

| kind | files |
|---|---:|
| `assets/mekanism/` | 370 |
| `data/mekanism/` | 221 |
| `data/minecraft/tags/` | 2 |
| `data/c/tags/` | 18 |

`assets/mekanism/`: 47 blockstates, 153 models (`models/block` and
`models/item`), 169 textures (`textures/block`, `textures/item`), the lang file.

`data/mekanism/`:

| kind | files |
|---|---:|
| `horizon/block/` declarations | 47 |
| `horizon/item/` declarations | 56 |
| `horizon/creative_tab/main.json` | 1 |
| `loot_table/blocks/` | 47 |
| `recipe/` (`chemical_tank`, `configurator`, `control_circuit`, `energy_cube`, `factory`, `processing`, `transmitter`) | 67 |
| `license/{license,notice}.txt` | 2 |

The `data/minecraft/tags/` files add the port's blocks to vanilla block tags
(`mineable/pickaxe`, `beacon_base_blocks`); the `data/c/tags/` files declare the
convention item tags the jar's recipes use (ingots, dusts, gems, ...) for the
items this port registers.

## What is carried

- Blocks and items: 47 blocks and 56 items declared through
  `data/mekanism/horizon/block|item/*.json` over vanilla templates (their
  hardness, resistance, sounds, light and tool need are the jar's numbers).
- Models, blockstates and textures for those blocks and items; the jar's lang
  keys.
- Loot: one self-drop table per block in 26.3's singular-condition shape.
- Recipes: the jar's rows whose every ingredient this port registers (the
  chemical tank, control circuit, energy cube, factory, ore-processing and
  transmitter families).
- Tags: the vanilla block tags above and the convention item tags.

## Licence

MIT, read from the jar's `META-INF/neoforge.mods.toml`. `LICENSE` and
`LICENSE-NOTICE.md` travel in the package root and again as
`data/mekanism/license/{license,notice}.txt`. Local-only until the maintainer
approves publishing.
