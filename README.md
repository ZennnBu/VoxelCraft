# VoxelCraft

An original voxel sandbox adventure for Android and Windows PC, built with Godot 4 and GDScript.

VoxelCraft is inspired by the voxel sandbox genre, but it is **not an exact Minecraft clone**. It uses original assets, world identity, creatures, UI, crafting progression, and a signature exploration mechanic called **Resonance**.

## Current prototype
- Seeded procedural terrain and 16×16×16 chunks with visible-face culling.
- Chunk streaming around the player.
- Grass, dirt, stone, sand, wood, leaves and rare cyan Resonance crystal deposits.
- Basic inventory, 9-slot hotbar, starter crafting, health/hunger, death/respawn foundations.
- World creation menu with world name, seed, game mode, and starting dimension.
- Four selectable dimensions: Overworld, Hell, Skyreach, and Deepwild.
- First-person/third-person camera, desktop movement and basic mobile touch controls.
- JSON world save/load foundation.
- GitHub Actions Godot import/validation workflow.

## Extension system foundation
- JSON data-driven mod loader with namespaced block, item, recipe, creature, and dimension definitions.
- Resource-pack discovery and enabled-pack settings.
- Godot shader-file discovery, on-demand shader loading, and ShaderMaterial creation.
- Main menu MODS & PACKS status panel.
- Starter default resource-pack and shader-pack folders.

See [MODDING_GUIDE.md](MODDING_GUIDE.md) for install locations, manifest format, compatibility notes, and examples.

**Important:** This is an extension-system foundation, not complete Minecraft-style mod compatibility. Runtime mod gameplay hooks, texture-atlas/model/sound overrides, a full in-game pack manager, and applying shader packs to all world materials are still in progress. Minecraft Java/Bedrock mods and OptiFine/Iris shader packs are not directly compatible.

## PC controls
| Action | Key |
|---|---|
| Move | WASD |
| Look | Mouse |
| Jump | Space |
| Sprint | Shift |
| Break block | Left mouse |
| Place block | Right mouse |
| Switch camera | F5 |
| Save world | F6 |
| Survival / Creative / Hardcore | F1 / F2 / F3 |
| Release/capture mouse | Esc |
| Open inventory | E |
| Craft | C |
| Eat food | F |
| Select hotbar slot | 1-9 |

## Run
Open this folder in Godot 4.4.1 or newer and run the project.

## Prototype limitations
The project is an early prototype and has not been verified as a finished game. Save data currently uses one default world slot. Inventory stack limits, item icons, drag-and-drop, complete recipes, equipment, full texture atlas rendering, unique dimension portals/creatures/hazards, multiplayer, additional biomes, advanced structures, and Android/Windows export presets remain pending. The current resource pack manager discovers packs and persists enabled IDs, but asset replacement is not yet connected to the renderer. Shader files can be discovered/loaded into materials, but complete world-wide shader selection and mobile/desktop quality profiles remain pending.

## Build
GitHub Actions imports, validates, and smoke-tests the Godot project, then uploads a source artifact. Android and Windows exports will be added after export templates and platform build configuration are verified.

Never commit private signing keys or passwords.
