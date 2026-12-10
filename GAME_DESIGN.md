# VoxelCraft — Original Game Direction

VoxelCraft is an original voxel sandbox adventure for Android and PC. It takes inspiration from the broad voxel-sandbox genre, but it is not intended to reproduce Minecraft's exact assets, UI, progression, creatures, recipes, names, sounds, or presentation.

## Creative identity

- Atmospheric voxel environments with distinct geography, palettes, landmarks, and discoverable ancient structures.
- Signature system: **Resonance**, used for exploration, crafting branches, and world-building abilities.
- Original wildlife and fantasy creatures with unique silhouettes, behavior, habitats, and drops.
- Freeform building plus craftable utility stations and modular structures.
- Exploration-driven progression and player-built settlements.

## Dimensions

- **Overworld:** the primary temperate world with varied terrain and exploration regions.
- **Hell:** an original hostile volcanic dimension with darker terrain, rough ridges, and its own materials. It is not a direct Nether recreation.
- **Skyreach:** a high-altitude realm formed from separated floating islands, pale stone, and open sky.
- **Deepwild:** a subterranean region with dense cave networks, dark stone, and rare Resonance seams.
- Every future dimension must keep distinct terrain generation, palette, atmosphere, hazards, structures, resources, and progression. No dimension should be a reskin or copy of another.

## Game modes

### Survival
Gather resources, craft tools, build shelter, explore, and manage health, food, and environmental threats.

### Creative
Unlimited building resources, flight, instant block placement/removal, and world experimentation.

### Hardcore
A separate high-stakes world with one life. When the player dies, that world becomes locked.

## Current roadmap

1. Core foundation: procedural chunks, movement, camera, block interaction, save/load.
2. Playable loop: world creation menu, inventory, 9-slot hotbar, crafting, health/hunger, death/respawn, and Hardcore lifecycle.
3. World identity: distinct Overworld, Hell, Skyreach, and Deepwild foundations, then more original dimensions, structures, water, and environmental effects. The Overworld now has five seeded biome regions: Plains, Forest, Highlands, Dunes, and Frostlands.
4. Living world: local Moss Grazer and Ash Stalker prototypes now wander/chase, cause proximity damage, and support a simple player attack/drop loop. Advanced pathfinding, breeding, full drops, day/night cycle, weather, and sound remain planned.
5. Polish: a basic saved graphics/sensitivity settings panel is present. Texture atlas, optimized meshing, audio controls, accessibility, and mobile/PC input profiles remain planned.
6. Release: verified Android APK and Windows build artifacts, performance profiles, and save compatibility.

## Current implementation status

The repository is an early technical prototype. The inventory, hotbar, starter crafting, health/hunger, death/respawn, world creation menu, and Hell terrain profile have been added as foundations. Their behavior still needs a Godot build and in-game verification. More dimensions will be original rather than direct copies.
