class_name World extends Node3D
## The match simulation. The player's interface and the AI both act through issue().

signal message(team: int, text: String)
signal fired(from: Entity, to: Vector3)
signal exploded(at: Vector3, size: float)
signal ignited(at: Vector3)
signal finished(winner: int)

const LATE := 1200.0 ## after this, income climbs faster and the AI goes all in
const BURN_TIME := 6.0
const BURN_RADIUS := 4.0

var map := GameMap.new()
var teams: Array[Team] = []
var units: Array[Unit] = []
var buildings: Array[Building] = []
var deposits: Array[Deposit] = []
var shots: Array = []
var fires: Array = []
var ais: Array = []
var time := 0.0
var winner := -1
var manual := false ## tests step the world themselves
var fog_t := 0.0
var fire_t := 0.0
var stipend_t := 0.0
var buckets := {}
var alert_t := [-99.0, -99.0]

func setup(faction_a: String, faction_b: String) -> void:
	add_child(map)
	map.setup()
	if DisplayServer.get_name() != "headless":
		map.build_visuals()
	for e in GameMap.both(GameMap.DEPOSITS):
		var dep := Deposit.new()
		dep.pos = e[0]
		dep.amount = e[1]
		dep.full = e[1]
		dep.position = at(e[0])
		dep.add_child(Visuals.deposit())
		add_child(dep)
		deposits.append(dep)
	for i in 2:
		teams.append(Team.new(i, [faction_a, faction_b][i]))
		var s: Vector2 = GameMap.START[i]
		var hq := add_building(i, "hq", GameMap.cell_of(s) - Vector2i(3, 3))
		hq.progress = 1.0
		hq.done = true
		hq.hp = hq.max_hp
		add_unit(i, "engineer", s + Vector2(-4, 10))
		add_unit(i, "hauler", s + Vector2(4, 10)).set_order("harvest")
	_power()
	_fog()

func _physics_process(d: float) -> void:
	if not manual:
		step(d)

func step(d: float) -> void:
	if winner >= 0:
		return
	time += d
	stipend_t += d
	if stipend_t >= 1.0:
		# Small steady income so a side without haulers can recover. It grows, so late games end.
		stipend_t -= 1.0
		for t in teams:
			t.credits += 4 + int(time / 120.0 + maxf(time - LATE, 0.0) / 15.0)
	buckets.clear()
	for u in units:
		var c := Vector2i((u.pos / 4.0).floor())
		if buckets.has(c):
			buckets[c].append(u)
		else:
			buckets[c] = [u]
	for a in ais:
		a.tick(d)
	for u in units.duplicate():
		if u.alive:
			u.tick(d)
			u.position = at(u.pos, u.alt)
			u.rotation.y = u.heading
	for b in buildings.duplicate():
		if b.alive:
			b.tick(d)
	_shots(d)
	_fires(d)
	fog_t -= d
	if fog_t <= 0.0:
		fog_t = 0.3
		_fog()

func at(p: Vector2, up := 0.0) -> Vector3:
	return Vector3(p.x, GameMap.height(p) + up, p.y)

# --- queries ---
func sees(team: int, e: Entity) -> bool:
	return e.team == team or teams[team].fog_at(e.pos) == 2

func acquire(e: Entity, r: float) -> Entity:
	var best: Entity = null
	var score := INF
	var reach := (r + 3.0) * (r + 3.0)
	for u in units:
		if u.team != e.team and u.alive and u.pos.distance_squared_to(e.pos) < reach and e.can_hit(u):
			var g := u.dist_to(e.pos)
			if g <= r and g >= float(e.def.get("min_range", 0.0)) and sees(e.team, u):
				# Prefer things this weapon is good against.
				var s := g / float(Data.DAMAGE[e.def.dtype][u.armor()]) + (0.0 if u.def.has("dmg") else 15.0)
				if s < score:
					score = s
					best = u
	if best or "g" not in e.def.hits:
		return best
	for b in buildings:
		if b.team != e.team and b.alive:
			var g := b.dist_to(e.pos)
			if g <= r and sees(e.team, b) and (g < score or (b.def.has("dmg") and (best == null or not best.def.has("dmg")))):
				score = g
				best = b
	return best

