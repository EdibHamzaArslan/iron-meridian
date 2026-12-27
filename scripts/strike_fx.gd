class_name StrikeFx extends Node3D
## Everything seen and heard of one Strike. The rules are in strike.gd.

const CLOUD := 90
const CRUISE := 24.0 ## height of the drone carrier and its swarm
const SMOKE := [Color(0.5, 0.46, 0.42, 0.0), Color(0.42, 0.39, 0.36, 0.75), Color(0.3, 0.28, 0.27, 0.5), Color(0.25, 0.24, 0.23, 0.0)]
const FIRE := [Color(6, 4.5, 2.2, 1), Color(4, 1.6, 0.3, 1), Color(0.9, 0.16, 0.02, 0.9), Color(0.12, 0.1, 0.1, 0.6), Color(0.1, 0.1, 0.1, 0.0)]

var player: Player
var strike: Strike
var time := 0.0
var mark: Decal
var site := Node3D.new() ## effects at the target, hidden by the fog of war
var craft: Node3D
var trail: GPUParticles3D
var cloud: MultiMeshInstance3D
var divers: Array = [] ## of {dive, node, from}
var falling := false
var here := false ## the carrier has reached the target

func _init(p: Player, s: Strike) -> void:
	player = p
	strike = s
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	p.world.add_child(self)
	site.position = p.world.at(s.pos)
	add_child(site)
	mark = Effects.circle(self, s.def.radius, Color("ff3020"))
	mark.position = site.position
	player.audio.play("siren", -7.0)
	player.audio.at_point("launch", s.from, 2.0)
	var faction: String = p.world.teams[s.team].faction
	if s.def.has("dives"):
		craft = Visuals.craft("swarm_carrier", faction)
		s.dived.connect(_on_dived)
		_make_cloud(faction)
	else:
		craft = Visuals.craft("eagle_missile", faction)
		craft.scale = Vector3.ONE * 1.3
		s.landed.connect(_on_landed)
		var pad := p.world.at(s.from + Vector2(0, -3), 0.5)
		if _seen(s.from):
			Effects.once(Effects.billow(self, pad, 50, 3.0, 5.0, SMOKE, {"direction": Vector3.RIGHT, "spread": 180.0, "flatness": 0.85, "initial_velocity_min": 4.0, "initial_velocity_max": 13.0, "damping_min": 4.0, "damping_max": 6.0}), 0.7)
	add_child(craft)
	if not s.def.has("dives"):
		trail = Effects.billow(craft, Vector3(0, 0, -4), 90, 1.6, 2.6, [Color(6, 4, 1.5, 1), Color(0.8, 0.75, 0.7, 0.8), Color(0.6, 0.58, 0.56, 0.4), Color(0.5, 0.5, 0.5, 0)], {"spread": 180.0, "initial_velocity_max": 0.8})
	_move()

func _seen(p: Vector2) -> bool:
	return player.world.teams[Player.TEAM].fog_at(p) == 2

func _process(_d: float) -> void:
	# Between physics steps, move on with the fraction already passed.
	time = maxf(time, strike.t + (Engine.get_physics_interpolation_fraction() - 1.0) / Engine.physics_ticks_per_second)
	site.visible = _seen(strike.pos)
	mark.visible = strike.active()
	mark.modulate.a = 0.65 + 0.35 * sin(time * 9.0)
	_move()
	if cloud:
		if not here and time >= strike.def.delay - 1.0:
			here = true
			player.audio.at_point("swarm", strike.pos, 4.0)
		_draw_cloud()
	for x in divers.duplicate():
		var k: float = minf(x.dive.t / Strike.DIVE_TIME, 1.0)
		var goal := player.world.at(x.dive.to, 0.8)
		var p: Vector3 = x.from.lerp(goal, k * k)
		if p.distance_to(goal) > 0.5:
			_face(x.node, goal - p)
		x.node.position = p
		x.node.visible = site.visible
		if x.dive.t >= Strike.DIVE_TIME:
			divers.erase(x)
			x.node.queue_free()
			_puff(goal)
	if strike.over():
		queue_free()

func _face(n: Node3D, way: Vector3) -> void:
	var up := Vector3.RIGHT if absf(way.normalized().y) > 0.98 else Vector3.UP
	n.basis = Basis.looking_at(way, up, true).scaled(n.scale)

func _move() -> void:
	if not is_instance_valid(craft):
		return
	if strike.def.has("dives"):
		_fly_carrier()
	else:
		_fly_missile()
	if is_instance_valid(craft):
		craft.visible = _seen(Vector2(craft.position.x, craft.position.z))

