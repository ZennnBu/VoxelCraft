# VoxelCraft Mods, Shaders & Resource Packs

VoxelCraft uses its own cross-platform extension format. Minecraft Java/Bedrock add-ons are not directly compatible.

## Install locations

Create these folders inside VoxelCraft's user data directory:

- `mods/<mod-folder>/mod.json`
- `resource_packs/<pack-folder>/pack.json`
- `shader_packs/<pack-folder>/*.gdshader`

The managers create the root folders automatically. On Android, use the game's app-specific user data directory; on Windows, use the Godot user data folder shown by the game.

## Data-driven mods

Mods are JSON manifests. They can declare original blocks, items, recipes, creatures, and dimensions. The loader validates IDs and namespaces entries as `mod_id:local_id`.

Example:

```json
{
  "id": "example_crystals",
  "name": "Example Crystals",
  "version": "1.0.0",
  "description": "Adds a sample crystal item and recipe.",
  "enabled": true,
  "blocks": [
    {"id": "azure_ore", "display_name": "Azure Ore", "color": "#35BFD0"}
  ],
  "items": [
    {"id": "azure_shard", "display_name": "Azure Shard", "stack_size": 64}
  ],
  "recipes": [
    {"id": "azure_refining", "input": [{"id": "example_crystals:azure_shard", "count": 2}], "output": {"id": "example_crystals:azure_ore", "count": 1}}
  ],
  "creatures": [],
  "dimensions": []
}
```

This first loader registers content definitions; gameplay spawning, recipe crafting, and block rendering hooks are being connected in subsequent implementation work. Mods do not execute arbitrary scripts, which is safer for downloaded community content and mobile devices.

## Resource packs

A resource pack has a `pack.json` manifest and may contain:

- `textures/blocks/`
- `textures/items/`
- `textures/ui/`
- `models/`
- `sounds/`

The current manager discovers packs and stores enabled pack IDs. The renderer still needs its texture-atlas and model/sound override integration before these assets visibly replace in-game content.

## Shader packs

Place Godot `.gdshader` files under a shader pack folder. The shader manager discovers them, compiles them on demand, and can create a `ShaderMaterial` for compatible surfaces. Shader effects must use Godot's shader language, not Minecraft OptiFine/Iris shader formats.

Android devices can use lightweight shader variants. Expensive screen-space effects and high shadow settings should remain optional.

## Compatibility and safety

- Only use original or properly licensed assets.
- Mods are namespaced to avoid ID collisions.
- Do not install unknown executable scripts from untrusted sources.
- Shader packs are platform-dependent and may need separate mobile and desktop variants.
