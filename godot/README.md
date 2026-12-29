# DZ MOTO VERSE — Godot 4

An early 3D motorcycle-riding prototype built with Godot 4.3.

## Open and run
1. Install Godot 4.3 or newer on a desktop computer.
2. Open this `godot` folder as the project.
3. Run the main scene.

## Controls
- W / Up: accelerate
- S / Down: brake
- A / Left and D / Right: steer
- On-screen buttons: touch controls for Android-sized screens

## Current prototype
- Procedurally generated rolling terrain and a winding mountain road.
- Basic placeholder motorcycle and rider geometry.
- Follow camera, speed display, keyboard and touch input.
- Track-edge clamp and a simple reset at the end of the road.

## Not finished yet
This is not a production-ready game or an installable APK. The bike/rider are placeholder meshes. Detailed dirt/sports bike models, proper suspension and wheel physics, rider inverse kinematics, textured terrain/splat mapping, water shader, sound, menus, checkpoints, performance tuning and Android export still need implementation and device testing.

The GitHub Actions workflow checks that Godot can import the project and launch the main scene headlessly. It does **not** build an Android APK.


## Current implementation update

- FastNoiseLite Perlin FBM terrain generation.
- Catmull-Rom control-point mountain road.
- Animated procedural lake-water shader.
- Android ARM64 export preset.
- GitHub Actions workflow attempts a real Android APK export and uploads the APK as a build artifact if successful.

The APK is not considered ready until the Android export workflow completes successfully and the artifact is checked on a device. Detailed dirt/sports bike models, suspension and wheel physics, rider inverse kinematics, richer terrain splat textures, audio, menus, checkpoints, and device performance testing remain future work.
