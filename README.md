# VoxelCraft

An original voxel sandbox adventure for Android and Windows PC, built with Godot 4 and GDScript.

VoxelCraft is inspired by the voxel sandbox genre, but is not an exact Minecraft clone. It uses original assets, world identity, creatures, UI, crafting progression, and the Resonance exploration mechanic.

## Current prototype
- Seeded procedural terrain across a world border extending 1,200,000 blocks from the center in each horizontal direction (2,400,001 block coordinates per axis, inclusive), streamed 16×16×16 chunks around the player, and visible-face culling. Only nearby chunks are loaded; the full world is not held in memory.
- Basic blocks, block breaking/placing, Resonance crystal deposits, and shard counter.
- Survival, Creative, and Hardcore foundations; basic inventory, hotbar, crafting, health and hunger. Swimming consumes a 10-second oxygen reserve; surfacing restores air, and staying submerged too long causes periodic damage.
- World creation menu with world name, seed, mode, and starting dimension.
- Overworld biomes: Plains, Forest, Highlands, Dunes, and Frostlands, each with distinct terrain height profiles and surface block palettes; Hell, Skyreach, and Deepwild dimension terrain foundations.
- Seeded Overworld cave pockets, static shallow-water blocks below the sea line, trees with chunk-edge-aware placement, and rare stone waymarkers. Water is static (no fluid flow), but the player can now swim with slower horizontal movement and buoyancy while submerged.
- Local world-life prototype with Moss Grazer and Ash Stalker creatures, wandering/pursuit, proximity damage, a basic attack on G, simple drops, and Wayfarer villagers. Nearby Wayfarer villagers have Farmer, Miner, or Herbalist roles, visible nameplates and role-specific trades using V (or the mobile TALK button). Their positions, roles, and remaining trade cooldowns are stored in world saves and restored when reopening a world. NPCs avoid shallow-water areas and follow terrain height; simple side-step checks help them avoid blocked paths. Crop growth progress is restored when reopening a saved world.
- First-/third-person camera, keyboard/mouse controls, and basic mobile touch controls.
- JSON local save/load foundation, Supabase email authentication with remembered sessions, and an optional cloud world-save flow (requires the SQL migration in `supabase/migrations/001_player_saves.sql`).
- Settings window with saved Performance/Balanced/Visual Range presets, adaptive chunk view distance (1/2/3 chunks), 45/60/90 FPS caps, and saved look sensitivity. Mobile-friendly rendering defaults disable 3D MSAA and screen-space AA.
- Separate in-game inventory and crafting panels, with buttons for the three starter recipes; keyboard E/C and mobile BAG/CRAFT controls open the respective panels.
- World atmosphere cycle with changing daylight, night lighting, dimension-specific sky palettes, and periodic Clear/Cloudy/Misty weather tint and brightness changes. Weather is currently visual only; rain/snow particles and weather gameplay effects are not included.
- Early ENet multiplayer foundation: host/join UI, up to 8 players, custom player names, remote avatars, bounded movement-data validation, shared world metadata, synchronized block edits with server-side reach checks and per-player rate limits, batched edit snapshots for late joiners, chat, and periodic player health/hunger/inventory-stat snapshots.

## Multiplayer prototype
- Open Multiplayer from the world menu, set a display name, then host or join using IP/hostname and UDP port `24567`.
- In-world chat appears when connected; press Enter in the chat input to send a message.
- When a player joins an already-running host world, the host sends the existing edited blocks in small reliable batches so late joiners can catch up with prior building/mining.
- Player health, hunger, Resonance count, and all 19 inventory slots are periodically replicated; incoming snapshots validate numeric ranges and inventory values. Creature entities and their combat state are currently local-only.
- Same-Wi-Fi sessions can use the host device's local IP. Internet play may need UDP port forwarding or a trusted VPN/LAN tunnel.
- Block edits are checked against the server's latest reported player position (7-block reach) and limited to one request per 80 ms per player. Movement packets are checked for finite, bounded values. These are basic abuse checks, not authoritative movement simulation or production anti-cheat.
- This remains an early prototype: Supabase account authentication is currently email/password only; Google/Facebook OAuth still needs provider and app callback configuration. Remembered sessions use the app private storage. Cloud world saves require running the supplied SQL migration in the Supabase SQL Editor and enabling Email auth. No secure dedicated server, server browser/relay, chunk streaming, full inventory authority, entity sync, or production anti-cheat yet. Not build-tested.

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
| Inventory / craft / eat / villager trade | E / C / F / V |
| Select hotbar slot | 1–9 |
| Multiplayer chat | Enter in chat input |

## Run
Open this folder in Godot 4.4.1 or newer and run the project.

## Still in development
Custom texture-atlas and model/sound/UI replacement, executable gameplay hooks for mod-added content, equipment and armor progression, furnished villages, advanced creature pathfinding/combat, full farming and crop growth, fluid simulation, portals, dimension-specific hazards/bosses, production-ready multiplayer (authentication, dedicated servers, chunk/entity synchronization, authoritative inventory, and anti-cheat), advanced machines, and Android/Windows export presets remain pending. The current pack renderer supports block color overrides, not full texture replacement. Shader packs must target Godot's renderer and may need separate mobile/desktop variants.

## Build
GitHub Actions imports and validates the Godot project and uploads a source artifact. Platform export pipelines will be completed after export templates and platform configuration are verified.

Only use original or properly licensed assets. Never commit private signing keys or passwords.


### Recent survival expansion
- Farming prototype: till grass/forest ground with `T`, craft seed bundles, plant with `P`, wait for crop stages to grow, then break mature crops to collect food and a seed. Crops grow faster when adjacent to water, and their partial growth progress is preserved in local world saves.
- Seed bundle recipe: 1 food + 1 plank -> 4 seeds. Field armor recipe: 5 stone + 3 planks -> 1 armor. Press `U` to equip/unequip field armor; equipped armor reduces incoming damage.
- Rare deterministic timber cottages can generate in Plains and Forest biomes, with simple interior table/bed-like decorative blocks. Nearby Wayfarer villagers offer a starter trade: 3 stone for 2 food.
- Mobile HUD includes TILL, PLANT and ARMOR actions.