func separation(u: Unit) -> Vector2:
	var out := Vector2.ZERO
	var c := Vector2i((u.pos / 4.0).floor())
	for x in range(-1, 2):
		for y in range(-1, 2):
			var near = buckets.get(c + Vector2i(x, y))
			if near == null:
				continue
			for o in near:
				if o == u or o.flies() != u.flies() or not o.alive:
					continue
				var gap: Vector2 = u.pos - o.pos
				var need: float = u.def.radius + o.def.radius + 0.3
				var l := gap.length()
				if l < need:
					if l < 0.05:
						gap = Vector2.from_angle(float(u.get_instance_id() % 628) * 0.01)
						l = 1.0
					out += gap / l * (1.0 - minf(l, need) / need) * 2.2
	return out

func nearest_building(team: int, key: String, p: Vector2) -> Building:
	var best: Building = null
	for b in buildings:
		if b.team == team and b.key == key and b.done and (best == null or b.dist_to(p) < best.dist_to(p)):
			best = b
	return best

func nearest_deposit(team: int, p: Vector2) -> Deposit:
	var ref := nearest_building(team, "refinery", p)
	var from := ref.pos if ref else p
	var best: Deposit = null
	for x in deposits:
		if x.amount > 0 and (best == null or x.pos.distance_to(from) < best.pos.distance_to(from)):
			best = x
	return best

func has_built(team: int, key: String) -> bool:
	return buildings.any(func(b): return b.team == team and b.key == key and b.done)

func unit_count(team: int) -> int:
	var n := 0
	for u in units:
		n += int(u.team == team)
	for b in buildings:
		if b.team == team:
			for q in b.queue:
				if Data.UNITS.has(q.key):
					n += int(Data.UNITS[q.key].get("count", 1))
	return n

func claim_pad(u: Unit) -> Building:
	for b in buildings:
		if b.team == u.team and b.key == "airfield" and b.done and b.free_pads() > 0:
			b.pads[b.pads.find(null)] = u
			return b
	return null

## Empty string when allowed, otherwise the reason.
func placement_error(team: int, key: String, cell: Vector2i, builder: Unit = null) -> String:
	var r := Rect2i(cell, Data.BUILDINGS[key].size)
	var lo := INF
	var hi := -INF
	var wide := r.grow(1)
	for x in range(wide.position.x, wide.end.x):
		for y in range(wide.position.y, wide.end.y):
			var c := Vector2i(x, y)
			if not map.grid.is_in_boundsv(c) or map.grid.is_point_solid(c):
				return "Blocked ground"
			var p := GameMap.center(c)
			if teams[team].fog_at(p) == 0:
				return "Unexplored ground"
			var h := GameMap.height(p)
			lo = minf(lo, h)
			hi = maxf(hi, h)
	if hi - lo > 0.9:
		return "Ground is too steep"
	var area := Rect2(GameMap.center(cell) - Vector2.ONE, Vector2(r.size) * GameMap.CELL)
	for dep in deposits:
		if dep.amount > 0 and area.grow(7.0).has_point(dep.pos):
			return "Too close to a deposit"
	for u in units:
		if u != builder and not u.is_air() and area.has_point(u.pos):
			return "Units in the way"
	return ""

