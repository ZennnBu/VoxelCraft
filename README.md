# VoxelCraft

An original voxel sandbox adventure for Android and Windows PC, built with Godot 4 and GDScript.

VoxelCraft is inspired by the voxel sandbox genre, but it is **not an exact Minecraft clone**. It will use original assets, world identity, creatures, UI, crafting progression, and a signature exploration mechanic called **Resonance**.

## Current prototype
- Seeded procedural terrain.
- 16×16×16 chunk layout with visible-face culling.
- Chunk streaming around the player.
- Grass, dirt, stone, sand, wood, leaves and rare cyan Resonance crystal deposits.
- Resonance Shard discovery counter when mining crystal deposits.
- Basic inventory with block collection and a 9-slot hotbar.
- Starter crafting recipes: 2 stone -> 4 planks, 2 planks -> 1 food.
- Survival health and hunger with fall damage, hunger drain, and basic regeneration.
- Death and respawn flow; Hardcore death locks the world.
- World creation menu with world name, seed, game mode, and starting dimension.
- Four selectable dimensions with separate generation: Overworld, Hell (dark volcanic ridges), Skyreach (floating islands), and Deepwild (cavern-heavy terrain).
- First-person and third-person camera toggle (F5).
- WASD movement, Space jump, Shift sprint.
- Mouse look, left-click break, right-click place.
- Basic mobile joystick and touch action UI.
- JSON world save/load foundation.
- Survival, Creative and Hardcore mode selection bindings.
- Hardcore save lock after falling below the world boundary (early prototype behavior).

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
| Survival | F1 |
| Creative | F2 |
| Hardcore | F3 |
| Release/capture mouse | Esc |
| Open inventory | E |
| Craft | C |
| Eat food | F |
| Select hotbar slot | 1-9 |

## Design direction
See [GAME_DESIGN.md](GAME_DESIGN.md) for VoxelCraft's original creative identity, Resonance system, game modes, originality rules, and roadmap.

## Run
Open this folder in Godot 4.4.1 or newer and run the project.

## Important prototype limitations
This is an early prototype, not a finished game. The current save system stores one default world and block edits; multiple named save slots and a world-selection/load manager remain pending. The current inventory and crafting loop is an early foundation: stack limits, item icons, drag-and-drop, more recipes, equipment, and a full crafting interface remain pending. Hell, Skyreach, and Deepwild currently have separate early terrain/material profiles but do not yet include dimension portals, unique creatures, or complete environmental hazards. Multi-slot world management, water, additional original dimensions, biomes, creatures, optimized greedy meshing, settings, and Android/Windows export presets remain pending. Block appearance currently uses vertex colors rather than a finished texture atlas.

## Build
GitHub Actions imports, validates, and smoke-tests the Godot project, then uploads a source artifact. Android and Windows exports will be added after export templates and platform build configuration are verified.

Never commit private signing keys or passwords.
