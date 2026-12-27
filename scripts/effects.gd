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

## Green "+$200" that rises and fades.
static func money(parent: Node3D, at: Vector3, n: int) -> void:
	var l := Label3D.new()
	l.text = "+$%d" % n
	l.font_size = 96
	l.outline_size = 24
	l.pixel_size = 0.0125
	l.modulate = Color("4dff6a")
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	l.position = at
	parent.add_child(l)
	var t := l.create_tween().set_parallel()
	t.tween_property(l, "position:y", at.y + 5.0, 2.5)
	t.tween_property(l, "modulate:a", 0.0, 1.0).set_delay(1.5)
	t.tween_property(l, "outline_modulate:a", 0.0, 1.0).set_delay(1.5)
	t.chain().tween_callback(l.queue_free)

static func ping(parent: Node3D, at: Vector3, c: Color) -> void:
	var r := TorusMesh.new()
	r.inner_radius = 0.8
	r.outer_radius = 1.0
	var m := _mesh(parent, r, at + Vector3(0, 0.2, 0), c)
	var t := m.create_tween()
	t.tween_property(m, "scale", Vector3.ONE * 0.2, 0.45)
	t.tween_callback(m.queue_free)

static var _flame: ParticleProcessMaterial
static var _flame_mesh: CylinderMesh
static var _scorch: GradientTexture2D

static func _make_fire(radius: float) -> void:
	_flame = ParticleProcessMaterial.new()
	_flame.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	_flame.emission_ring_axis = Vector3.UP
	_flame.emission_ring_radius = radius * 0.9
	_flame.emission_ring_inner_radius = 0.0
	_flame.emission_ring_height = 0.2
	_flame.direction = Vector3.UP
	_flame.spread = 12.0
	_flame.initial_velocity_min = 1.6
	_flame.initial_velocity_max = 3.4
	_flame.gravity = Vector3.ZERO
	_flame.scale_min = 0.6
	_flame.scale_max = 1.3
	var shrink := Curve.new()
	shrink.add_point(Vector2(0, 0.5))
	shrink.add_point(Vector2(0.2, 1.0))
	shrink.add_point(Vector2(1, 0.1))
	_flame.scale_curve = CurveTexture.new()
	_flame.scale_curve.curve = shrink
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.35, 0.75, 1.0])
	g.colors = PackedColorArray([Color(1.0, 0.62, 0.12), Color(1.0, 0.38, 0.05), Color(0.75, 0.18, 0.05), Color(0.2, 0.17, 0.16)])
	_flame.color_ramp = GradientTexture1D.new()
	_flame.color_ramp.gradient = g
	_flame_mesh = CylinderMesh.new() # a tapered tongue of flame
	_flame_mesh.top_radius = 0.0
	_flame_mesh.bottom_radius = 0.42
	_flame_mesh.height = 1.5
	_flame_mesh.radial_segments = 5
	_flame_mesh.rings = 1
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	_flame_mesh.material = m
	var dark := Gradient.new()
	dark.offsets = PackedFloat32Array([0.0, 0.65, 1.0])
	dark.colors = PackedColorArray([Color(0.09, 0.06, 0.04, 0.85), Color(0.12, 0.08, 0.05, 0.7), Color(0.12, 0.08, 0.05, 0.0)])
	_scorch = GradientTexture2D.new()
	_scorch.gradient = dark
	_scorch.fill = GradientTexture2D.FILL_RADIAL
	_scorch.fill_from = Vector2(0.5, 0.5)
	_scorch.fill_to = Vector2(1.0, 0.5)

## Burning ground: flames for exactly as long as it hurts, then the scorch mark fades.
static func fire(parent: Node3D, at: Vector3, radius: float, secs: float) -> void:
	if not _flame:
		_make_fire(radius)
	var root := Node3D.new()
	root.position = at
	root.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	root.add_to_group("fires")
	var p := GPUParticles3D.new()
	p.amount = 70
	p.lifetime = 0.8
	p.process_material = _flame
	p.draw_pass_1 = _flame_mesh
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(p)
	var mark := Decal.new()
	mark.size = Vector3(radius * 2.2, 3.0, radius * 2.2)
	mark.texture_albedo = _scorch
	root.add_child(mark)
	parent.add_child(root)
	var t := root.create_tween()
	t.tween_interval(secs - p.lifetime)
	t.tween_property(p, "emitting", false, 0.0)
	t.tween_interval(p.lifetime)
	t.tween_property(mark, "modulate:a", 0.0, 1.5)
	t.tween_callback(root.queue_free)
