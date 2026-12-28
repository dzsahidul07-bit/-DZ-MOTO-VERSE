extends Node3D

const TRACK_LENGTH := 900.0
var bike: CharacterBody3D
var camera: Camera3D
var speed := 0.0
var steer := 0.0
var speed_label: Label
var touch := {"left": false, "right": false, "go": false, "brake": false}

func _ready() -> void:
    _make_world()
    _make_terrain()
    _make_road()
    _make_bike()
    _make_camera()
    _make_ui()

func _make_world() -> void:
    var env := WorldEnvironment.new()
    var e := Environment.new()
    e.background_mode = Environment.BG_SKY
    e.sky = Sky.new()
    e.sky.sky_material = ProceduralSkyMaterial.new()
    e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    e.ambient_light_color = Color(0.62, 0.72, 0.82)
    e.ambient_light_energy = 0.8
    env.environment = e
    add_child(env)
    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-48, -28, 0)
    sun.light_energy = 1.35
    sun.shadow_enabled = true
    add_child(sun)

func _height(x: float, z: float) -> float:
    return sin(x * 0.035) * 3.0 + cos(z * 0.025) * 2.0 + sin((x + z) * 0.014) * 5.0

func _make_terrain() -> void:
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    var step := 5.0
    for z in range(-1000, 120, 5):
        for x in range(-180, 181, 5):
            var a := Vector3(x, _height(x, z), z)
            var b := Vector3(x + step, _height(x + step, z), z)
            var c := Vector3(x, _height(x, z - step), z - step)
            var d := Vector3(x + step, _height(x + step, z - step), z - step)
            var h := (a.y + b.y + c.y + d.y) * 0.25
            var col := Color(0.18, 0.34, 0.16) if h < 3.0 else Color(0.34, 0.36, 0.34)
            for v in [a, c, b, b, c, d]:
                st.set_color(col)
                st.add_vertex(v)
    st.generate_normals()
    var mesh := st.commit()
    var terrain := MeshInstance3D.new()
    terrain.mesh = mesh
    var material := StandardMaterial3D.new()
    material.vertex_color_use_as_albedo = true
    material.roughness = 1.0
    terrain.material_override = material
    add_child(terrain)

func _road_x(z: float) -> float:
    return sin(z * 0.012) * 25.0 + sin(z * 0.031) * 7.0

func _make_road() -> void:
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    for z in range(-1000, 100, 3):
        var x1 := _road_x(float(z))
        var x2 := _road_x(float(z - 3))
        var a := Vector3(x1 - 5.0, _height(x1, z) + 0.22, z)
        var b := Vector3(x1 + 5.0, _height(x1, z) + 0.22, z)
        var c := Vector3(x2 - 5.0, _height(x2, z - 3) + 0.22, z - 3)
        var d := Vector3(x2 + 5.0, _height(x2, z - 3) + 0.22, z - 3)
        for v in [a, c, b, b, c, d]:
            st.set_color(Color(0.12, 0.13, 0.14))
            st.add_vertex(v)
    st.generate_normals()
    var road := MeshInstance3D.new()
    road.mesh = st.commit()
    var m := StandardMaterial3D.new()
    m.vertex_color_use_as_albedo = true
    m.roughness = 0.95
    road.material_override = m
    add_child(road)

func _box(parent: Node3D, size: Vector3, pos: Vector3, color: Color) -> MeshInstance3D:
    var mesh := BoxMesh.new()
    mesh.size = size
    var obj := MeshInstance3D.new()
    obj.mesh = mesh
    obj.position = pos
    var mat := StandardMaterial3D.new()
    mat.albedo_color = color
    mat.metallic = 0.25
    obj.material_override = mat
    parent.add_child(obj)
    return obj

