# Imported 3D asset integration

The Godot branch has an optional GLB loader in `scripts/game.gd`. The procedural vehicles and rider remain as fallbacks until the downloaded binary assets are committed at these exact paths:

- `assets/bikes/dirt-bike.glb` — [Dirt Bike, CC0 1.0](https://tevy.dev/models/dirt-bike). 42,940 triangles; 2.6 MB; listed moving parts: fork, front wheel and rear wheel.
- `assets/bikes/sport-bike.glb` — [Sport Motorcycle, CC0 1.0](https://tevy.dev/models/sport-motorcycle). 53,948 triangles; 2.6 MB; listed moving parts: fork, front wheel, rear wheel and kickstand.
- `assets/rider/rider-rigged.glb` — [Casual Walker rigged character, CC0 1.0](https://tevy.dev/models/casual-walker). 56-bone humanoid skeleton and four animations. This is a generic rigged character, not a motorcycle-specific riding pose.

## Important integration notes

- The optional loader is implemented, but the binary GLB files are not yet stored in this repository. The model pages provide the downloads; each file must be added at the paths above before the imported assets appear in-game.
- The two motorcycle models are static/part-based vehicle assets, not complete vehicle physics rigs. The existing game suspension and wheel-ray logic still controls movement.
- The rider model is rigged, but full riding-pose IK still requires mapping the exact imported skeleton's bone names and setting hand/foot targets against the handlebar and footrest positions. A generic walk/idle animation is not equivalent to a motorcycle riding animation.
- Check scale, forward direction, material import and rider pose in Godot 4.3 before shipping.
