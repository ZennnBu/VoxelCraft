# VoxelCraft

An original 3D voxel sandbox foundation built with Godot 4 and GDScript for Android and PC.

## Phase 1 foundation committed
- Seeded procedural terrain.
- 16×16×16 chunk layout with visible-face culling.
- Streamed chunk loading around the player.
- Grass, dirt, stone and sand block materials.
- First-person and third-person camera toggle (F5).
- WASD movement, Space jump, Shift sprint.
- Mouse look, left-click break, right-click place.
- Runtime sky, ambient lighting and directional sunlight.

## Controls
| Action | PC |
|---|---|
| Move | WASD |
| Look | Mouse |
| Jump | Space |
| Sprint | Shift |
| Break block | Left mouse |
| Place block | Right mouse |
| Switch camera | F5 |
| Release/capture mouse | Esc |

## Run
Open this folder in Godot 4.4.1 or newer and run the project.

## Current limitations
This is the first playable foundation, not a finished game. World persistence, full mobile touch controls, polished Creative flight, Hardcore world lockout, water, expanded biomes, inventory, mobs, optimized greedy meshing and Android/Windows export presets remain follow-up work. Block appearance currently uses vertex colors rather than a finished texture atlas.

## Build
GitHub Actions imports, validates and smoke-tests the Godot project, then uploads a source artifact. Platform exports will be added after export templates and Android build configuration are verified.

Never commit private signing keys or passwords.