func _make_bike() -> void:
    bike = CharacterBody3D.new()
    bike.position = Vector3(0, 2, 0)
    add_child(bike)
    var frame := Node3D.new()
    bike.add_child(frame)
    _box(frame, Vector3(0.38, 0.3, 1.5), Vector3(0, 1.05, 0), Color(0.86, 0.12, 0.06))
    _box(frame, Vector3(0.34, 0.45, 0.5), Vector3(0, 1.32, -0.48), Color(0.92, 0.2, 0.04))
    _box(frame, Vector3(0.44, 0.12, 0.55), Vector3(0, 1.48, 0.38), Color(0.08, 0.09, 0.11))
    for z in [-0.78, 0.78]:
        var wheel := MeshInstance3D.new()
        var torus := TorusMesh.new()
        torus.inner_radius = 0.32
        torus.outer_radius = 0.43
        wheel.mesh = torus
        wheel.position = Vector3(0, 0.48, z)
        wheel.rotation_degrees.y = 90
        var wm := StandardMaterial3D.new()
        wm.albedo_color = Color(0.025, 0.03, 0.035)
        wheel.material_override = wm
        frame.add_child(wheel)
    _box(frame, Vector3(0.38, 0.65, 0.32), Vector3(0, 1.88, 0.12), Color(0.06, 0.16, 0.3))
    var helmet := MeshInstance3D.new()
    helmet.mesh = SphereMesh.new()
    helmet.scale = Vector3(0.25, 0.28, 0.25)
    helmet.position = Vector3(0, 2.38, -0.12)
    var hm := StandardMaterial3D.new()
    hm.albedo_color = Color(0.95, 0.55, 0.04)
    helmet.material_override = hm
    frame.add_child(helmet)

func _make_camera() -> void:
    camera = Camera3D.new()
    camera.position = Vector3(0, 5.5, 9)
    camera.current = true
    add_child(camera)

func _make_ui() -> void:
    var layer := CanvasLayer.new()
    add_child(layer)
    var panel := PanelContainer.new()
    panel.position = Vector2(18, 14)
    panel.custom_minimum_size = Vector2(190, 72)
    layer.add_child(panel)
    var col := VBoxContainer.new()
    panel.add_child(col)
    var title := Label.new()
    title.text = "DZ MOTO VERSE"
    title.add_theme_font_size_override("font_size", 20)
    col.add_child(title)
    speed_label = Label.new()
    speed_label.text = "0 km/h"
    col.add_child(speed_label)
    _add_touch_button(layer, "◀", Vector2(24, -112), "left")
    _add_touch_button(layer, "▶", Vector2(112, -112), "right")
    _add_touch_button(layer, "BRAKE", Vector2(-210, -100), "brake")
    _add_touch_button(layer, "RIDE", Vector2(-105, -100), "go")

func _add_touch_button(layer: CanvasLayer, caption: String, offset: Vector2, action: String) -> void:
    var button := Button.new()
    button.text = caption
    button.custom_minimum_size = Vector2(82, 72)
    button.anchor_left = 0.0 if offset.x >= 0 else 1.0
    button.anchor_right = button.anchor_left
    button.anchor_top = 1.0
    button.anchor_bottom = 1.0
    button.position = offset
    button.button_down.connect(func(): touch[action] = true)
    button.button_up.connect(func(): touch[action] = false)
    layer.add_child(button)

func _physics_process(delta: float) -> void:
    if bike == null:
        return
    var go := Input.is_action_pressed("accelerate") or touch.go
    var stop := Input.is_action_pressed("brake") or touch.brake
    var left := Input.is_action_pressed("steer_left") or touch.left
    var right := Input.is_action_pressed("steer_right") or touch.right
    speed = move_toward(speed, 34.0 if go else 0.0, (16.0 if go else 8.0) * delta)
    if stop:
        speed = move_toward(speed, 0.0, 28.0 * delta)
    steer = move_toward(steer, float(right) - float(left), 3.2 * delta)
    bike.velocity.x = steer * speed * 0.42
    bike.velocity.z = -speed
    bike.velocity.y = 0.0
    bike.move_and_slide()
    var ground := _height(bike.position.x, bike.position.z) + 1.0
    bike.position.y = lerp(bike.position.y, ground, 8.0 * delta)
    bike.rotation.z = lerp(bike.rotation.z, -steer * 0.22, 5.0 * delta)
    bike.rotation.y = lerp(bike.rotation.y, -steer * 0.18, 4.0 * delta)
    camera.position = camera.position.lerp(bike.position + Vector3(0, 5.0, 9.5), 4.0 * delta)
    camera.look_at(bike.position + Vector3(0, 1.2, -8))
    speed_label.text = str(round(speed * 3.6)) + " km/h"
