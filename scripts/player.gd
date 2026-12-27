class_name Player extends Node3D
## Camera, selection and orders for the human side.

const TEAM := 0
const GRID_KEYS := [KEY_Q, KEY_W, KEY_E, KEY_R, KEY_A, KEY_S, KEY_D, KEY_F, KEY_Z, KEY_X, KEY_C, KEY_V]

var world: World
var hud: Hud
var audio := Audio.new()
var cam := Camera3D.new()
var focus := Vector2.ZERO
var yaw := 0.0
var zoom := 52.0
var edge_scroll := true
var selected: Array = []
var groups := {}
var last_group := [-1, 0.0]
var drag_from := Vector2.INF
var panning := false
var mode := "" ## "", "amove", "guard", "build", "strike"
var build_key := ""
var ghost: MeshInstance3D
var aim: Decal ## the circle a superpower would hit
var shake := 0.0 ## metres the camera jumps, from big explosions
var fog_now := PackedFloat32Array()

func setup(w: World) -> void:
	world = w
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cam.fov = 45.0
	cam.far = 500.0
	add_child(cam)
	cam.make_current()
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, 38, 0)
	sun.light_color = Color("fff0d8")
	sun.light_energy = 1.3
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 160.0
	add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("14161a")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("d8d2c4")
	env.environment.ambient_light_energy = 0.55
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment.glow_enabled = true
	add_child(env)
	ghost = MeshInstance3D.new()
	ghost.mesh = BoxMesh.new()
	ghost.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ghost.material_override = m
	ghost.visible = false
	add_child(ghost)
	aim = Effects.circle(self, 1.0, Color("ff5030"))
	aim.visible = false
	fog_now.resize(world.map.fog_n * world.map.fog_n)
	focus = world.map.def.start[TEAM] + Vector2(6, 2)
	world.fired.connect(_on_fired)
	world.exploded.connect(func(at, size): if world.teams[TEAM].fog_at(Vector2(at.x, at.z)) == 2: Effects.boom(world, at, size))
	world.ignited.connect(func(at): Effects.fire(world, at, World.BURN_RADIUS, World.BURN_TIME))
	world.paid.connect(func(b): if b.team == TEAM: Effects.money(world, b.position + Vector3(0, 9, 0), b.def.pays))
	world.launched.connect(func(s): StrikeFx.new(self, s))
	world.removed.connect(func(e): selected.erase(e))
	add_child(audio)
	audio.setup(self)
	_camera()

func _on_fired(e: Entity, to: Vector3) -> void:
	if e.visible:
		Effects.flash(world, e.position + Vector3(sin(e.aim), 0, cos(e.aim)) * 2.0 + Vector3(0, 1.4, 0), to, e.def.shot <= 0.0)

func _process(d: float) -> void:
	var v := Vector2(Input.get_axis("ui_left", "ui_right"), Input.get_axis("ui_up", "ui_down"))
	var mouse := get_viewport().get_mouse_position()
	var size := get_viewport().get_visible_rect().size
	if edge_scroll and DisplayServer.window_is_focused() and drag_from == Vector2.INF:
		v.x += float(mouse.x >= size.x - 4) - float(mouse.x <= 3)
		v.y += float(mouse.y >= size.y - 4) - float(mouse.y <= 3)
	focus += v.limit_length(1.0).rotated(-yaw) * zoom * 1.1 * d
	if not grid_active():
		yaw += (float(Input.is_physical_key_pressed(KEY_Q)) - float(Input.is_physical_key_pressed(KEY_E))) * d * 1.6
	var edge := world.map.half - 20.0
	focus = focus.clamp(Vector2(-edge, -edge), Vector2(edge, edge + 4.0))
	_camera()
	selected = selected.filter(func(e): return is_instance_valid(e) and e.alive and not e.aboard())
	if mode == "build":
		_update_ghost(mouse)
	ghost.visible = mode == "build"
	shake = maxf(shake - shake * d * 4.0 - d * 0.05, 0.0)
	if mode == "strike":
		_update_aim(mouse)
	aim.visible = mode == "strike"
	_fog(d)

func _camera() -> void:
	var at := world.at(focus)
	var back := Vector3(sin(yaw), 0, cos(yaw)) * zoom * 0.62
	cam.position = at + back + Vector3(0, zoom * 0.8, 0)
	cam.look_at(at)
	cam.position += Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * shake

