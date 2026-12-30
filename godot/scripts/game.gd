extends Node3D

const TRACK_END_Z := -980.0
const MAX_SPEED := 38.0
var bike: CharacterBody3D
var camera: Camera3D
var speed := 0.0
var steer := 0.0
var speed_label: Label
var touch := {"left": false, "right": false, "go": false, "brake": false, "reverse": false}
var touch_controls: Array[Dictionary] = []
var finger_actions: Dictionary = {}
var terrain_noise := FastNoiseLite.new()
var wheels: Array[MeshInstance3D] = []
var bike_frame: Node3D
var suspension_clock := 0.0
var suspension_offset := 0.0
var suspension_velocity := 0.0
var front_suspension := 0.0
var rear_suspension := 0.0
var front_suspension_velocity := 0.0
var rear_suspension_velocity := 0.0
var rider_root: Node3D
var imported_rider: Node3D
var imported_rider_skeleton: Skeleton3D
var rider_skeleton: Skeleton3D
var rider_ik_targets: Dictionary = {}
var rider_arm_l: Node3D
var rider_arm_r: Node3D
var rider_leg_l: Node3D
var rider_leg_r: Node3D
var bike_mode := 0
var bike_visual: Node3D
var sport_visual: Node3D
var sport_wheels: Array[MeshInstance3D] = []
var mode_label: Label
var checkpoint_label: Label
var checkpoint_index := 0
var checkpoint_zones: Array[Area3D] = []
var menu_panel: PanelContainer
var game_started := true
var engine_player: AudioStreamPlayer
var engine_playback: AudioStreamGeneratorPlayback
var audio_phase := 0.0
var audio_clock := 0.0

func _ready() -> void:
    terrain_noise.seed = 72419
    terrain_noise.noise_type = FastNoiseLite.TYPE_PERLIN
    terrain_noise.frequency = 0.008
    terrain_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
    terrain_noise.fractal_octaves = 4
    terrain_noise.fractal_lacunarity = 2.0
    terrain_noise.fractal_gain = 0.5
    _setup_input()
    _make_world()
    _make_terrain()
    _make_water()
    _make_road()
    _make_road_markings()
    _make_road_curbs()
    _make_roadside_details()
    _make_mountain_backdrop()
    _make_scenery()
    _make_bike()
    _make_sport_bike()
    _load_optional_imported_models()
    _make_camera()
    _make_ui()
    _make_checkpoints()
    _make_audio()

func _setup_input() -> void:
    _add_key_action("accelerate", [KEY_W, KEY_UP])
    _add_key_action("brake", [KEY_S, KEY_DOWN])
    _add_key_action("reverse", [KEY_R])
    _add_key_action("steer_left", [KEY_A, KEY_LEFT])
    _add_key_action("steer_right", [KEY_D, KEY_RIGHT])

func _add_key_action(action: String, keys: Array) -> void:
    if not InputMap.has_action(action):
        InputMap.add_action(action)
    for keycode in keys:
        var event := InputEventKey.new()
        event.physical_keycode = keycode
        InputMap.action_add_event(action, event)

func _make_world() -> void:
    var env := WorldEnvironment.new()
    var environment := Environment.new()
    environment.background_mode = Environment.BG_SKY
    environment.sky = Sky.new()
    var sky_material := ProceduralSkyMaterial.new()
    sky_material.sky_top_color = Color(0.075, 0.16, 0.28)
    sky_material.sky_horizon_color = Color(0.52, 0.64, 0.72)
    sky_material.ground_bottom_color = Color(0.10, 0.13, 0.12)
    sky_material.ground_horizon_color = Color(0.34, 0.40, 0.35)
    sky_material.sun_angle_max = 18.0
    environment.sky.sky_material = sky_material
    environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    environment.ambient_light_color = Color(0.58, 0.67, 0.76)
    environment.ambient_light_energy = 0.85
    environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
    environment.tonemap_exposure = 1.05
    environment.tonemap_white = 6.0
    environment.fog_enabled = true
    environment.fog_light_color = Color(0.57, 0.65, 0.70)
    environment.fog_density = 0.0018
    environment.fog_sky_affect = 0.55
    env.environment = environment
    add_child(env)
    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-42, -32, 0)
    sun.light_color = Color(1.0, 0.88, 0.72)
    sun.light_energy = 1.65
    sun.shadow_enabled = true
    sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
    sun.directional_shadow_max_distance = 150.0
    add_child(sun)

func _raw_height(x: float, z: float) -> float:
    var broad := terrain_noise.get_noise_2d(x, z) * 13.0
    var detail := terrain_noise.get_noise_2d(x * 2.7 + 91.0, z * 2.7 - 37.0) * 2.0
    return broad + detail

func _height(x: float, z: float) -> float:
    # Blend the terrain into a level road bed so the asphalt does not float or
    # disappear into the procedural hills along the road shoulders.
    var center := _road_x(z)
    var distance := absf(x - center)
    var natural := _raw_height(x, z)
    var road_bed := _raw_height(center, z) + 0.12
    if distance <= 5.25:
        return road_bed
    if distance >= 10.0:
        return natural
    var blend := smoothstep(5.25, 10.0, distance)
    return lerpf(road_bed, natural, blend)

func _terrain_color(x: float, z: float, height: float) -> Color:
    var variation := terrain_noise.get_noise_2d(x * 0.12 + 170.0, z * 0.12 - 80.0)
    var grass := Color(0.105, 0.235, 0.115)
    var sunlit_grass := Color(0.22, 0.32, 0.16)
    var soil := Color(0.27, 0.205, 0.14)
    var rock := Color(0.34, 0.36, 0.37)
    var color := grass.lerp(sunlit_grass, clampf((variation + 0.45) * 0.7, 0.0, 0.65))
    color = color.lerp(soil, clampf((absf(variation) - 0.48) * 0.7, 0.0, 0.24))
    return color.lerp(rock, clampf((height - 5.0) / 12.0, 0.0, 0.72))

func _make_terrain() -> void:
    var surface := SurfaceTool.new()
    surface.begin(Mesh.PRIMITIVE_TRIANGLES)
    var step := 5.0
    for z in range(-1000, 120, 5):
        for x in range(-180, 181, 5):
            var a := Vector3(x, _height(x, z), z)
            var b := Vector3(x + step, _height(x + step, z), z)
            var c := Vector3(x, _height(x, z - step), z - step)
            var d := Vector3(x + step, _height(x + step, z - step), z - step)
            for vertex in [a, c, b, b, c, d]:
                surface.set_color(_terrain_color(vertex.x, vertex.z, vertex.y))
                surface.add_vertex(vertex)
    surface.generate_normals()
    var terrain := MeshInstance3D.new()
    terrain.mesh = surface.commit()
    var material := StandardMaterial3D.new()
    material.vertex_color_use_as_albedo = true
    material.roughness = 1.0
    terrain.material_override = material
    add_child(terrain)
    var ground_body := StaticBody3D.new()
    ground_body.name = "TerrainCollision"
    var ground_shape := CollisionShape3D.new()
    var concave := ConcavePolygonShape3D.new()
    concave.set_faces(terrain.mesh.get_faces())
    ground_shape.shape = concave
    ground_body.add_child(ground_shape)
    add_child(ground_body)

func _make_water() -> void:
    var water := MeshInstance3D.new()
    var plane := PlaneMesh.new()
    plane.size = Vector2(420.0, 1250.0)
    water.mesh = plane
    water.position = Vector3(0.0, -7.5, -440.0)
    var shader := Shader.new()
    shader.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;