# --- commands ---
## Returns "" on success or the reason it was refused.
func issue(team: int, c: Dictionary) -> String:
	if winner >= 0:
		return "Match is over"
	if c.has("building"):
		var b: Building = c.building
		if not is_instance_valid(b) or not b.alive or b.team != team:
			return "Not your building"
		return _building_command(b, c)
	var list: Array = c.units.filter(func(u): return is_instance_valid(u) and u.alive and u.team == team)
	if list.is_empty():
		return "No units"
	match c.type:
		"move", "amove":
			var i := 0
			for u in list:
				u.set_order("amove" if c.type == "amove" and u.def.has("dmg") else "move", _spread(c.pos, i, list.size()))
				i += 1
		"stop":
			for u in list:
				u.set_order("idle")
		"attack":
			if not is_instance_valid(c.target) or c.target.team == team:
				return "Invalid target"
			for u in list:
				if u.can_hit(c.target):
					u.set_order("attack", Vector2.ZERO, c.target)
		"harvest":
			for u in list:
				if u.key == "hauler":
					u.set_order("harvest")
					u.deposit = c.deposit
		"repair":
			if not is_instance_valid(c.target) or c.target.team != team:
				return "Invalid target"
			for u in list:
				if u.key == "engineer":
					u.set_order("repair", Vector2.ZERO, c.target)
		"build":
			var u: Unit = list[0]
			if u.key != "engineer" or not Data.BUILDINGS.has(c.key):
				return "Needs an Engineer Truck"
			var def: Dictionary = Data.BUILDINGS[c.key]
			if def.needs != "" and not has_built(team, def.needs):
				return "Requires " + Data.BUILDINGS[def.needs].name
			if teams[team].credits < def.cost:
				return "Not enough credits"
			var why := placement_error(team, c.key, c.cell, u)
			if why != "":
				return why
			u.set_order("build")
			u.build_key = c.key
			u.build_cell = c.cell
		_:
			return "Unknown command"
	return ""

func _building_command(b: Building, c: Dictionary) -> String:
	var t := teams[b.team]
	match c.type:
		"train":
			if not b.done:
				return "Still under construction"
			if c.key not in Data.makes(b.key, t.faction):
				return "Cannot be built here"
			var def := Data.item(c.key)
			if def.has("needs") and not has_built(b.team, def.needs):
				return "Requires " + Data.BUILDINGS[def.needs].name
			if b.queue.size() >= 9:
				return "Queue is full"
			if Data.UPGRADES.has(c.key):
				var busy := buildings.any(func(o): return o.team == b.team and o.queue.any(func(q): return q.key == c.key))
				if t.upgrades.has(c.key) or busy:
					return "Already researched"
			if def.get("kind", "") == "jet" and b.free_pads() <= 0:
				return "No free parking pad"
			if Data.UNITS.has(c.key) and unit_count(b.team) + int(def.get("count", 1)) > Data.UNIT_CAP:
				return "Unit limit reached"
			if t.credits < def.cost:
				return "Not enough credits"
			t.credits -= def.cost
			b.queue.append({"key": c.key, "t": 0.0})
		"cancel":
			if c.index < 0 or c.index >= b.queue.size():
				return "Nothing to cancel"
			t.credits += Data.item(b.queue[c.index].key).cost
			b.queue.remove_at(c.index)
		"rally":
			b.rally = c.pos
		"sell":
			for q in b.queue:
				t.credits += Data.item(q.key).cost
			b.queue.clear()
			t.credits += int(b.def.cost * 0.5 * b.progress)
			_remove_building(b)
		_:
			return "Unknown command"
	return ""

func _spread(p: Vector2, i: int, n: int) -> Vector2:
	if n == 1:
		return p
	return p + Vector2.from_angle(i * 2.39996) * 2.4 * sqrt(float(i))

# --- creation and removal ---
func add_unit(team: int, key: String, p: Vector2) -> Unit:
	var u := Unit.new()
	u.world = self
	u.team = team
	u.key = key
	u.def = Data.UNITS[key]
	u.max_hp = u.def.hp
	if key == "ox" and teams[team].upgrades.has("add_plates"):
		u.max_hp *= 1.3
	u.hp = u.max_hp
	u.pos = p
	u.guard = p
	u.ammo = u.def.get("ammo", 0)
	u.position = at(p)
	u.add_child(Visuals.unit(key, teams[team].faction))
	add_child(u)
	u.reset_physics_interpolation()
	units.append(u)
	return u

