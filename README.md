# VoxelCraft

An original voxel sandbox adventure for Android and Windows PC, built with Godot 4 and GDScript.

VoxelCraft is inspired by the voxel sandbox genre, but it is **not an exact Minecraft clone**. It will use original assets, world identity, creatures, UI, crafting progression, and a signature exploration mechanic called **Resonance**.

## Current prototype
- Seeded procedural terrain.
- 16×16×16 chunk layout with visible-face culling.
- Chunk streaming around the player.
- Grass, dirt, stone, sand, wood, leaves and rare cyan Resonance crystal deposits.
- Resonance Shard discovery counter when mining crystal deposits.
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

## Design direction
See [GAME_DESIGN.md](GAME_DESIGN.md) for VoxelCraft's original creative identity, Resonance system, game modes, originality rules, and roadmap.

## Run
Open this folder in Godot 4.4.1 or newer and run the project.

## Important prototype limitations
This is an early prototype, not a finished game. The current save system stores one default world and block edits; it does not yet provide a world-selection menu or robust save-slot management. Survival health/hunger, a real inventory/hotbar, crafting, full Hardcore death detection, polished Creative flight, water, biomes, creatures, optimized greedy meshing, settings, and Android/Windows export presets remain to be implemented. Block appearance currently uses vertex colors rather than a finished texture atlas.

## Build
GitHub Actions imports, validates, and smoke-tests the Godot project, then uploads a source artifact. Android and Windows exports will be added after export templates and platform build configuration are verified.

Never commit private signing keys or passwords.
