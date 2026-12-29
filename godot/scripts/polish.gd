extends Node3D
# Visual polish layer: procedural forest, roadside rocks and reflective safety posts.
# Uses MultiMesh to keep draw calls low on mobile.

var rng := RandomNumberGenerator.new()

func _ready() -> void:
    rng.seed = 390217
    _scatter_forest()
    _scatter_rocks()
    _add_safety_posts()

func _ground(x: float, z: float) -> float:
    return get_parent().call("_height", x, z)

func _road(z: float) -> float:
    return get_parent().call("_road_x", z)

func _scatter_forest() -> void:
    var trunk := CylinderMesh.new()
    trunk.top_radius = 0.22
    trunk.bottom_radius = 0.34
    trunk.height = 2.8
    var crown := CylinderMesh.new()
    crown.top_radius = 0.0
    crown.bottom_radius = 1.65
    crown.height = 4.8

    var trunk_mat := StandardMaterial3D.new()
    trunk_mat.albedo_color = Color(0.19, 0.105, 0.055)
    trunk_mat.roughness = 1.0
    var leaf_mat := StandardMaterial3D.new()
    leaf_mat.albedo_color = Color(0.055, 0.19, 0.105)
    leaf_mat.roughness = 1.0

    var trunk_mm := MultiMesh.new()
    trunk_mm.transform_format = MultiMesh.TRANSFORM_3D
    trunk_mm.mesh = trunk
    trunk_mm.instance_count = 170
    var crown_mm := MultiMesh.new()
    crown_mm.transform_format = MultiMesh.TRANSFORM_3D
    crown_mm.mesh = crown
    crown_mm.instance_count = 170

    for i in range(170):
        var z := rng.randf_range(-940.0, 45.0)
        var side := -1.0 if i % 2 == 0 else 1.0
        var x := _road(z) + side * rng.randf_range(17.0, 58.0)
        var y := _ground(x, z)
        var scale := rng.randf_range(0.72, 1.38)
        var basis := Basis.from_scale(Vector3(scale, scale, scale))
        var trunk_transform := Transform3D(basis, Vector3(x, y + 1.4 * scale, z))
        var crown_transform := Transform3D(basis, Vector3(x, y + 4.2 * scale, z))
        trunk_mm.set_instance_transform(i, trunk_transform)
        crown_mm.set_instance_transform(i, crown_transform)

    var trunks := MultiMeshInstance3D.new()
    trunks.multimesh = trunk_mm
    trunks.material_override = trunk_mat
    add_child(trunks)
    var crowns := MultiMeshInstance3D.new()
    crowns.multimesh = crown_mm
    crowns.material_override = leaf_mat
    add_child(crowns)

func _scatter_rocks() -> void:
    var rock_mesh := SphereMesh.new()
    rock_mesh.radius = 1.0
    rock_mesh.height = 1.5
    var mm := MultiMesh.new()
    mm.transform_format = MultiMesh.TRANSFORM_3D
    mm.mesh = rock_mesh
    mm.instance_count = 95
    for i in range(95):
        var z := rng.randf_range(-970.0, 70.0)
        var side := -1.0 if i % 2 == 0 else 1.0
        var x := _road(z) + side * rng.randf_range(10.0, 24.0)
        var y := _ground(x, z)
        var s := rng.randf_range(0.5, 2.0)
        var basis := Basis.from_scale(Vector3(s * 1.3, s * 0.7, s))
        mm.set_instance_transform(i, Transform3D(basis, Vector3(x, y + 0.35 * s, z)))
    var rocks := MultiMeshInstance3D.new()
    rocks.multimesh = mm
    var mat := StandardMaterial3D.new()
    mat.albedo_color = Color(0.31, 0.34, 0.35)
    mat.roughness = 1.0
    rocks.material_override = mat
    add_child(rocks)

func _add_safety_posts() -> void:
    var post_mesh := CylinderMesh.new()
    post_mesh.top_radius = 0.055
    post_mesh.bottom_radius = 0.07
    post_mesh.height = 0.85
    var mm := MultiMesh.new()
    mm.transform_format = MultiMesh.TRANSFORM_3D
    mm.mesh = post_mesh
    mm.instance_count = 120
    for i in range(120):
        var z := -980.0 + float(i) * 8.5
        var side := -1.0 if i % 2 == 0 else 1.0
        var x := _road(z) + side * 6.1
        var y := _ground(x, z)
        mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(x, y + 0.62, z)))
    var posts := MultiMeshInstance3D.new()
    posts.multimesh = mm
    var mat := StandardMaterial3D.new()
    mat.albedo_color = Color(0.88, 0.78, 0.45)
    mat.metallic = 0.25
    mat.roughness = 0.35
    posts.material_override = mat
    add_child(posts)