func _fog(d: float) -> void:
	var img := world.map.fog_image
	var src := world.teams[TEAM].fog
	var bytes := PackedByteArray()
	bytes.resize(src.size())
	var k := minf(d * 5.0, 1.0)
	for i in src.size():
		fog_now[i] = lerpf(fog_now[i], [0.3, 0.55, 1.0][src[i]], k)
		bytes[i] = int(fog_now[i] * 255.0)
	img.set_data(world.map.fog_n, world.map.fog_n, false, Image.FORMAT_L8, bytes)
	world.map.fog_texture.update(img)
	for e in (world.units as Array) + (world.buildings as Array):
		e.visible = world.sees(TEAM, e)
	for f: Node3D in get_tree().get_nodes_in_group("fires"):
		f.visible = world.teams[TEAM].fog_at(Vector2(f.position.x, f.position.z)) == 2
	for x in world.deposits:
		x.visible = x.amount > 0 and world.teams[TEAM].fog_at(x.pos) > 0

func _physics_process(d: float) -> void:
	for e in (world.units as Array) + (world.buildings as Array):
		var model: Node3D = e.get_node("Model")
		var t := model.get_node_or_null("Turret")
		if t:
			t.rotation.y = lerp_angle(t.rotation.y, e.aim - e.rotation.y, minf(d * 10.0, 1.0))
		for r in ["Rotor", "Rotor2"]:
			var rotor := model.get_node_or_null(r)
			if rotor:
				rotor.rotation.y += d * (22.0 if r == "Rotor" else -22.0)
		if e is Building:
			model.scale.y = maxf(0.08, e.progress)
			if e.def.has("strike"):
				_animate_strike(e, model, d)
			var door := model.get_node_or_null("Door")
			if door: # rolls up into the lintel
				door.scale.y = move_toward(door.scale.y, 0.08 if world.time < e.door_until else 1.0, d * 1.6)
				if not door.has_meta("top"):
					door.set_meta("top", door.position.y + door.get_aabb().end.y)
				door.position.y = door.get_meta("top") - door.get_aabb().end.y * door.scale.y
		else:
			_animate_unit(e, model, d)

## The launcher rises for the last seconds of the countdown, and the next craft appears some time after a launch.
func _animate_strike(b: Building, model: Node3D, d: float) -> void:
	var arm := model.get_node_or_null("Arm")
	if arm:
		var up: bool = b.done and b.charge_left() < 8.0
		arm.rotation.x = move_toward(arm.rotation.x, -1.45 if up else 0.0, d * 0.3)
	var craft := model.get_node_or_null("Payload")
	if craft:
		craft.visible = b.done and b.charge > 0.1

func _animate_unit(u: Unit, model: Node3D, d: float) -> void:
	var moved: float = u.pos.distance_to(u.get_meta("was", u.pos))
	u.set_meta("was", u.pos)
	var left := model.get_node_or_null("LegL")
	if left:
		var phase: float = u.get_meta("phase", 0.0) + moved * 2.6
		u.set_meta("phase", phase)
		var swing := sin(phase) * 0.7 if moved > 0.02 else 0.0
		left.rotation.x = lerpf(left.rotation.x, swing, minf(d * 14.0, 1.0))
		model.get_node("LegR").rotation.x = -left.rotation.x
	var cargo := model.get_node_or_null("Cargo")
	if cargo:
		cargo.visible = u.cargo > 0
	for up in world.teams[u.team].upgrades:
		if Data.UPGRADES[up].unit == u.key:
			model.find_child("Up_" + up, true, false).visible = true

# --- picking ---
func ground(screen: Vector2) -> Vector2:
	var o := cam.project_ray_origin(screen)
	var n := cam.project_ray_normal(screen)
	if n.y > -0.01:
		return focus
	var t := 0.0
	for i in 12:
		var p := o + n * t
		t += (p.y - world.map.height(Vector2(p.x, p.z))) / -n.y * 0.9
	var q := o + n * t
	var edge := world.map.half - 2.0
	return Vector2(q.x, q.z).clamp(Vector2(-edge, -edge), Vector2(edge, edge))

func screen_of(e: Entity) -> Vector2:
	return cam.unproject_position(e.get_global_transform_interpolated().origin + Vector3(0, 0.8, 0))

func pick(screen: Vector2) -> Entity:
	var best: Entity = null
	var near := INF
	var px := 900.0 / zoom
	for u in world.units:
		if u.visible:
			var g := screen_of(u).distance_to(screen)
			if g < px * maxf(u.def.radius, 0.9) * 1.1 and g < near:
				near = g
				best = u
	if best:
		return best
	var p := ground(screen)
	for b in world.buildings:
		if b.visible and b.dist_to(p) < 0.5:
			return b
	return null

func pick_deposit(p: Vector2) -> Deposit:
	for x in world.deposits:
		if x.amount > 0 and x.pos.distance_to(p) < 5.0:
			return x
	return null

# --- selection ---
func my_units() -> Array:
	return selected.filter(func(e): return e is Unit and e.team == TEAM)

func my_building() -> Building:
	if selected.size() == 1 and selected[0] is Building and selected[0].team == TEAM:
		return selected[0]
	return null

