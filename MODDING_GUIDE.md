# VoxelCraft Mods, Shaders & Resource Packs

VoxelCraft has its own cross-platform extension format. Minecraft Java/Bedrock add-ons, OptiFine, and Iris packs are not directly compatible.

## Install locations
- `user://mods/<folder>/mod.json`
- `user://resource_packs/<folder>/pack.json`
- `user://shader_packs/<folder>/*.gdshader`

## Mods
Mods use JSON manifests and can declare namespaced blocks, items, recipes, creatures, and dimensions. Arbitrary downloaded scripts are not executed. The loader currently registers definitions; gameplay spawning, crafting integration, and custom block registration are still future integration tasks.

## Resource packs
Each pack has a `pack.json` manifest. The current renderer integration supports `block_colors`, a mapping from numeric built-in block IDs to hex colors. Example:

```json
{
  "id": "midnight_blocks",
  "name": "Midnight Blocks",
  "version": "1.0.0",
  "block_colors": {
    "1": "#315A42",
    "3": "#343B52",
    "7": "#23D9E8"
  }
}
```

Pack enablement is persisted in `user://resource_pack_settings.cfg`. Active packs are applied in order; later active packs take priority. Full texture atlas, model, UI, and sound replacement is not implemented yet.

## Shader packs
Use Godot `.gdshader` files, not Minecraft OptiFine/Iris shader formats. The game discovers built-in and user shader files, can compile them into `ShaderMaterial`, and applies the selected shader material to generated chunk meshes. The selected shader is stored in `user://shader_settings.cfg`. Shader support depends on the target GPU and renderer; mobile-friendly variants are recommended.

## Safety and compatibility
- Use original or properly licensed assets.
- Mods are namespaced to avoid content ID collisions.
- Do not install unknown executable scripts from untrusted sources.
- Android and desktop shader variants may need separate tuning.