uniform vec4 deep_color : source_color = vec4(0.025, 0.19, 0.25, 0.88);
uniform vec4 shallow_color : source_color = vec4(0.08, 0.38, 0.43, 0.88);
uniform float wave_scale = 13.0;
void fragment() {
    float wave_a = sin(UV.x * wave_scale + TIME * 0.7) * 0.5 + 0.5;
    float wave_b = cos(UV.y * wave_scale * 0.7 - TIME * 0.45) * 0.5 + 0.5;
    float ripple = (wave_a + wave_b) * 0.5;
    ALBEDO = mix(deep_color.rgb, shallow_color.rgb, ripple * 0.55);
    ROUGHNESS = 0.2;
    METALLIC = 0.18;
    ALPHA = mix(deep_color.a, shallow_color.a, ripple * 0.25);
}
"""
    var material := ShaderMaterial.new()
    material.shader = shader
    water.material_override = material
    add_child(water)

func _road_x(z: float) -> float:
    var points: Array[float] = [0.0, 12.0, 27.0, 18.0, -9.0, -25.0, -14.0, 11.0, 29.0, 16.0, -7.0, 0.0]
    var distance := clampf((100.0 - z) / 100.0, 0.0, float(points.size() - 1))
    var index := int(floor(distance))
    var t := distance - float(index)
    var p0 := points[maxi(index - 1, 0)]
    var p1 := points[index]
    var p2 := points[mini(index + 1, points.size() - 1)]
    var p3 := points[mini(index + 2, points.size() - 1)]
    var t2 := t * t
    var t3 := t2 * t
    return 0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3)

func _make_road() -> void:
    var surface := SurfaceTool.new()
    surface.begin(Mesh.PRIMITIVE_TRIANGLES)
    for z in range(-1000, 100, 3):
        var x1 := _road_x(float(z))
        var x2 := _road_x(float(z - 3))
        var y1 := _raw_height(x1, z) + 0.28
        var y2 := _raw_height(x2, z - 3) + 0.28
        var a := Vector3(x1 - 5.0, y1, z)
        var b := Vector3(x1 + 5.0, y1, z)
        var c := Vector3(x2 - 5.0, y2, z - 3)
        var d := Vector3(x2 + 5.0, y2, z - 3)
        for vertex in [a, c, b, b, c, d]:
            surface.set_color(Color(0.075, 0.085, 0.095))
            surface.add_vertex(vertex)
    surface.generate_normals()
    var road := MeshInstance3D.new()
    road.mesh = surface.commit()
    var material := StandardMaterial3D.new()
    material.vertex_color_use_as_albedo = true
    material.roughness = 0.82
    material.metallic = 0.04
    road.material_override = material
    add_child(road)

func _make_road_markings() -> void:
    var surface := SurfaceTool.new()
    surface.begin(Mesh.PRIMITIVE_TRIANGLES)
    for z in range(-990, 90, 36):
        var z0 := float(z)
        var z1 := z0 - 13.0
        var x0 := _road_x(z0)
        var x1 := _road_x(z1)
        var y0 := _raw_height(x0, z0) + 0.34
        var y1 := _raw_height(x1, z1) + 0.34
        var a := Vector3(x0 - 0.11, y0, z0)
        var b := Vector3(x0 + 0.11, y0, z0)
        var c := Vector3(x1 - 0.11, y1, z1)
        var d := Vector3(x1 + 0.11, y1, z1)
        for vertex in [a, c, b, b, c, d]:
            surface.set_color(Color(0.92, 0.78, 0.34))
            surface.add_vertex(vertex)
    surface.generate_normals()
    var markings := MeshInstance3D.new()
    markings.mesh = surface.commit()
    var material := StandardMaterial3D.new()
    material.vertex_color_use_as_albedo = true
    material.roughness = 0.8
    markings.material_override = material
    add_child(markings)

func _box(parent: Node3D, size: Vector3, pos: Vector3, color: Color) -> MeshInstance3D:
    var mesh := BoxMesh.new()
    mesh.size = size
    var object := MeshInstance3D.new()
    object.mesh = mesh
    object.position = pos
    var material := StandardMaterial3D.new()
    material.albedo_color = color
    material.metallic = 0.25
    object.material_override = material
    parent.add_child(object)
    return object

func _make_scenery() -> void:
    var tree_mesh := CylinderMesh.new()
    tree_mesh.top_radius = 0.08
    tree_mesh.bottom_radius = 0.18
    tree_mesh.height = 2.2
    var trees := MultiMesh.new()
    trees.transform_format = MultiMesh.TRANSFORM_3D
    trees.mesh = tree_mesh
    var tree_positions: Array[Transform3D] = []
    var crown_mesh := CylinderMesh.new()
    crown_mesh.top_radius = 0.0
    crown_mesh.bottom_radius = 1.0
    crown_mesh.height = 2.7
    var crowns := MultiMesh.new()
    crowns.transform_format = MultiMesh.TRANSFORM_3D
    crowns.mesh = crown_mesh
    var crown_positions: Array[Transform3D] = []
    var rock_mesh := SphereMesh.new()
    rock_mesh.radius = 1.0
    rock_mesh.height = 1.5
    var rocks := MultiMesh.new()
    rocks.transform_format = MultiMesh.TRANSFORM_3D
    rocks.mesh = rock_mesh
    var rock_positions: Array[Transform3D] = []
    var rng := RandomNumberGenerator.new()
    rng.seed = 905241
    for i in range(1, 171):
        var z := -float(i) * 5.7
        var road_x := _road_x(z)
        for side in [-1.0, 1.0]:
            var x: float = road_x + side * rng.randf_range(15.0, 42.0)
            var y := _height(x, z)
            var h := rng.randf_range(0.75, 1.35)
            tree_positions.append(Transform3D(Basis().scaled(Vector3(h, h, h)), Vector3(x, y + 1.1 * h, z)))
            crown_positions.append(Transform3D(Basis().scaled(Vector3(1.0 * h, 1.0 * h, 1.0 * h)), Vector3(x, y + 3.0 * h, z)))
            if i % 2 == 0:
                var rx: float = road_x + side * rng.randf_range(8.0, 13.0)
                var rz := z + rng.randf_range(-2.0, 2.0)
                var rs := rng.randf_range(0.45, 1.4)
                rock_positions.append(Transform3D(Basis().scaled(Vector3(rs * 1.3, rs, rs)), Vector3(rx, _height(rx, rz) + rs * 0.55, rz)))
    trees.instance_count = tree_positions.size()
    for i in range(tree_positions.size()):
        trees.set_instance_transform(i, tree_positions[i])
    var trunk_instance := MultiMeshInstance3D.new()
    trunk_instance.multimesh = trees
    var trunk_mat := StandardMaterial3D.new()
    trunk_mat.albedo_color = Color(0.24, 0.13, 0.07)
    trunk_instance.material_override = trunk_mat
    add_child(trunk_instance)
    crowns.instance_count = crown_positions.size()
    for i in range(crown_positions.size()):
        crowns.set_instance_transform(i, crown_positions[i])
    var crown_instance := MultiMeshInstance3D.new()
    crown_instance.multimesh = crowns
    var crown_mat := StandardMaterial3D.new()
    crown_mat.albedo_color = Color(0.055, 0.19, 0.09)
    crown_mat.roughness = 1.0
    crown_instance.material_override = crown_mat
    add_child(crown_instance)
    rocks.instance_count = rock_positions.size()
    for i in range(rock_positions.size()):
        rocks.set_instance_transform(i, rock_positions[i])
    var rock_instance := MultiMeshInstance3D.new()
    rock_instance.multimesh = rocks
    var rock_mat := StandardMaterial3D.new()
    rock_mat.albedo_color = Color(0.31, 0.33, 0.34)
    rock_mat.roughness = 1.0
    rock_instance.material_override = rock_mat
    add_child(rock_instance)
    var post_mesh := BoxMesh.new()
    post_mesh.size = Vector3(0.18, 1.0, 0.18)
    var posts := MultiMesh.new()
    posts.transform_format = MultiMesh.TRANSFORM_3D
    posts.mesh = post_mesh
    var post_transforms: Array[Transform3D] = []
    for i in range(0, 190):
        var z := -float(i) * 5.2
        var center := _road_x(z)
        for side in [-1.0, 1.0]:
            var x: float = center + side * 6.1
            post_transforms.append(Transform3D(Basis(), Vector3(x, _height(x, z) + 0.55, z)))
    posts.instance_count = post_transforms.size()
    for i in range(post_transforms.size()):
        posts.set_instance_transform(i, post_transforms[i])
    var post_instance := MultiMeshInstance3D.new()
    post_instance.multimesh = posts
    var post_mat := StandardMaterial3D.new()
    post_mat.albedo_color = Color(0.82, 0.78, 0.64)
    post_instance.material_override = post_mat
    add_child(post_instance)

func _make_road_curbs() -> void:
    # Alternating red/white race kerbs make road edges readable at speed.
    for side in [-1.0, 1.0]:
        for z in range(-996, 96, 8):
            var center := _road_x(float(z) - 2.0)
            var x: float = center + side * 4.78
            var curb := _box(self, Vector3(0.42, 0.13, 4.0), Vector3(x, _raw_height(center, float(z)) + 0.39, float(z) - 2.0), Color(0.78, 0.10, 0.075) if int(absf(float(z)) / 8.0) % 2 == 0 else Color(0.88, 0.88, 0.82))
            curb.rotation.y = atan2(_road_x(float(z) - 6.0) - center, -6.0)
            var curb_mat := curb.material_override as StandardMaterial3D
            curb_mat.roughness = 0.72
            curb_mat.metallic = 0.02

func _make_roadside_details() -> void:
    # Continuous steel safety rails follow the road edge and make the route read as a race circuit.
    for side in [-1.0, 1.0]:
        var rail_surface := SurfaceTool.new()
        rail_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
        for z in range(-996, 96, 3):
            var z_next := float(z - 3)
            var center_a := _road_x(float(z))
            var center_b := _road_x(z_next)
            var x_a: float = center_a + side * 6.0
            var x_b: float = center_b + side * 6.0
            var y_a := maxf(_height(x_a, z), _height(x_a + side * 0.3, z)) + 0.95
            var y_b := maxf(_height(x_b, z_next), _height(x_b + side * 0.3, z_next)) + 0.95
            var a := Vector3(x_a, y_a, z)
            var b := Vector3(x_a + side * 0.12, y_a + 0.12, z)
            var c := Vector3(x_b, y_b, z_next)
            var d := Vector3(x_b + side * 0.12, y_b + 0.12, z_next)
            for vertex in [a, c, b, b, c, d]:
                rail_surface.set_color(Color(0.58, 0.64, 0.68))
                rail_surface.add_vertex(vertex)
        rail_surface.generate_normals()
        var rail := MeshInstance3D.new()
        rail.mesh = rail_surface.commit()
        var rail_mat := StandardMaterial3D.new()
        rail_mat.vertex_color_use_as_albedo = true
        rail_mat.metallic = 0.72
        rail_mat.roughness = 0.32
        rail.material_override = rail_mat
        add_child(rail)
    # Painted edge strips and reflectors.
    for z in range(-990, 90, 12):
        var center := _road_x(float(z))
        for side in [-1.0, 1.0]:
            var x: float = center + side * 4.72
            var marker := _box(self, Vector3(0.12, 0.035, 2.2), Vector3(x, _height(x, z) + 0.49, float(z)), Color(0.82, 0.84, 0.82))
            marker.rotation.y = atan2(_road_x(float(z - 4)) - center, -4.0)
            var reflector := _box(self, Vector3(0.10, 0.24, 0.08), Vector3(center + side * 6.0, _height(center + side * 6.0, z) + 1.15, float(z)), Color(1.0, 0.62, 0.18))
            var reflector_mat := reflector.material_override as StandardMaterial3D
            reflector_mat.emission_enabled = true
            reflector_mat.emission = Color(0.55, 0.18, 0.025)

func _make_mountain_backdrop() -> void:
    # Layered distant ridgelines add depth without heavy geometry on mobile.
    var rng := RandomNumberGenerator.new()
    rng.seed = 77311
    for layer_index in range(3):
        var surface := SurfaceTool.new()
        surface.begin(Mesh.PRIMITIVE_TRIANGLES)
        var base_z := -1020.0 - float(layer_index) * 35.0
        var base_color: Color = [Color(0.18, 0.25, 0.29), Color(0.15, 0.22, 0.25), Color(0.11, 0.17, 0.19)][layer_index]
        var x := -260.0
        while x < 261.0:
            var width := rng.randf_range(18.0, 42.0)
            var peak := rng.randf_range(24.0, 76.0) - float(layer_index) * 8.0
            var a := Vector3(x, -2.0, base_z)
            var b := Vector3(x + width * 0.5, peak, base_z - rng.randf_range(0.0, 7.0))
            var c := Vector3(x + width, -2.0, base_z)
            surface.set_color(base_color.darkened(rng.randf_range(0.0, 0.18)))
            surface.add_vertex(a)
            surface.add_vertex(b)
            surface.add_vertex(c)
            x += width
        surface.generate_normals()
        var ridge := MeshInstance3D.new()
        ridge.mesh = surface.commit()
        var mat := StandardMaterial3D.new()
        mat.vertex_color_use_as_albedo = true
        mat.roughness = 1.0
        ridge.material_override = mat
        add_child(ridge)

func _make_bike() -> void:
    bike = CharacterBody3D.new()
    bike.position = Vector3(_road_x(0.0), 2.0, 0.0)
    var collision := CollisionShape3D.new()
    var shape := CapsuleShape3D.new()
    shape.radius = 0.55
    shape.height = 2.0
    collision.shape = shape
    collision.position.y = 1.0
    bike.add_child(collision)
    add_child(bike)
    var frame := Node3D.new()
    bike_frame = frame
    bike_visual = frame
    frame.scale = Vector3(1.18, 1.18, 1.18)
    bike.add_child(frame)
    _box(frame, Vector3(0.38, 0.3, 1.5), Vector3(0, 1.05, 0), Color(0.86, 0.12, 0.06))
    _box(frame, Vector3(0.58, 0.42, 0.66), Vector3(0, 1.43, -0.18), Color(0.94, 0.24, 0.035))
    _box(frame, Vector3(0.12, 0.48, 0.55), Vector3(-0.27, 1.18, 0.02), Color(0.78, 0.08, 0.025))
    _box(frame, Vector3(0.12, 0.48, 0.55), Vector3(0.27, 1.18, 0.02), Color(0.78, 0.08, 0.025))
    _box(frame, Vector3(0.42, 0.42, 0.48), Vector3(0, 0.91, 0.0), Color(0.24, 0.26, 0.28))
    _box(frame, Vector3(0.16, 0.16, 0.82), Vector3(0.31, 0.91, 0.54), Color(0.42, 0.44, 0.46))
    _box(frame, Vector3(0.34, 0.45, 0.5), Vector3(0, 1.32, -0.48), Color(0.92, 0.2, 0.04))
    _box(frame, Vector3(0.44, 0.12, 0.55), Vector3(0, 1.48, 0.38), Color(0.08, 0.09, 0.11))
    for wheel_z in [-0.78, 0.78]:
        var wheel := MeshInstance3D.new()
        var torus := TorusMesh.new()
        torus.inner_radius = 0.32
        torus.outer_radius = 0.43
        wheel.mesh = torus
        wheel.position = Vector3(0, 0.48, wheel_z)
        wheel.rotation_degrees.y = 90
        var wheel_material := StandardMaterial3D.new()
        wheel_material.albedo_color = Color(0.025, 0.03, 0.035)
        wheel.material_override = wheel_material
        frame.add_child(wheel)
        wheels.append(wheel)
        var hub := MeshInstance3D.new()
        var hub_mesh := CylinderMesh.new()
        hub_mesh.top_radius = 0.13
        hub_mesh.bottom_radius = 0.13
        hub_mesh.height = 0.16
        hub.mesh = hub_mesh
        hub.position = wheel.position
        hub.rotation_degrees.z = 90
        var hub_material := StandardMaterial3D.new()
        hub_material.albedo_color = Color(0.65, 0.68, 0.7)
        hub.material_override = hub_material
        frame.add_child(hub)
    _box(frame, Vector3(0.10, 0.92, 0.11), Vector3(-0.22, 0.98, -0.68), Color(0.62, 0.66, 0.7))
    _box(frame, Vector3(0.10, 0.92, 0.11), Vector3(0.22, 0.98, -0.68), Color(0.62, 0.66, 0.7))
    _box(frame, Vector3(1.02, 0.09, 0.12), Vector3(0, 1.86, -0.68), Color(0.12, 0.13, 0.15))
    _box(frame, Vector3(0.72, 0.10, 0.56), Vector3(0, 1.02, -0.92), Color(0.88, 0.15, 0.04))
    var lamp := MeshInstance3D.new()
    lamp.mesh = SphereMesh.new()
    lamp.scale = Vector3(0.22, 0.18, 0.08)
    lamp.position = Vector3(0, 1.42, -0.94)
    var lamp_material := StandardMaterial3D.new()
    lamp_material.albedo_color = Color(1.0, 0.88, 0.55)
    lamp_material.emission_enabled = true
    lamp_material.emission = Color(1.0, 0.65, 0.25)
    lamp.material_override = lamp_material
    frame.add_child(lamp)
    rider_root = Node3D.new()
    rider_root.scale = Vector3(1.08, 1.08, 1.08)
    bike.add_child(rider_root)
    _box(rider_root, Vector3(0.42, 0.62, 0.34), Vector3(0, 1.88, 0.12), Color(0.06, 0.16, 0.3))
    _box(frame, Vector3(0.16, 0.62, 0.16), Vector3(-0.28, 1.55, -0.22), Color(0.08, 0.09, 0.11))
    _box(frame, Vector3(0.16, 0.62, 0.16), Vector3(0.28, 1.55, -0.22), Color(0.08, 0.09, 0.11))
    var rider_torso := MeshInstance3D.new()
    var torso_mesh := CapsuleMesh.new()
    torso_mesh.radius = 0.25
    torso_mesh.height = 0.85
    rider_torso.mesh = torso_mesh
    rider_torso.position = Vector3(0, 2.18, 0.24)
    rider_torso.rotation_degrees.x = -24
    var jacket := StandardMaterial3D.new()
    jacket.albedo_color = Color(0.04, 0.17, 0.32)
    rider_torso.material_override = jacket
    rider_root.add_child(rider_torso)
    rider_arm_l = Node3D.new()
    rider_arm_r = Node3D.new()
    rider_arm_l.position = Vector3(-0.24, 2.32, 0.05)
    rider_arm_r.position = Vector3(0.24, 2.32, 0.05)
    rider_root.add_child(rider_arm_l)
    rider_root.add_child(rider_arm_r)
    # Arms angle forward and down so the gloves meet the two handlebar grips.
    var left_arm := _box(rider_arm_l, Vector3(0.14, 0.62, 0.14), Vector3(0, -0.31, -0.43), Color(0.08, 0.1, 0.13))
    left_arm.rotation_degrees.x = -43
    var right_arm := _box(rider_arm_r, Vector3(0.14, 0.62, 0.14), Vector3(0, -0.31, -0.43), Color(0.08, 0.1, 0.13))
    right_arm.rotation_degrees.x = -43
    rider_leg_l = Node3D.new()
    rider_leg_r = Node3D.new()
    rider_leg_l.position = Vector3(-0.20, 1.82, 0.22)
    rider_leg_r.position = Vector3(0.20, 1.82, 0.22)
    rider_root.add_child(rider_leg_l)
    rider_root.add_child(rider_leg_r)
    _box(rider_leg_l, Vector3(0.17, 0.56, 0.18), Vector3(0, -0.28, -0.18), Color(0.07, 0.08, 0.1)).rotation_degrees.x = -48
    _box(rider_leg_r, Vector3(0.17, 0.56, 0.18), Vector3(0, -0.28, -0.18), Color(0.07, 0.08, 0.1)).rotation_degrees.x = -48
    var neck := MeshInstance3D.new()
    var neck_mesh := CylinderMesh.new()
    neck_mesh.top_radius = 0.105
    neck_mesh.bottom_radius = 0.12
    neck_mesh.height = 0.20
    neck.mesh = neck_mesh
    neck.position = Vector3(0, 2.52, 0.16)
    var neck_material := StandardMaterial3D.new()
    neck_material.albedo_color = Color(0.10, 0.12, 0.15)
    neck.material_override = neck_material
    rider_root.add_child(neck)
    var chest_panel := _box(rider_root, Vector3(0.28, 0.34, 0.045), Vector3(0, 2.20, 0.015), Color(0.10, 0.28, 0.46))
    chest_panel.rotation_degrees.x = -24
    # Gloves sit directly on the handlebar grips, rather than floating beside the tank.
    for side in [-1.0, 1.0]:
        var glove := MeshInstance3D.new()
        var glove_mesh := SphereMesh.new()
        glove.mesh = glove_mesh
        glove.scale = Vector3(0.105, 0.09, 0.13)
        glove.position = Vector3(side * 0.46, 1.88, -0.68)
        var glove_material := StandardMaterial3D.new()
        glove_material.albedo_color = Color(0.035, 0.04, 0.05)
        glove.material_override = glove_material
        rider_root.add_child(glove)
        var boot := _box(rider_root, Vector3(0.19, 0.16, 0.32), Vector3(side * 0.23, 1.26, -0.16), Color(0.025, 0.03, 0.04))
        boot.rotation_degrees.x = -12
    var helmet := MeshInstance3D.new()
    helmet.mesh = SphereMesh.new()
    helmet.scale = Vector3(0.25, 0.28, 0.25)
    helmet.position = Vector3(0, 2.70, 0.02)
    var helmet_material := StandardMaterial3D.new()
    helmet_material.albedo_color = Color(0.95, 0.55, 0.04)
    helmet.material_override = helmet_material
    rider_root.add_child(helmet)
    var visor := _box(rider_root, Vector3(0.31, 0.105, 0.055), Vector3(0, 2.68, -0.205), Color(0.035, 0.075, 0.10))
    visor.rotation_degrees.x = -8
    _make_rider_gear()
    _make_rider_ik_rig()

func _make_rider_ik_rig() -> void:
    # A real Godot Skeleton3D with four two-joint chains. Limb meshes are
    # attached to bones, so SkeletonIK3D moves the visible arms and legs.
    rider_arm_l.visible = false
    rider_arm_r.visible = false
    rider_leg_l.visible = false
    rider_leg_r.visible = false
    rider_skeleton = Skeleton3D.new()
    rider_skeleton.name = "RiderSkeleton"
    rider_root.add_child(rider_skeleton)

    var left_arm := _add_rider_bone("LeftArm", -1, Vector3(-0.29, 2.36, 0.08))
    var left_fore := _add_rider_bone("LeftForeArm", left_arm, Vector3(-0.10, -0.30, -0.35))
    _add_rider_bone("LeftHand", left_fore, Vector3(-0.06, -0.17, -0.41))
    var right_arm := _add_rider_bone("RightArm", -1, Vector3(0.29, 2.36, 0.08))
    var right_fore := _add_rider_bone("RightForeArm", right_arm, Vector3(0.10, -0.30, -0.35))
    _add_rider_bone("RightHand", right_fore, Vector3(0.06, -0.17, -0.41))

    var left_hip := _add_rider_bone("LeftUpLeg", -1, Vector3(-0.20, 1.82, 0.22))
    var left_knee := _add_rider_bone("LeftLeg", left_hip, Vector3(-0.04, -0.30, -0.16))
    _add_rider_bone("LeftFoot", left_knee, Vector3(-0.02, -0.26, -0.22))
    var right_hip := _add_rider_bone("RightUpLeg", -1, Vector3(0.20, 1.82, 0.22))
    var right_knee := _add_rider_bone("RightLeg", right_hip, Vector3(0.04, -0.30, -0.16))
    _add_rider_bone("RightFoot", right_knee, Vector3(0.02, -0.26, -0.22))

    _attach_rider_limb("LeftArm", Vector3(-0.10, -0.30, -0.35), 0.075, Color(0.045, 0.12, 0.20))
    _attach_rider_limb("LeftForeArm", Vector3(-0.06, -0.17, -0.41), 0.068, Color(0.07, 0.085, 0.10))
    _attach_rider_limb("RightArm", Vector3(0.10, -0.30, -0.35), 0.075, Color(0.045, 0.12, 0.20))
    _attach_rider_limb("RightForeArm", Vector3(0.06, -0.17, -0.41), 0.068, Color(0.07, 0.085, 0.10))
    _attach_rider_limb("LeftUpLeg", Vector3(-0.04, -0.30, -0.16), 0.105, Color(0.045, 0.12, 0.20))
    _attach_rider_limb("LeftLeg", Vector3(-0.02, -0.26, -0.22), 0.085, Color(0.07, 0.085, 0.10))
    _attach_rider_limb("RightUpLeg", Vector3(0.04, -0.30, -0.16), 0.105, Color(0.045, 0.12, 0.20))
    _attach_rider_limb("RightLeg", Vector3(0.02, -0.26, -0.22), 0.085, Color(0.07, 0.085, 0.10))

    _start_rider_ik("LeftArm", "LeftHand", "left_arm", Vector3(-0.46, 1.88, -0.68))
    _start_rider_ik("RightArm", "RightHand", "right_arm", Vector3(0.46, 1.88, -0.68))
    _start_rider_ik("LeftUpLeg", "LeftFoot", "left_leg", Vector3(-0.23, 1.17, -0.28))
    _start_rider_ik("RightUpLeg", "RightFoot", "right_leg", Vector3(0.23, 1.17, -0.28))
    _update_rider_ik()

func _add_rider_bone(bone_name: String, parent_index: int, local_position: Vector3) -> int:
    var index := rider_skeleton.get_bone_count()
    rider_skeleton.add_bone(bone_name)
    rider_skeleton.set_bone_parent(index, parent_index)
    rider_skeleton.set_bone_rest(index, Transform3D(Basis.IDENTITY, local_position))
    return index

func _attach_rider_limb(bone_name: String, child_offset: Vector3, radius: float, color: Color) -> void:
    var attachment := BoneAttachment3D.new()
    attachment.name = bone_name + "Visual"
    attachment.bone_name = bone_name
    rider_skeleton.add_child(attachment)
    var segment := MeshInstance3D.new()
    var capsule := CapsuleMesh.new()
    capsule.radius = radius
    capsule.height = maxf(0.25, child_offset.length() + radius * 2.0)
    segment.mesh = capsule
    segment.position = child_offset * 0.5
    segment.rotation = Quaternion(Vector3.UP, child_offset.normalized()).get_euler()
    var material := StandardMaterial3D.new()
    material.albedo_color = color
    material.roughness = 0.68
    segment.material_override = material
    attachment.add_child(segment)

func _start_rider_ik(root_bone: String, tip_bone: String, target_key: String, target_position: Vector3) -> void:
    var target := Node3D.new()
    target.name = "RiderIKTarget_" + target_key
    bike.add_child(target)
    target.global_position = rider_root.to_global(target_position)
    rider_ik_targets[target_key] = target
    var solver := SkeletonIK3D.new()
    solver.name = "RiderIK_" + target_key
    solver.root_bone = root_bone
    solver.tip_bone = tip_bone
    solver.target_node = rider_skeleton.get_path_to(target)
    solver.override_tip_basis = true
    solver.use_magnet = true
    solver.magnet = Vector3(0.0, 0.35, -0.5) if "arm" in target_key else Vector3(0.0, 0.2, 0.45)
    rider_skeleton.add_child(solver)
    solver.start()

func _update_rider_ik() -> void:
    if rider_root == null or bike == null:
        return
    # IK targets are siblings of the rider root under the bike. Convert each
    # rider-local grip/peg point through the rider transform so the solver
    # receives a world-space target even when the rider is scaled or leaned.
    var target_points := {
        "left_arm": Vector3(-0.46 + steer * 0.12, 1.88, -0.68),
        "right_arm": Vector3(0.46 + steer * 0.12, 1.88, -0.68),
        "left_leg": Vector3(-0.23, 1.17, -0.28),
        "right_leg": Vector3(0.23, 1.17, -0.28)
    }
    for key in target_points:
        if rider_ik_targets.has(key):
            var target := rider_ik_targets[key] as Node3D
            target.global_position = rider_root.to_global(target_points[key])

func _make_rider_gear() -> void:
    # Add layered racing suit details to the articulated seated rider.
    var suit_dark := Color(0.025, 0.045, 0.065)
    var suit_blue := Color(0.045, 0.22, 0.39)
    var carbon := Color(0.07, 0.085, 0.10)
    var metal := Color(0.42, 0.48, 0.53)
    var shoulder_l := _box(rider_root, Vector3(0.25, 0.22, 0.27), Vector3(-0.29, 2.37, 0.08), suit_blue)
    shoulder_l.rotation_degrees.z = -18
    var shoulder_r := _box(rider_root, Vector3(0.25, 0.22, 0.27), Vector3(0.29, 2.37, 0.08), suit_blue)
    shoulder_r.rotation_degrees.z = 18
    var chest := _box(rider_root, Vector3(0.29, 0.30, 0.07), Vector3(0, 2.19, -0.015), metal)
    chest.rotation_degrees.x = -24
    var chest_inner := _box(rider_root, Vector3(0.20, 0.22, 0.035), Vector3(0, 2.19, -0.06), carbon)
    chest_inner.rotation_degrees.x = -24
    for side in [-1.0, 1.0]:
        var glove_cuff := _box(rider_root, Vector3(0.13, 0.12, 0.14), Vector3(side * 0.45, 1.91, -0.59), suit_blue)
        glove_cuff.rotation_degrees.x = -35
    # Helmet shell, crown ridge and chin guard details.
    var helmet_ridge := _box(rider_root, Vector3(0.08, 0.10, 0.30), Vector3(0, 2.91, 0.015), Color(0.78, 0.10, 0.045))
    helmet_ridge.rotation_degrees.x = -8
    var chin := _box(rider_root, Vector3(0.22, 0.10, 0.13), Vector3(0, 2.57, -0.14), suit_dark)
    chin.rotation_degrees.x = -12
    var back_plate := _box(rider_root, Vector3(0.24, 0.42, 0.07), Vector3(0, 2.12, 0.39), carbon)
    back_plate.rotation_degrees.x = -24

func _make_sport_bike() -> void:
    sport_visual = Node3D.new()
    sport_visual.scale = Vector3(1.18, 1.18, 1.18)
    bike.add_child(sport_visual)
    sport_visual.visible = false
    _box(sport_visual, Vector3(0.42, 0.22, 1.62), Vector3(0, 1.10, 0), Color(0.035, 0.12, 0.24))
    _box(sport_visual, Vector3(0.62, 0.42, 0.74), Vector3(0, 1.42, -0.18), Color(0.025, 0.32, 0.72))
    _box(sport_visual, Vector3(0.52, 0.20, 0.74), Vector3(0, 1.30, 0.55), Color(0.025, 0.035, 0.055))
    _box(sport_visual, Vector3(0.54, 0.40, 0.58), Vector3(0, 1.22, -0.68), Color(0.04, 0.22, 0.48))
    _box(sport_visual, Vector3(0.16, 0.50, 0.55), Vector3(-0.30, 1.15, -0.20), Color(0.02, 0.24, 0.52))
    _box(sport_visual, Vector3(0.16, 0.50, 0.55), Vector3(0.30, 1.15, -0.20), Color(0.02, 0.24, 0.52))
    _box(sport_visual, Vector3(0.34, 0.38, 0.42), Vector3(0, 0.88, 0.0), Color(0.20, 0.22, 0.25))
    _box(sport_visual, Vector3(0.12, 0.78, 0.12), Vector3(-0.22, 0.99, -0.70), Color(0.65, 0.68, 0.72))
    _box(sport_visual, Vector3(0.12, 0.78, 0.12), Vector3(0.22, 0.99, -0.70), Color(0.65, 0.68, 0.72))
    _box(sport_visual, Vector3(0.82, 0.07, 0.12), Vector3(0, 1.77, -0.68), Color(0.06, 0.07, 0.09))
    for wheel_z in [-0.80, 0.80]:
        var wheel := MeshInstance3D.new()
        var tire := TorusMesh.new()
        tire.inner_radius = 0.34
        tire.outer_radius = 0.43
        wheel.mesh = tire
        wheel.position = Vector3(0, 0.48, wheel_z)
        wheel.rotation_degrees.y = 90
        var tire_mat := StandardMaterial3D.new()
        tire_mat.albedo_color = Color(0.012, 0.014, 0.018)
        wheel.material_override = tire_mat
        sport_visual.add_child(wheel)
        sport_wheels.append(wheel)
        var rim := MeshInstance3D.new()
        var rim_mesh := CylinderMesh.new()
        rim_mesh.top_radius = 0.19
        rim_mesh.bottom_radius = 0.19
        rim_mesh.height = 0.12
        rim.mesh = rim_mesh
        rim.position = wheel.position
        rim.rotation_degrees.z = 90
        var rim_mat := StandardMaterial3D.new()
        rim_mat.albedo_color = Color(0.10, 0.12, 0.15)
        rim_mat.metallic = 0.85
        rim.material_override = rim_mat
        sport_visual.add_child(rim)
    var lamp := MeshInstance3D.new()
    lamp.mesh = SphereMesh.new()
    lamp.scale = Vector3(0.22, 0.10, 0.06)
    lamp.position = Vector3(0, 1.43, -0.99)
    var lamp_mat := StandardMaterial3D.new()
    lamp_mat.albedo_color = Color(0.72, 0.90, 1.0)
    lamp_mat.emission_enabled = true
    lamp_mat.emission = Color(0.35, 0.65, 1.0)
    lamp.material_override = lamp_mat
    sport_visual.add_child(lamp)

func _load_optional_imported_models() -> void:
    var dirt_path := "res://assets/bikes/dirt-bike.glb"
    var sport_path := "res://assets/bikes/sport-bike.glb"
    var rider_path := "res://assets/rider/rider-rigged.glb"
    if ResourceLoader.exists(dirt_path):
        var dirt_pack := load(dirt_path) as PackedScene
        if dirt_pack != null:
            var dirt_model := dirt_pack.instantiate() as Node3D
            if dirt_model != null:
                dirt_model.name = "ImportedDirtBike"
                dirt_model.position = Vector3.ZERO
                bike_visual.add_child(dirt_model)
                for child in bike_visual.get_children():
                    if child != dirt_model and child is Node3D:
                        (child as Node3D).visible = false
    if ResourceLoader.exists(sport_path):
        var sport_pack := load(sport_path) as PackedScene
        if sport_pack != null:
            var sport_model := sport_pack.instantiate() as Node3D
            if sport_model != null:
                sport_model.name = "ImportedSportBike"
                sport_model.position = Vector3.ZERO
                sport_visual.add_child(sport_model)
                for child in sport_visual.get_children():
                    if child != sport_model and child is Node3D:
                        (child as Node3D).visible = false

    # Load the licensed, skinned Poly Molly rider; keep the primitive rider hidden.
    if ResourceLoader.exists(rider_path):
        var rider_pack := load(rider_path) as PackedScene
        if rider_pack != null:
            imported_rider = rider_pack.instantiate() as Node3D
            if imported_rider != null:
                imported_rider.name = "ImportedSkinnedRider"
                imported_rider.position = Vector3(0.0, 0.08, 0.12)
                imported_rider.scale = Vector3.ONE * 1.30
                bike.add_child(imported_rider)
                if rider_root != null:
                    rider_root.visible = false
                imported_rider_skeleton = imported_rider.find_child("Skeleton3D", true, false) as Skeleton3D
                var rider_anim := imported_rider.find_child("AnimationPlayer", true, false) as AnimationPlayer
                if rider_anim != null:
                    var chosen := ""
                    for clip in ["Drive Low", "Sit Low", "Idle"]:
                        if rider_anim.has_animation(clip):
                            chosen = clip
                            break
                    if chosen != "":
                        rider_anim.play(chosen)
                if imported_rider_skeleton != null:
                    _setup_imported_rider_ik(imported_rider_skeleton)

func _setup_imported_rider_ik(skeleton: Skeleton3D) -> void:
    # Real Skeleton3D bone-chain IK: arms reach the grips and legs reach the pegs.
    var chains := [
        {"name":"left_arm", "root":"LeftArm", "tip":"LeftHand", "target":Vector3(-0.48, 2.18, -0.80)},
        {"name":"right_arm", "root":"RightArm", "tip":"RightHand", "target":Vector3(0.48, 2.18, -0.80)},
        {"name":"left_leg", "root":"LeftUpLeg", "tip":"LeftFoot", "target":Vector3(-0.34, 1.08, 0.08)},
        {"name":"right_leg", "root":"RightUpLeg", "tip":"RightFoot", "target":Vector3(0.34, 1.08, 0.08)}
    ]
    for chain in chains:
        if skeleton.find_bone(chain.root) < 0 or skeleton.find_bone(chain.tip) < 0:
            continue
        var target := Node3D.new()
        target.name = "IKTarget_" + chain.name
        target.position = chain.target
        bike.add_child(target)
        rider_ik_targets[chain.name] = target
        var solver := SkeletonIK3D.new()
        solver.name = "IK_" + chain.name
        solver.root_bone = chain.root
        solver.tip_bone = chain.tip
        solver.target_node = skeleton.get_path_to(target)
        solver.override_tip_basis = true
        solver.use_magnet = true
        solver.magnet = Vector3(0.0, 0.35, -0.5) if "arm" in chain.name else Vector3(0.0, 0.2, 0.45)
        skeleton.add_child(solver)
        solver.start()

func _make_camera() -> void:
    camera = Camera3D.new()
    camera.position = bike.position + Vector3(0, 3.0, 5.6)
    camera.fov = 61.0
    camera.current = true
    add_child(camera)

func _make_ui() -> void:
    var layer := CanvasLayer.new()
    add_child(layer)

    var panel := PanelContainer.new()
    panel.position = Vector2(18, 16)
    panel.custom_minimum_size = Vector2(250, 0)
    var panel_style := StyleBoxFlat.new()
    panel_style.bg_color = Color(0.015, 0.035, 0.055, 0.78)
    panel_style.border_color = Color(0.22, 0.72, 0.96, 0.9)
    panel_style.set_border_width_all(2)
    panel_style.set_corner_radius_all(12)
    panel.add_theme_stylebox_override("panel", panel_style)
    layer.add_child(panel)
    var column := VBoxContainer.new()
    column.add_theme_constant_override("separation", 3)
    panel.add_child(column)
    var title := Label.new()
    title.text = "DZ MOTO VERSE"
    title.add_theme_font_size_override("font_size", 19)
    title.add_theme_color_override("font_color", Color(0.45, 0.85, 1.0))
    column.add_child(title)
    mode_label = Label.new()
    mode_label.text = "DIRT BIKE  •  OFF-ROAD"
    mode_label.add_theme_font_size_override("font_size", 13)
    column.add_child(mode_label)
    checkpoint_label = Label.new()
    checkpoint_label.text = "CHECKPOINT  0 / 4"
    checkpoint_label.add_theme_font_size_override("font_size", 14)
    column.add_child(checkpoint_label)

    var speed_panel := PanelContainer.new()
    speed_panel.anchor_left = 1.0
    speed_panel.anchor_right = 1.0
    speed_panel.offset_left = -190.0
    speed_panel.offset_right = -18.0
    speed_panel.offset_top = 16.0
    speed_panel.offset_bottom = 92.0
    var speed_style := StyleBoxFlat.new()
    speed_style.bg_color = Color(0.012, 0.025, 0.04, 0.82)
    speed_style.border_color = Color(0.12, 0.72, 0.95, 0.95)
    speed_style.set_border_width_all(2)
    speed_style.set_corner_radius_all(14)
    speed_panel.add_theme_stylebox_override("panel", speed_style)
    layer.add_child(speed_panel)
    speed_label = Label.new()
    speed_label.text = "0 km/h"
    speed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    speed_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    speed_label.add_theme_font_size_override("font_size", 28)
    speed_label.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0))
    speed_panel.add_child(speed_label)

    var menu_button := Button.new()
    menu_button.text = "Ⅱ"
    menu_button.add_theme_font_size_override("font_size", 24)
    menu_button.anchor_left = 1.0
    menu_button.anchor_right = 1.0
    menu_button.offset_left = -76.0
    menu_button.offset_right = -18.0
    menu_button.offset_top = 108.0
    menu_button.offset_bottom = 166.0
    menu_button.pressed.connect(_toggle_menu)
    layer.add_child(menu_button)

    _add_touch_button(layer, "BIKE", Vector2(18, -190), "mode")
    _add_touch_button(layer, "◀", Vector2(18, -112), "left")
    _add_touch_button(layer, "▶", Vector2(112, -112), "right")
    _add_touch_button(layer, "REV", Vector2(-310, -112), "reverse")
    _add_touch_button(layer, "BRAKE", Vector2(-210, -112), "brake")
    _add_touch_button(layer, "RIDE", Vector2(-108, -112), "go")

    menu_panel = PanelContainer.new()
    menu_panel.set_anchors_preset(Control.PRESET_CENTER)
    menu_panel.position = Vector2(-145, -105)
    menu_panel.custom_minimum_size = Vector2(290, 210)
    var menu_col := VBoxContainer.new()
    menu_panel.add_child(menu_col)
    var menu_logo := TextureRect.new()
    menu_logo.texture = load("res://assets/dz-moto-verse-logo.svg") as Texture2D
    menu_logo.custom_minimum_size = Vector2(220, 220)
    menu_logo.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
    menu_logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    menu_col.add_child(menu_logo)
    var menu_title := Label.new()
    menu_title.text = "DZ MOTO VERSE"
    menu_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    menu_title.add_theme_font_size_override("font_size", 24)
    menu_col.add_child(menu_title)
    var resume := Button.new()
    resume.text = "RESUME RIDE"
    resume.pressed.connect(_toggle_menu)
    menu_col.add_child(resume)
    var restart := Button.new()
    restart.text = "RESTART TRACK"
    restart.pressed.connect(_restart_track)
    menu_col.add_child(restart)
    layer.add_child(menu_panel)
    menu_panel.visible = false

func _add_touch_button(layer: CanvasLayer, caption: String, offset: Vector2, action: String) -> void:
    var button := Button.new()
    button.text = caption
    var diameter := 88.0
    if action == "go":
        diameter = 112.0
    elif action == "brake" or action == "reverse":
        diameter = 96.0
    button.custom_minimum_size = Vector2(diameter, diameter)
    button.add_theme_font_size_override("font_size", 19 if action != "go" else 22)
    button.add_theme_color_override("font_color", Color.WHITE)
    button.add_theme_color_override("font_pressed_color", Color(1.0, 0.9, 0.45))
    button.focus_mode = Control.FOCUS_NONE
    button.anchor_left = 0.0 if offset.x >= 0.0 else 1.0
    button.anchor_right = button.anchor_left
    button.anchor_top = 1.0
    button.anchor_bottom = 1.0
    button.position = offset
    var normal := StyleBoxFlat.new()
    normal.bg_color = Color(0.015, 0.045, 0.075, 0.84)
    normal.border_color = Color(0.08, 0.68, 0.98, 1.0)
    normal.set_border_width_all(3)
    normal.set_corner_radius_all(int(diameter * 0.5))
    normal.shadow_color = Color(0.0, 0.0, 0.0, 0.5)
    normal.shadow_size = 7
    var pressed := normal.duplicate() as StyleBoxFlat
    pressed.bg_color = Color(0.02, 0.34, 0.62, 0.96)
    pressed.border_color = Color(1.0, 0.86, 0.25, 1.0)
    var hover := normal.duplicate() as StyleBoxFlat
    hover.bg_color = Color(0.04, 0.18, 0.29, 0.94)
    button.add_theme_stylebox_override("normal", normal)
    button.add_theme_stylebox_override("hover", hover)
    button.add_theme_stylebox_override("pressed", pressed)
    button.add_theme_stylebox_override("focus", normal)
    button.mouse_filter = Control.MOUSE_FILTER_IGNORE
    layer.add_child(button)
    touch_controls.append({"button": button, "action": action})

func _input(event: InputEvent) -> void:
    if event is InputEventScreenTouch:
        var tap := event as InputEventScreenTouch
        if tap.pressed:
            for item in touch_controls:
                var control := item["button"] as Control
                if control.get_global_rect().has_point(tap.position):
                    var action: String = item["action"]
                    finger_actions[tap.index] = action
                    if action == "mode":
                        _toggle_bike_mode()
                    else:
                        touch[action] = true
                    break
        elif finger_actions.has(tap.index):
            finger_actions.erase(tap.index)
            for action in ["left", "right", "go", "brake", "reverse"]:
                touch[action] = false
            for held_action in finger_actions.values():
                if held_action in touch:
                    touch[held_action] = true

func _toggle_bike_mode() -> void:
    bike_mode = 1 - bike_mode
    if bike_mode == 0:
        bike_visual.visible = true
        sport_visual.visible = false
        mode_label.text = "DIRT BIKE  •  OFF-ROAD"
    else:
        bike_visual.visible = false
        sport_visual.visible = true
        mode_label.text = "SPORT BIKE  •  ROAD"

func _physics_process(delta: float) -> void:
    if bike == null or not game_started:
        return
    var go: bool = Input.is_action_pressed("accelerate") or bool(touch["go"])
    var stop: bool = Input.is_action_pressed("brake") or bool(touch["brake"])
    var reverse: bool = Input.is_action_pressed("reverse") or bool(touch["reverse"])
    var left: bool = Input.is_action_pressed("steer_left") or bool(touch["left"])
    var right: bool = Input.is_action_pressed("steer_right") or bool(touch["right"])
    if reverse:
        speed = move_toward(speed, -8.0, 12.0 * delta)
    elif go:
        speed = move_toward(speed, MAX_SPEED, 16.0 * delta)
    else:
        speed = move_toward(speed, 0.0, 8.0 * delta)
    if stop:
        speed = move_toward(speed, 0.0, 28.0 * delta)
    steer = move_toward(steer, float(right) - float(left), 5.0 * delta)
    bike.velocity.x = steer * speed * 0.58
    bike.velocity.z = -speed
    bike.velocity.y = 0.0
    bike.move_and_slide()
    _update_rider_ik()
    var road_center := _road_x(bike.position.z)
    bike.position.x = clampf(bike.position.x, road_center - 7.5, road_center + 7.5)
    if bike.position.z < TRACK_END_Z:
        bike.position.z = 0.0
        bike.position.x = _road_x(0.0)
        speed = 0.0
    var rear_origin := bike.global_position + Vector3(0.0, 2.8, 0.78)
    var front_origin := bike.global_position + Vector3(0.0, 2.8, -0.78)
    var rear_query := PhysicsRayQueryParameters3D.create(rear_origin, rear_origin + Vector3.DOWN * 5.0)
    var front_query := PhysicsRayQueryParameters3D.create(front_origin, front_origin + Vector3.DOWN * 5.0)
    rear_query.exclude = [bike.get_rid()]
    front_query.exclude = [bike.get_rid()]
    var rear_hit := get_world_3d().direct_space_state.intersect_ray(rear_query)
    var front_hit := get_world_3d().direct_space_state.intersect_ray(front_query)
    var rear_ground := float(rear_hit.position.y) if not rear_hit.is_empty() else _height(bike.position.x, bike.position.z + 0.78)
    var front_ground := float(front_hit.position.y) if not front_hit.is_empty() else _height(bike.position.x, bike.position.z - 0.78)
    var rear_target := rear_ground + 1.02
    var front_target := front_ground + 1.02
    var rear_force := (rear_target - (bike.position.y + rear_suspension)) * 58.0 - rear_suspension_velocity * 13.0
    var front_force := (front_target - (bike.position.y + front_suspension)) * 64.0 - front_suspension_velocity * 14.0
    rear_suspension_velocity += rear_force * delta
    front_suspension_velocity += front_force * delta
    rear_suspension = clampf(rear_suspension + rear_suspension_velocity * delta, -0.34, 0.34)
    front_suspension = clampf(front_suspension + front_suspension_velocity * delta, -0.34, 0.34)
    var target_y := (rear_target + front_target) * 0.5
    var spring_force := (target_y - bike.position.y) * 34.0 - suspension_velocity * 9.5
    suspension_velocity += spring_force * delta
    bike.position.y += suspension_velocity * delta
    suspension_offset = (front_suspension + rear_suspension) * 0.5
    suspension_clock += delta * (4.0 + speed * 0.22)
    var braking_pitch := 0.055 if stop else 0.0
    var suspension_bob := sin(suspension_clock) * (0.018 + speed * 0.0009)
    bike.rotation.z = lerpf(bike.rotation.z, -steer * 0.30, 5.0 * delta)
    bike.rotation.y = lerpf(bike.rotation.y, -steer * 0.18, 4.0 * delta)
    var terrain_pitch := atan2(front_ground - rear_ground, 1.56)
    bike.rotation.x = lerpf(bike.rotation.x, terrain_pitch + braking_pitch + suspension_offset * 0.12, 4.0 * delta)
    if bike_frame != null:
        bike_frame.position.y = suspension_bob
        bike_frame.rotation.z = lerpf(bike_frame.rotation.z, -steer * 0.08, 4.0 * delta)
    for i in range(wheels.size()):
        wheels[i].position.y = 0.48 + (front_suspension if i == 0 else rear_suspension) * 0.55
        wheels[i].rotate_object_local(Vector3.RIGHT, speed * delta * 1.6)
    for i in range(sport_wheels.size()):
        sport_wheels[i].position.y = 0.48 + (front_suspension if i == 0 else rear_suspension) * 0.55
        sport_wheels[i].rotate_object_local(Vector3.RIGHT, speed * delta * 1.6)
    if rider_root != null:
        rider_root.rotation.z = lerpf(rider_root.rotation.z, -steer * 0.12, 5.0 * delta)
        rider_root.rotation.x = lerpf(rider_root.rotation.x, -0.10 - (0.06 if go else 0.0) + (0.04 if stop else 0.0), 3.0 * delta)
    if rider_arm_l != null and rider_arm_r != null:
        rider_arm_l.rotation.x = sin(suspension_clock) * 0.025
        rider_arm_r.rotation.x = -sin(suspension_clock) * 0.025
    if rider_leg_l != null and rider_leg_r != null:
        rider_leg_l.rotation.x = sin(suspension_clock * 0.7) * 0.025
        rider_leg_r.rotation.x = -sin(suspension_clock * 0.7) * 0.025
    camera.position = camera.position.lerp(bike.position + Vector3(0, 3.0, 5.6), 4.2 * delta)
    camera.look_at(bike.position + Vector3(0, 1.45, -4.2))
    speed_label.text = str(round(absf(speed) * 3.6)) + (" km/h  •  REV" if speed < -0.1 else " km/h")
    if checkpoint_label != null:
        checkpoint_label.text = "CHECKPOINT  " + str(checkpoint_index) + " / " + str(checkpoint_zones.size())
    _update_engine_audio(delta)
    _check_checkpoint_progress()

func _make_checkpoints() -> void:
    for i in range(1, 5):
        var z := -float(i) * 190.0
        var center := _road_x(z)
        var gate := Node3D.new()
        gate.position = Vector3(center, _height(center, z), z)
        gate.visible = false
        add_child(gate)
        _box(gate, Vector3(0.22, 3.4, 0.22), Vector3(-5.0, 1.7, 0), Color(0.08, 0.58, 0.75))
        _box(gate, Vector3(0.22, 3.4, 0.22), Vector3(5.0, 1.7, 0), Color(0.08, 0.58, 0.75))
        _box(gate, Vector3(10.2, 0.24, 0.22), Vector3(0, 3.4, 0), Color(0.08, 0.58, 0.75))
        var area := Area3D.new()
        area.position = Vector3(0, 1.5, 0)
        var shape_node := CollisionShape3D.new()
        var shape := BoxShape3D.new()
        shape.size = Vector3(10.0, 4.0, 4.0)
        shape_node.shape = shape
        area.add_child(shape_node)
        gate.add_child(area)
        checkpoint_zones.append(area)

func _check_checkpoint_progress() -> void:
    if checkpoint_index >= checkpoint_zones.size():
        return
    var zone := checkpoint_zones[checkpoint_index]
    if absf(bike.global_position.z - zone.global_position.z) < 5.0 and absf(bike.global_position.x - zone.global_position.x) < 6.0:
        checkpoint_index += 1
        if checkpoint_label != null:
            checkpoint_label.text = "CHECKPOINT  " + str(checkpoint_index) + " / " + str(checkpoint_zones.size())
        _play_checkpoint_tone()

func _toggle_menu() -> void:
    game_started = not game_started
    if menu_panel != null:
        menu_panel.visible = not game_started

func _restart_track() -> void:
    bike.position = Vector3(_road_x(0.0), _height(_road_x(0.0), 0.0) + 1.1, 0.0)
    bike.rotation = Vector3.ZERO
    speed = 0.0
    steer = 0.0
    checkpoint_index = 0
    game_started = true
    if menu_panel != null:
        menu_panel.visible = false

func _make_audio() -> void:
    var generator := AudioStreamGenerator.new()
    generator.mix_rate = 22050.0
    generator.buffer_length = 0.15
    engine_player = AudioStreamPlayer.new()
    engine_player.stream = generator
    engine_player.volume_db = -13.0
    add_child(engine_player)
    engine_player.play()
    engine_playback = engine_player.get_stream_playback() as AudioStreamGeneratorPlayback

func _update_engine_audio(delta: float) -> void:
    if engine_playback == null:
        return
    audio_clock += delta
    var frames := engine_playback.get_frames_available()
    var frequency := 42.0 + absf(speed) * 3.2
    for i in range(frames):
        audio_phase += TAU * frequency / 22050.0
        var envelope := 0.10 + minf(speed / MAX_SPEED, 1.0) * 0.14
        var sample := sin(audio_phase) * envelope + sin(audio_phase * 2.01) * envelope * 0.22
        engine_playback.push_frame(Vector2(sample, sample))

func _play_checkpoint_tone() -> void:
    if engine_playback == null:
        return
    for i in range(900):
        var t := float(i) / 22050.0
        var freq := 660.0 + 260.0 * (float(i) / 900.0)
        var sample := sin(TAU * freq * t) * 0.18
        engine_playback.push_frame(Vector2(sample, sample))