func my_engineer() -> Unit:
	var list := my_units()
	return list[0] if list.size() > 0 and list.all(func(u): return u.key == "engineer") else null

func grid_active() -> bool:
	return my_building() != null or my_engineer() != null

## Item keys shown in the build grid.
func grid_items() -> Array:
	var b := my_building()
	if b:
		return Data.makes(b.key, world.teams[TEAM].faction) if b.done else []
	return world.build_menu(TEAM) if my_engineer() else []

func select_box(r: Rect2, add: bool) -> void:
	var hits := world.units.filter(func(u): return u.team == TEAM and r.has_point(screen_of(u)))
	var fighters := hits.filter(func(u): return u.def.has("dmg"))
	_select(fighters if not fighters.is_empty() else hits, add)

func _select(list: Array, add := false) -> void:
	mode = ""
	if not add:
		selected = []
	for e in list:
		if e in selected and add and list.size() == 1:
			selected.erase(e)
		elif e not in selected:
			selected.append(e)
	if not list.is_empty() and list[0].team == TEAM:
		audio.reply(list[0])

# --- actions, shared by keys and buttons ---
func press(i: int, many := false) -> void:
	var items := grid_items()
	if i >= items.size():
		return
	var key: String = items[i]
	var b := my_building()
	if b:
		for n in (5 if many and Data.UNITS.has(key) else 1):
			var why := world.issue(TEAM, {"type": "train", "building": b, "key": key})
			if why != "":
				hud.deny(why)
				return
			audio.play("click", -8.0)
		return
	var def: Dictionary = Data.BUILDINGS[key]
	if def.needs != "" and not world.has_built(TEAM, def.needs):
		hud.deny("Requires " + Data.BUILDINGS[def.needs].name)
	elif world.at_limit(TEAM, key):
		hud.deny("You can only have one " + def.name)
	elif world.teams[TEAM].credits < def.cost:
		hud.deny("Not enough credits")
	else:
		mode = "build"
		build_key = key

## Starts choosing where the superpower hits.
func aim_strike() -> void:
	var b := world.strike_building(TEAM)
	if b == null:
		hud.deny("No superpower built")
	elif b.charge < 1.0:
		hud.deny("%s is ready in %s" % [b.def.strike.name, Hud.clock_text(b.charge_left())])
	else:
		mode = "strike"
		audio.play("click", -8.0)

func _update_aim(mouse: Vector2) -> void:
	var b := world.strike_building(TEAM)
	if b == null: # destroyed or sold while aiming
		mode = ""
		return
	aim.position = world.at(ground(mouse))
	aim.size = Vector3(b.def.strike.radius * 2.0, 60.0, b.def.strike.radius * 2.0)

func strike_at(p: Vector2) -> void:
	mode = ""
	var b := world.strike_building(TEAM)
	var why := world.issue(TEAM, {"type": "strike", "building": b, "pos": p}) if b else "No superpower built"
	if why != "":
		hud.deny(why)

func sell() -> void:
	if my_building():
		world.issue(TEAM, {"type": "sell", "building": my_building()})

func stop() -> void:
	world.issue(TEAM, {"type": "stop", "units": my_units()})

func unload() -> void:
	var why := world.issue(TEAM, {"type": "unload", "units": my_units()})
	if why != "":
		hud.deny(why)

func guard_at(p: Vector2, e: Entity) -> void:
	var list := my_units()
	var why := world.issue(TEAM, {"type": "guard", "units": list, "pos": p, "target": e if e and e.team == TEAM else null})
	if why != "":
		hud.deny(why)
	else:
		audio.reply(list[0])
		Effects.ping(world, world.at(p), Color("50b0ff"))

func my_transport() -> bool:
	return my_units().any(func(u): return u.def.has("seats"))

func order_at(p: Vector2, e: Entity, attack_move := false) -> void:
	var b := my_building()
	if b:
		world.issue(TEAM, {"type": "rally", "building": b, "pos": p})
		Effects.ping(world, world.at(p), Color.WHITE)
		return
	var list := my_units()
	if list.is_empty():
		return
	var c := {"type": "amove" if attack_move else "move", "units": list, "pos": p}
	var color := Color("ff9040") if attack_move else Color("70e070")
	var dep := pick_deposit(p)
	if e and e.team != TEAM:
		c = {"type": "attack", "units": list, "target": e}
		color = Color("ff4040")
	elif e is Unit and e.def.has("seats") and list.any(func(u): return u.seat() > 0):
		c = {"type": "board", "units": list, "target": e}
	elif e is Building and my_engineer():
		c = {"type": "repair", "units": list, "target": e}
	elif dep and list.any(func(u): return u.key == "hauler"):
		c = {"type": "harvest", "units": list, "deposit": dep}
	var why := world.issue(TEAM, c)
	if why != "":
		hud.deny(why)
	else:
		audio.reply(list[0])
		Effects.ping(world, world.at(p), color)

