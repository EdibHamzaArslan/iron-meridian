class_name Effects

static func _mesh(parent: Node3D, mesh: Mesh, at: Vector3, c: Color) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.position = at
	m.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = c
	m.material_override = mat
	parent.add_child(m)
	return m

static func boom(parent: Node3D, at: Vector3, size: float) -> void:
	var s := SphereMesh.new()
	s.radial_segments = 10
	s.rings = 5
	for part in [[Color(1.0, 0.75, 0.3), 1.0, 0.35], [Color(0.25, 0.22, 0.2, 0.7), 1.5, 0.9]]:
		var m := _mesh(parent, s, at, part[0])
		m.scale = Vector3.ONE * size * 0.4
		var t := m.create_tween().set_parallel()
		t.tween_property(m, "scale", Vector3.ONE * size * 2.0 * part[1], part[2]).set_ease(Tween.EASE_OUT)
		t.tween_property(m.material_override, "albedo_color:a", 0.0, part[2])
		t.chain().tween_callback(m.queue_free)

static func flash(parent: Node3D, from: Vector3, to: Vector3, tracer: bool) -> void:
	var b := BoxMesh.new()
	b.size = Vector3(0.45, 0.45, 0.45)
	var m := _mesh(parent, b, from, Color(1, 0.85, 0.4))
	var t := m.create_tween()
	t.tween_interval(0.06)
	t.tween_callback(m.queue_free)
	if tracer and from.distance_to(to) > 0.5:
		var l := BoxMesh.new()
		l.size = Vector3(0.06, 0.06, from.distance_to(to))
		var line := _mesh(parent, l, (from + to) * 0.5, Color(1, 0.9, 0.5, 0.7))
		line.look_at_from_position(line.position, to, Vector3.UP if absf((to - from).normalized().y) < 0.98 else Vector3.RIGHT)
		var u := line.create_tween()
		u.tween_property(line.material_override, "albedo_color:a", 0.0, 0.1)
		u.tween_callback(line.queue_free)

static func ping(parent: Node3D, at: Vector3, c: Color) -> void:
	var r := TorusMesh.new()
	r.inner_radius = 0.8
	r.outer_radius = 1.0
	var m := _mesh(parent, r, at + Vector3(0, 0.2, 0), c)
	var t := m.create_tween()
	t.tween_property(m, "scale", Vector3.ONE * 0.2, 0.45)
	t.tween_callback(m.queue_free)