# --- Dark Eagle ---
func _fly_missile() -> void:
	var rise := player.world.at(strike.from + Vector2(0, -3), 5.0)
	var left: float = strike.def.delay - time
	if left > 0.7:
		craft.position = rise + Vector3.UP * minf(70.0 * time * time, 400.0)
		_face(craft, Vector3.UP)
		return
	if not falling:
		falling = true
		trail.restart()
		player.audio.at_point("hyper", strike.pos, 4.0)
	var way := Vector3(-60, 100, -45)
	craft.position = site.position + way * maxf(left, 0.0) / 0.7
	_face(craft, -way)

func _on_landed() -> void:
	craft.queue_free()
	var r: float = strike.def.radius
	var at := Vector3(0, 1, 0)
	player.audio.at_point("strike", strike.pos, 7.0)
	_shake(2.2)
	_light(Color("ffd9a0"), 22.0, r * 6.0, 1.1)
	var ball := SphereMesh.new()
	var flash := Effects._mesh(site, ball, at, Color(5, 4.6, 4, 1))
	var t := flash.create_tween()
	t.tween_property(flash, "scale", Vector3.ONE * r * 1.5, 0.12).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(flash.material_override, "albedo_color:a", 0.0, 0.35)
	t.tween_callback(flash.queue_free)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.9
	ring.outer_radius = 1.0
	for i in 2:
		var wave := Effects._mesh(site, ring, at, Color(2.2, 1.9, 1.5, 0.75))
		var w := wave.create_tween().set_parallel()
		w.tween_property(wave, "scale", Vector3(r * 2.4, r * 0.5, r * 2.4), 0.7 + i * 0.35).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		w.tween_property(wave.material_override, "albedo_color:a", 0.0, 0.7 + i * 0.35)
		w.chain().tween_callback(wave.queue_free)
	Effects.once(Effects.billow(site, at, 130, 2.0, 8.0, FIRE, {"spread": 90.0, "initial_velocity_min": 4.0, "initial_velocity_max": 22.0, "damping_min": 10.0, "damping_max": 16.0}))
	Effects.once(Effects.billow(site, at, 70, 3.0, 8.0, FIRE, {"spread": 9.0, "initial_velocity_min": 8.0, "initial_velocity_max": 34.0, "damping_min": 10.0, "damping_max": 13.0}))
	Effects.once(Effects.billow(site, at, 170, 3.8, 10.0, [Color(0.75, 0.62, 0.45, 0.9), Color(0.66, 0.55, 0.42, 0.7), Color(0.55, 0.47, 0.38, 0.0)], {"direction": Vector3.RIGHT, "spread": 180.0, "flatness": 0.93, "initial_velocity_min": 14.0, "initial_velocity_max": 30.0, "damping_min": 9.0, "damping_max": 12.0}))
	_debris(60, 34.0)
	_column(at, 4.5, 9.0)
	Effects.scorch(player.world, site.position, r * 1.15, 25.0)

## Chunks thrown up, falling back down.
func _debris(n: int, speed: float) -> void:
	var p := GPUParticles3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.7, 0.5, 0.9)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("2a2522")
	box.material = m
	p.draw_pass_1 = box
	p.amount = n
	p.lifetime = 2.6
	var mat := ParticleProcessMaterial.new()
	mat.direction = Vector3.UP
	mat.spread = 48.0
	mat.initial_velocity_min = speed * 0.35
	mat.initial_velocity_max = speed
	mat.gravity = Vector3(0, -30, 0)
	mat.scale_min = 0.3
	mat.scale_max = 1.5
	mat.angular_velocity_max = 500.0
	mat.angle_max = 360.0
	p.process_material = mat
	p.visibility_aabb = AABB(Vector3.ONE * -60.0, Vector3.ONE * 120.0)
	site.add_child(p)
	Effects.once(p)

## Smoke that keeps rising for a while.
func _column(at: Vector3, size: float, secs: float) -> void:
	var p := Effects.billow(site, at, 45, 4.0, size, [Color(1.6, 0.5, 0.1, 0.0), Color(0.16, 0.13, 0.12, 0.8), Color(0.2, 0.18, 0.17, 0.5), Color(0.25, 0.24, 0.23, 0.0)],
		{"emission_shape": ParticleProcessMaterial.EMISSION_SHAPE_SPHERE, "emission_sphere_radius": size * 0.5, "spread": 12.0, "initial_velocity_min": 4.0, "initial_velocity_max": 8.0, "gravity": Vector3(0.7, 0, 0.3)})
	p.create_tween().tween_property(p, "emitting", false, 0.0).set_delay(secs)

func _light(c: Color, power: float, reach: float, secs: float) -> void:
	var l := OmniLight3D.new()
	l.light_color = c
	l.light_energy = power
	l.omni_range = reach
	l.position.y = 8.0
	site.add_child(l)
	var t := l.create_tween()
	t.tween_property(l, "light_energy", 0.0, secs)
	t.tween_callback(l.queue_free)

