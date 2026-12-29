# DZ MOTO VERSE — Godot 4

DZ MOTO VERSE is an Android-focused 3D bike-racing prototype built with Godot 4.3.

## Controls
- W / Up: accelerate
- S / Down: brake
- A / Left and D / Right: steer
- On-screen controls: steer, brake, ride, and switch bike mode
- MENU: resume or restart the track

## Implemented
- Procedural FBM mountain terrain, winding road, vertex-colour terrain blending, centre markings, lake shader, trees, rocks and roadside posts.
- Dirt-bike and sport-bike modes, with imported CC0 bike models and procedural fallbacks.
- Seated procedural rider, steering lean and bump response.
- Follow camera, mobile touch controls, speed and checkpoint HUD.
- CharacterBody movement, terrain collision, front/rear ground sampling, spring-damper suspension response and wheel spin.
- Four checkpoints, pause/restart menu and procedural engine/checkpoint audio.
- Android ARM64 export workflow with APK integrity and imported-bike checks.

## Known limitations
- The rider is a seated procedural model, not a professional skeletal riding rig. Full skeletal IK and animation retargeting need a genuine motorcycle riding-pose rig with mapped bones.
- CI verifies project import and APK packaging. It does not replace playtesting on a physical Android phone.
- APK size depends on the Godot runtime and included 3D assets; adding arbitrary megabytes does not improve graphics. Only useful textures, models and audio should be added.

## Build
Push to the `godot4-game` branch or manually run the **Godot Android APK** GitHub Actions workflow. It exports an ARM64 debug APK and uploads it as the `DZ-MOTO-VERSE-Android-APK` artifact.
