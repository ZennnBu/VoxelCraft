# VoxelCraft

An original voxel sandbox adventure for Android and Windows PC, built with Godot 4 and GDScript.

VoxelCraft is inspired by the voxel sandbox genre, but is not an exact Minecraft clone. It uses original assets, world identity, creatures, UI, crafting progression, and the Resonance exploration mechanic.

## Current prototype
- Seeded procedural terrain, streamed 16×16×16 chunks, and visible-face culling.
- Basic blocks, block breaking/placing, Resonance crystal deposits, and shard counter.
- Survival, Creative, and Hardcore foundations; basic inventory, hotbar, crafting, health and hunger.
- World creation menu with world name, seed, mode, and starting dimension.
- Overworld, Hell, Skyreach, and Deepwild dimension terrain foundations.
- First-/third-person camera, keyboard/mouse controls, and basic mobile touch controls.
- JSON save/load foundation and GitHub Actions Godot validation workflow.
- Early ENet multiplayer foundation: host/join UI, up to 8 players, remote player avatars, player transform sync, shared world seed/dimension metadata, and synchronized block edits.

## Mods, resource packs and shaders
- JSON data-driven mod discovery and namespaced content registries for blocks, items, recipes, creatures, and dimensions.
- Resource pack discovery, enable/disable settings, and active-pack block color overrides in the chunk renderer.
- In-game Mods & Packs window to toggle installed resource packs and choose discovered shaders.
- Godot `.gdshader` discovery, loading, and application to generated chunk materials.
- Example data-only Resonance Expansion mod, default resource pack, and starter shader.

See [MODDING_GUIDE.md](MODDING_GUIDE.md) for extension folders, formats, examples, and limitations.

**Compatibility:** Minecraft Java/Bedrock mods and OptiFine/Iris shader packs are not directly compatible. VoxelCraft uses its own JSON mod format and Godot shader language. Arbitrary mod scripts are not executed.

## PC controls
| Action | Key |
|---|---|
| Move / look | WASD / Mouse |
| Jump / sprint | Space / Shift |
| Break / place | Left / Right mouse |
| Switch camera | F5 |
| Save world | F6 |
| Survival / Creative / Hardcore | F1 / F2 / F3 |
| Release/capture mouse | Esc |
| Inventory / craft / eat | E / C / F |
| Select hotbar slot | 1–9 |

## Run
Open this folder in Godot 4.4.1 or newer and run the project.

## Still in development
Custom texture-atlas and model/sound/UI replacement, executable gameplay hooks for mod-added content, complete recipes and equipment, expanded biomes and structures, creature AI, portals, dimension-specific hazards/bosses, multiplayer, advanced machines, and Android/Windows export presets remain pending. The current pack renderer supports block color overrides, not full texture replacement. Shader packs must target Godot's renderer and may need separate mobile/desktop variants.

## Build
GitHub Actions imports and validates the Godot project and uploads a source artifact. Platform export pipelines will be completed after export templates and platform configuration are verified.

Only use original or properly licensed assets. Never commit private signing keys or passwords.