func add_building(team: int, key: String, cell: Vector2i) -> Building:
	var b := Building.new()
	b.world = self
	b.team = team
	b.key = key
	b.def = Data.BUILDINGS[key]
	b.max_hp = b.def.hp
	b.hp = b.max_hp * 0.1
	b.rect = Rect2i(cell, b.def.size)
	b.pos = b.world_rect().get_center()
	b.position = at(b.pos)
	b.add_child(Visuals.building(key, teams[team].faction))
	map.set_blocked(b.rect, true)
	add_child(b)
	buildings.append(b)
	return b

func start_building(u: Unit, key: String, cell: Vector2i) -> Building:
	var t := teams[u.team]
	var why := placement_error(u.team, key, cell, u)
	if why == "" and t.credits < Data.BUILDINGS[key].cost:
		why = "Not enough credits"
	if why != "":
		message.emit(u.team, why)
		return null
	t.credits -= Data.BUILDINGS[key].cost
	return add_building(u.team, key, cell)

func building_done(b: Building) -> void:
	_power()
	message.emit(b.team, b.def.name + " ready")
	if b.key == "refinery":
		spawn(b, "hauler")

func finish_item(b: Building, key: String) -> void:
	if Data.UPGRADES.has(key):
		teams[b.team].upgrades[key] = true
		if key == "add_plates":
			for u in units:
				if u.team == b.team and u.key == "ox":
					u.max_hp *= 1.3
					u.hp *= 1.3
		message.emit(b.team, Data.UPGRADES[key].name + " researched")
		return
	for i in int(Data.UNITS[key].get("count", 1)):
		spawn(b, key, i)
	message.emit(b.team, Data.UNITS[key].name + " ready")

func spawn(b: Building, key: String, i := 0) -> Unit:
	var kind: String = Data.UNITS[key].kind
	var p := b.exit_point() + Vector2((i - 1) * 1.3 if i > 0 else 0.0, 0)
	if kind == "jet" or kind == "heli":
		p = b.pos
	var u := add_unit(b.team, key, p)
	b.door_until = time + 2.5
	teams[b.team].built += 1
	if kind == "jet":
		var slot := b.pads.find(null)
		b.pads[slot] = u
		u.home = b
		u.pos = b.pad_pos(slot)
		u.phase = "parked"
		u.set_order("idle")
	elif key == "hauler":
		u.set_order("harvest")
	else:
		var to := b.rally if b.rally != Vector2.INF else b.exit_point() + Vector2(0, 6)
		u.set_order("move", _spread(to, (teams[b.team].built % 12), 12))
	return u

func kill(e: Entity, _by: int) -> void:
	if not e.alive:
		return
	exploded.emit(e.position, 4.0 if e is Building else 1.5)
	if e is Building:
		_remove_building(e)
		return
	e.alive = false
	teams[e.team].lost += 1
	units.erase(e)
	if e.home and is_instance_valid(e.home):
		var i: int = e.home.pads.find(e)
		if i >= 0:
			e.home.pads[i] = null
	e.queue_free()

func _remove_building(b: Building) -> void:
	b.alive = false
	buildings.erase(b)
	map.set_blocked(b.rect, false)
	b.queue_free()
	_power()
	if winner < 0 and not buildings.any(func(o): return o.team == b.team):
		winner = 1 - b.team
		finished.emit(winner)

func alert(e: Entity, by: int) -> void:
	if by != e.team and time - alert_t[e.team] > 12.0:
		alert_t[e.team] = time
		message.emit(e.team, ("Base" if e is Building else "Units") + " under attack")