func _shake(power: float) -> void:
	player.shake = maxf(player.shake, power * clampf(1.0 - player.focus.distance_to(strike.pos) / 110.0, 0.0, 1.0))

# --- Sky Swarm ---
func _fly_carrier() -> void:
	var start := player.world.at(strike.from, 2.4)
	var over := site.position + Vector3.UP * CRUISE
	var delay: float = strike.def.delay
	var way := Vector3(over.x - start.x, 0, over.z - start.z)
	way = way.normalized() if way.length() > 1.0 else Vector3.BACK
	if time < 1.5: # lifts off straight up
		craft.position = start + Vector3.UP * (time / 1.5) ** 2 * (CRUISE - 8.0)
	else:
		var a := start + Vector3.UP * (CRUISE - 8.0)
		var k := (time - 1.5) / (delay - 1.5)
		if k < 1.0:
			craft.position = a.lerp(over, k * k)
		else: # flies on past the target and is gone
			craft.position = over + way * (k - 1.0) * maxf(a.distance_to(over) * 2.0, 60.0)
	var turn := lerp_angle(0.0, atan2(way.x, way.z), smoothstep(0.7, 2.2, time))
	craft.basis = Basis(Vector3.UP, turn).scaled(Vector3.ONE * 1.25)
	if time > delay + 9.0:
		craft.queue_free()

func _make_cloud(faction: String) -> void:
	var model := Visuals.craft("swarm_drone", faction)
	var body: MeshInstance3D = model.find_children("*", "MeshInstance3D", true, false)[0]
	cloud = MultiMeshInstance3D.new()
	cloud.multimesh = MultiMesh.new()
	cloud.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	cloud.multimesh.mesh = body.mesh
	cloud.multimesh.instance_count = CLOUD
	cloud.custom_aabb = AABB(Vector3(-40, -5, -40), Vector3(80, 50, 80))
	cloud.layers = 2
	cloud.visible = false
	model.free()
	site.add_child(cloud)

## Where drone i circles, seen from the middle of the target.
func _orbit(i: int, when: float) -> Vector3:
	var h := fmod(i * 0.618034, 1.0)
	var out := smoothstep(0.0, 2.5, when - strike.def.delay + 1.0 - h * 0.8)
	var a := i * 2.39996 + when * (1.1 + 0.9 * h)
	var r: float = strike.def.radius * (0.25 + 0.65 * fmod(i * 0.7549, 1.0)) * out
	return Vector3(cos(a) * r, lerpf(CRUISE - 1.0, 11.0 + 9.0 * h + sin(when * 2.0 + i) * 1.2, out), sin(a) * r)

func _draw_cloud() -> void:
	cloud.visible = here and strike.sent < strike.def.dives
	if not cloud.visible:
		return
	var left := CLOUD - int(CLOUD * float(strike.sent) / strike.def.dives)
	cloud.multimesh.visible_instance_count = left
	for i in left:
		var p := _orbit(i, time)
		var ahead := _orbit(i, time + 0.05) - p
		cloud.multimesh.set_instance_transform(i, Transform3D(Basis.looking_at(ahead, Vector3.UP, true) if ahead.length() > 0.001 else Basis(), p))

func _on_dived(dive: Dictionary) -> void:
	var n := Visuals.craft("swarm_drone", player.world.teams[strike.team].faction)
	n.scale = Vector3.ONE * 1.3
	add_child(n)
	Effects.billow(n, Vector3(0, 0, -0.8), 24, 0.45, 0.9, [Color(5, 2, 0.5, 1), Color(0.6, 0.55, 0.5, 0.5), Color(0.5, 0.5, 0.5, 0.0)], {"spread": 180.0})
	var from := site.position + _orbit(randi() % CLOUD, time)
	n.position = from
	divers.append({"dive": dive, "node": n, "from": from})

## One drone hits. The bang itself comes from World.exploded.
func _puff(at: Vector3) -> void:
	var p := at - site.position
	Effects.once(Effects.billow(site, p, 14, 0.9, 3.2, FIRE, {"spread": 80.0, "initial_velocity_min": 2.0, "initial_velocity_max": 9.0, "damping_min": 6.0, "damping_max": 9.0}))
	Effects.once(Effects.billow(site, p, 8, 2.6, 3.4, SMOKE, {"spread": 25.0, "initial_velocity_min": 2.0, "initial_velocity_max": 5.0}))
	Effects.scorch(player.world, at, 2.4, 18.0)
	_shake(0.3)
	if strike.sent % 9 == 0:
		_column(p, 2.4, 8.0)
