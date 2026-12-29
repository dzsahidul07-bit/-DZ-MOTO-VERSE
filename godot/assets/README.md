# Optional imported 3D assets

The game currently keeps its procedural bikes and rider as fallbacks. The runtime loader in scripts/game.gd will prefer imported GLB scenes when these files are added:

- assets/bikes/dirt-bike.glb — dirt bike (CC0 1.0): https://tevy.dev/models/dirt-bike/v1/lod0.glb
- assets/bikes/sport-bike.glb — sport bike (CC0 1.0): https://tevy.dev/models/sport-motorcycle/lod0.glb
- assets/rider/rider-rigged.glb — rigged rider scene (not included yet)

The two vehicle model pages identify their assets as CC0 1.0 and list separate moving parts. The game loader expects the bike roots to face Godot forward (-Z) and use metre-scale dimensions. Check orientation and scale in Godot after importing.

## Rider / IK status

A rigged rider GLB is not bundled yet. When one is supplied, the loader preserves its imported skeleton and animation tracks, but full procedural IK still needs a bone-name map and hand/foot target positions matched to that exact rig. The current pivot-based rider remains the fallback. Do not treat this optional loader as proof that full skeletal IK is complete.