# --- combat ---
func fire(e: Entity, t: Entity) -> void:
	var dmg: float = e.def.dmg
	if e.key == "dragonfly" and teams[e.team].upgrades.has("missile_racks"):
		dmg *= 1.35
	e.cooldown = float(e.def.cd) * randf_range(0.93, 1.07)
	if e is Building:
		e.aim = atan2(t.pos.x - e.pos.x, t.pos.y - e.pos.y)
	if e.def.get("marks", false):
		t.marked_until = time + 4.0
	fired.emit(e, at(t.pos, 1.0 + (t.alt if t is Unit else 1.0)))
	var s := {"target": t, "to": t.pos, "dmg": dmg, "dtype": e.def.dtype, "team": e.team, "splash": e.def.get("splash", 0.0), "burn": e.key == "monsoon" and teams[e.team].upgrades.has("incendiary"), "hits": e.def.hits, "t": 0.0, "from": e.position + Vector3(0, 1.4, 0)}
	if e.def.shot <= 0.0:
		_hit(s)
		return
	s.life = maxf(e.pos.distance_to(t.pos) / float(e.def.shot), 0.05)
	s.arc = 12.0 if e.key == "monsoon" else 0.0
	s.node = Visuals.shot(e.def.dtype)
	add_child(s.node)
	s.node.position = s.from
	s.node.reset_physics_interpolation()
	shots.append(s)

func _shots(d: float) -> void:
	for s in shots.duplicate():
		s.t += d
		var k := minf(s.t / s.life, 1.0)
		var goal := at(s.to, 1.0)
		if is_instance_valid(s.target) and s.target.alive:
			if s.splash <= 0.0:
				s.to = s.target.pos
			goal = at(s.to, 1.0 + (s.target.alt if s.target is Unit else 0.0))
		s.node.position = s.from.lerp(goal, k) + Vector3(0, sin(k * PI) * s.arc, 0)
		if k >= 1.0:
			exploded.emit(goal, 1.0 if s.splash > 0.0 else 0.4)
			_hit(s)
			s.node.queue_free()
			shots.erase(s)

func _hit(s: Dictionary) -> void:
	if s.splash <= 0.0:
		if is_instance_valid(s.target):
			s.target.take_damage(s.dmg, s.dtype, s.team)
		return
	for e in (units as Array) + (buildings as Array):
		if e.team != s.team and e.alive and (("a" if e.is_air() else "g") in s.hits):
			var g: float = e.dist_to(s.to)
			if g <= s.splash:
				e.take_damage(s.dmg * (1.0 - 0.5 * g / s.splash), s.dtype, s.team)
	if s.burn:
		fires.append({"pos": s.to, "until": time + BURN_TIME, "team": s.team})
		ignited.emit(at(s.to))

func _fires(d: float) -> void:
	fire_t -= d
	if fire_t > 0.0:
		return
	fire_t = 0.5
	fires = fires.filter(func(f): return f.until > time)
	for f in fires:
		for u in units.duplicate():
			if u.team != f.team and not u.is_air() and u.dist_to(f.pos) < BURN_RADIUS:
				u.take_damage(8.0, "blast", f.team)

# --- upkeep ---
func _power() -> void:
	for t in teams:
		t.made = 0
		t.used = 0
	for b in buildings:
		if b.done:
			if b.def.power > 0:
				teams[b.team].made += b.def.power
			else:
				teams[b.team].used -= b.def.power

func _fog() -> void:
	for t in teams:
		t.clear_visible()
	var seen := {} # units sharing a fog cell reveal the same area once
	for e in units:
		var k := Vector4i(e.team, int(e.pos.x + 128.0) / 4, int(e.pos.y + 128.0) / 4, int(e.def.sight))
		if not seen.has(k):
			seen[k] = true
			teams[e.team].reveal(e.pos, e.def.sight)
	for e in buildings:
		teams[e.team].reveal(e.pos, e.def.sight if e.done else 8.0)