func _cell(mouse: Vector2) -> Vector2i:
	var size: Vector2i = Data.BUILDINGS[build_key].size
	return world.map.cell_of(ground(mouse) - Vector2(size - Vector2i.ONE))

func _update_ghost(mouse: Vector2) -> void:
	var size: Vector2i = Data.BUILDINGS[build_key].size
	var cell := _cell(mouse)
	var mid := world.map.center(cell) - Vector2.ONE + Vector2(size)
	var tall := 6.0 if Data.BUILDINGS[build_key].has("naval") else 2.0 # shows above the beach
	ghost.position = world.at(mid, tall / 2.0)
	ghost.mesh.size = Vector3(size.x * 2, tall, size.y * 2)
	var ok := world.placement_error(TEAM, build_key, cell, my_engineer()) == ""
	ghost.material_override.albedo_color = Color(0.3, 1, 0.4, 0.45) if ok else Color(1, 0.25, 0.2, 0.45)

func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventMouseMotion and panning:
		focus -= ev.relative.rotated(-yaw) * zoom * 0.0016
	elif ev is InputEventMouseButton:
		_mouse(ev)
	elif ev is InputEventKey and ev.pressed and not ev.echo:
		_key(ev)

func _mouse(ev: InputEventMouseButton) -> void:
	match ev.button_index:
		MOUSE_BUTTON_WHEEL_UP: zoom = maxf(18.0, zoom * 0.9)
		MOUSE_BUTTON_WHEEL_DOWN: zoom = minf(85.0, zoom * 1.1)
		MOUSE_BUTTON_MIDDLE: panning = ev.pressed
		MOUSE_BUTTON_RIGHT:
			if ev.pressed:
				if mode != "":
					mode = ""
				else:
					order_at(ground(ev.position), pick(ev.position))
		MOUSE_BUTTON_LEFT:
			if ev.pressed:
				_left_press(ev)
			elif drag_from != Vector2.INF:
				var r := Rect2(drag_from, ev.position - drag_from).abs()
				drag_from = Vector2.INF
				if r.size.length() > 8.0:
					select_box(r, ev.shift_pressed)
				else:
					var e := pick(ev.position)
					_select([e] if e else [], ev.shift_pressed)

func _left_press(ev: InputEventMouseButton) -> void:
	if mode == "build":
		var why := world.issue(TEAM, {"type": "build", "units": [my_engineer()], "key": build_key, "cell": _cell(ev.position)}) if my_engineer() else "No Engineer Truck"
		if why != "":
			hud.deny(why)
		else:
			mode = ""
	elif mode == "amove":
		mode = ""
		order_at(ground(ev.position), pick(ev.position), true)
	elif mode == "strike":
		strike_at(ground(ev.position))
	elif mode == "guard":
		mode = ""
		guard_at(ground(ev.position), pick(ev.position))
	elif ev.double_click:
		var e := pick(ev.position)
		if e is Unit and e.team == TEAM:
			var view := get_viewport().get_visible_rect()
			_select(world.units.filter(func(u): return u.team == TEAM and u.key == e.key and view.has_point(screen_of(u))))
	else:
		drag_from = ev.position

func _key(ev: InputEventKey) -> void:
	var n := ev.physical_keycode - KEY_1
	if n >= 0 and n < 9:
		if ev.ctrl_pressed:
			groups[n] = selected.duplicate()
		elif groups.has(n):
			_select(groups[n].filter(func(e): return is_instance_valid(e) and e.alive and not e.aboard()))
			var now := Time.get_ticks_msec() / 1000.0
			if last_group[0] == n and now - last_group[1] < 0.4 and not selected.is_empty():
				focus = selected[0].pos
			last_group = [n, now]
		return
	if ev.keycode == KEY_ESCAPE:
		if mode != "":
			mode = ""
		else:
			hud.pause_requested.emit()
		return
	if ev.keycode == KEY_DELETE:
		sell()
	elif ev.keycode == KEY_M:
		audio.music.stream_paused = not audio.music.stream_paused
	elif ev.keycode == KEY_H:
		var hq := world.nearest_building(TEAM, "hq", focus)
		if hq:
			_select([hq])
			focus = hq.pos
	elif ev.physical_keycode == KEY_T:
		aim_strike()
	elif grid_active():
		var i := GRID_KEYS.find(ev.physical_keycode)
		if i >= 0:
			press(i, ev.shift_pressed)
	elif ev.physical_keycode == KEY_A and not my_units().is_empty():
		mode = "amove"
	elif ev.physical_keycode == KEY_G and not my_units().is_empty():
		mode = "guard"
	elif ev.physical_keycode == KEY_U and my_transport():
		unload()
	elif ev.physical_keycode == KEY_S:
		stop()
