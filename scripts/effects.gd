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

static func _make_scorch() -> void:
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
	if not _scorch:
		_make_scorch()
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

# --- superpowers ---
static var _circle: ImageTexture
static var _puff: ImageTexture

## A target circle painted onto the ground and everything on it.
static func circle(parent: Node3D, radius: float, c: Color) -> Decal:
	if not _circle:
		var n := 256
		var img := Image.create(n, n, true, Image.FORMAT_RGBA8)
		for y in n:
			for x in n:
				var p := (Vector2(x, y) + Vector2(0.5, 0.5)) / n * 2.0 - Vector2.ONE
				var r := p.length()
				var a := 0.0
				if r < 0.985:
					a = 0.16 + 0.2 * r * r
					if r > 0.94 or absf(r - 0.5) < 0.008 or (minf(absf(p.x), absf(p.y)) < 0.012 and (r < 0.12 or r > 0.78)):
						a = 1.0
				img.set_pixel(x, y, Color(a, a, a, a))
		img.generate_mipmaps()
		_circle = ImageTexture.create_from_image(img)
	var d := Decal.new()
	d.texture_albedo = _circle
	d.texture_emission = _circle
	d.emission_energy = 1.6
	d.modulate = c
	d.cull_mask = 1 # not on flying craft, which are on layer 2
	d.upper_fade = 0.01
	d.lower_fade = 0.01
	d.size = Vector3(radius * 2.0, 60.0, radius * 2.0)
	d.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	parent.add_child(d)
	return d

static func scorch(parent: Node3D, at: Vector3, radius: float, secs: float) -> void:
	if not _scorch:
		_make_scorch()
	var mark := Decal.new()
	mark.texture_albedo = _scorch
	mark.size = Vector3(radius * 2.0, 4.0, radius * 2.0)
	mark.position = at
	mark.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	parent.add_child(mark)
	var t := mark.create_tween()
	t.tween_interval(secs)
	t.tween_property(mark, "modulate:a", 0.0, 4.0)
	t.tween_callback(mark.queue_free)

## Soft billows for fire, smoke and dust. o may set any ParticleProcessMaterial property.
static func billow(parent: Node3D, at: Vector3, amount: int, life: float, size: float, colors: Array, o := {}) -> GPUParticles3D:
	if not _puff:
		var noise := FastNoiseLite.new()
		noise.frequency = 0.045
		var img := Image.create(64, 64, true, Image.FORMAT_RGBA8)
		for y in 64:
			for x in 64:
				var r := Vector2(x - 31.5, y - 31.5).length() / 32.0
				var a := clampf((1.0 - r) * 1.7 + noise.get_noise_2d(x, y) * 0.7, 0.0, 1.0) * clampf((1.0 - r) * 4.0, 0.0, 1.0)
				var light := clampf(1.0 - y / 64.0 * 0.45 + noise.get_noise_2d(x + 90, y) * 0.35, 0.0, 1.0)
				img.set_pixel(x, y, Color(light, light, light, a))
		img.generate_mipmaps()
		_puff = ImageTexture.create_from_image(img)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = _puff
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.proximity_fade_enabled = true
	m.proximity_fade_distance = 1.0
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size
	quad.material = m
	var p := GPUParticles3D.new()
	p.draw_pass_1 = quad
	p.amount = amount
	p.lifetime = life
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3.ONE * -80.0, Vector3.ONE * 160.0)
	var mat := ParticleProcessMaterial.new()
	mat.direction = Vector3.UP
	mat.gravity = Vector3.ZERO
	mat.angle_min = -180.0
	mat.angle_max = 180.0
	mat.angular_velocity_min = -25.0
	mat.angular_velocity_max = 25.0
	mat.scale_min = 0.6
	mat.scale_max = 1.3
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.35))
	grow.add_point(Vector2(0.3, 0.8))
	grow.add_point(Vector2(1, 1.0))
	mat.scale_curve = CurveTexture.new()
	mat.scale_curve.curve = grow
	var g := Gradient.new()
	g.offsets = PackedFloat32Array(range(colors.size()).map(func(i): return float(i) / (colors.size() - 1)))
	g.colors = PackedColorArray(colors)
	var ramp := GradientTexture1D.new()
	ramp.use_hdr = true
	ramp.gradient = g
	mat.color_ramp = ramp
	for k in o:
		mat.set(k, o[k])
	p.process_material = mat
	p.position = at
	parent.add_child(p)
	return p

## Makes a billow burst once and clean itself up.
static func once(p: GPUParticles3D, explosive := 1.0) -> void:
	p.one_shot = true
	p.explosiveness = explosive
	p.finished.connect(p.queue_free)
