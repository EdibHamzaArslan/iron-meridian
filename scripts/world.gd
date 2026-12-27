class_name World extends Node3D
## The match simulation. The player's interface and the AI both act through issue().

signal message(team: int, text: String)
signal fired(from: Entity, to: Vector3)
signal exploded(at: Vector3, size: float)
signal ignited(at: Vector3)
signal paid(bank: Building)
signal launched(strike: Strike)
signal removed(e: Entity) ## killed or sold, about to be freed
signal finished(winner: int)

const LATE := 1200.0 ## after this the AI goes all in
const BURN_TIME := 6.0
const BURN_RADIUS := 4.0

var map: GameMap
var teams: Array[Team] = []
var units: Array[Unit] = []
var buildings: Array[Building] = []
var deposits: Array[Deposit] = []
var shots: Array = []
var fires: Array = []
var strikes: Array[Strike] = []
var ais: Array = []
var time := 0.0
var winner := -1
var manual := false ## tests step the world themselves
var fog_t := 0.0
var fire_t := 0.0
var buckets := {}
var alert_t := [-99.0, -99.0]

func setup(faction_a: String, faction_b: String, map_key := "saltpan") -> void:
	map = GameMap.new(map_key)
	add_child(map)
	map.setup()
	if DisplayServer.get_name() != "headless":
		map.build_visuals()
	for e in map.both("deposits"):
		var dep := Deposit.new()
		dep.pos = e[0]
		dep.amount = e[1]
		dep.full = e[1]
		dep.position = at(e[0])
		dep.add_child(Visuals.deposit())
		add_child(dep)
		deposits.append(dep)
	for i in 2:
		teams.append(Team.new(i, [faction_a, faction_b][i], map.fog_n))
		var s: Vector2 = map.def.start[i]
		var hq := add_building(i, "hq", map.cell_of(s) - Vector2i(3, 3))
		hq.progress = 1.0
		hq.done = true
		hq.hp = hq.max_hp
		add_unit(i, "engineer", s + Vector2(-4, 10))
		if map.has_sea():
			teams[i].reveal(s, 76.0) # each side knows its own island and the water around it
	_power()
	_fog()

func _physics_process(d: float) -> void:
	if not manual:
		step(d)

func step(d: float) -> void:
	if winner >= 0:
		return
	time += d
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
			_place(u)
			u.rotation.y = u.heading
	for b in buildings.duplicate():
		if b.alive:
			b.tick(d)
	_shots(d)
	_fires(d)
	for s in strikes.duplicate():
		s.tick(d)
		if s.over():
			strikes.erase(s)
	fog_t -= d
	if fog_t <= 0.0:
		fog_t = 0.3
		_fog()

func at(p: Vector2, up := 0.0) -> Vector3:
	return Vector3(p.x, map.height(p) + up, p.y)

func _place(u: Unit) -> void:
	if u.floats():
		u.position = Vector3(u.pos.x, GameMap.SEA, u.pos.y)
		return
	u.position = at(u.pos, u.alt)
	if map.has_sea(): # lean with the slope of a bridge
		var ahead := Vector2(sin(u.heading), cos(u.heading))
		u.rotation.x = 0.0 if u.flies() or not map.on_bridge(u.pos) else -atan((map.height(u.pos + ahead) - map.height(u.pos - ahead)) / 2.0)

# --- queries ---
## Ships and land units shoot at each other when in range, but cannot follow each other.
func unreachable(e: Entity, t: Entity) -> bool:
	if e is Building or e.flies() or (t is Unit and t.flies()) or e.floats() == t.floats():
		return false
	return (e.floats() or t is Unit) and t.dist_to(e.pos) > e.attack_range()

## What an Engineer Truck of a side can build on this map.
func build_menu(team: int) -> Array:
	return Data.BUILD_MENU + [Data.superpower(teams[team].faction)] + (["shipyard"] if map.has_sea() else [])

## True if the side has all it may have of this building.
func at_limit(team: int, key: String) -> bool:
	return Data.BUILDINGS[key].has("single") and buildings.any(func(b): return b.team == team and b.key == key)

func strike_building(team: int) -> Building:
	for b in buildings:
		if b.team == team and b.done and b.def.has("strike"):
			return b
	return null

func sees(team: int, e: Entity) -> bool:
	return not e.aboard() and (e.team == team or teams[team].fog_at(e.pos) == 2)

## The best target for e among the enemies within r of mid.
func acquire(e: Entity, r: float, mid: Vector2) -> Entity:
	var best: Entity = null
	var score := INF
	var reach := (r + 3.0) * (r + 3.0)
	for u in units:
		if u.team != e.team and u.alive and u.pos.distance_squared_to(mid) < reach and e.can_hit(u):
			var g := u.dist_to(e.pos)
			if u.dist_to(mid) <= r and g >= float(e.def.get("min_range", 0.0)) and sees(e.team, u) and not unreachable(e, u):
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
			if b.dist_to(mid) <= r and sees(e.team, b) and not unreachable(e, b) and (g < score or (b.def.has("dmg") and (best == null or not best.def.has("dmg")))):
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
				if o == u or o.flies() != u.flies() or o.floats() != u.floats() or not o.alive:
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
		if u.team == team:
			n += 1 + u.riders.size()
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
	if at_limit(team, key):
		return "You can only have one " + Data.BUILDINGS[key].name
	var r := Rect2i(cell, Data.BUILDINGS[key].size)
	var lo := INF
	var hi := -INF
	if Data.BUILDINGS[key].has("naval"):
		var why := _shore_error(team, r)
		if why != "":
			return why
	var wide := r.grow(1) if not Data.BUILDINGS[key].has("naval") else Rect2i()
	for x in range(wide.position.x, wide.end.x):
		for y in range(wide.position.y, wide.end.y):
			var c := Vector2i(x, y)
			if not map.grid.is_in_boundsv(c) or map.grid.is_point_solid(c):
				return "Blocked ground"
			var p := map.center(c)
			if map.on_bridge(p):
				return "Cannot build on a bridge"
			if teams[team].fog_at(p) == 0:
				return "Unexplored ground"
			var h := map.height(p)
			lo = minf(lo, h)
			hi = maxf(hi, h)
	if hi - lo > 0.9:
		return "Ground is too steep"
	var area := Rect2(map.center(cell) - Vector2.ONE, Vector2(r.size) * GameMap.CELL)
	for dep in deposits:
		if dep.amount > 0 and area.grow(7.0).has_point(dep.pos):
			return "Too close to a deposit"
	for u in units:
		if u != builder and not u.is_air() and area.has_point(u.pos):
			return "Units in the way"
	return ""

## A shipyard stands mostly in the water, near enough to land for an Engineer Truck to reach.
func _shore_error(team: int, r: Rect2i) -> String:
	if not map.has_sea():
		return "Needs a shore"
	if buildings.any(func(b): return b.rect.intersects(r.grow(1))):
		return "Blocked ground"
	var wet := 0
	var reachable := false
	var wide := r.grow(6)
	for x in range(wide.position.x, wide.end.x):
		for y in range(wide.position.y, wide.end.y):
			var c := Vector2i(x, y)
			var inside := r.has_point(c)
			if not map.grid.is_in_boundsv(c):
				if inside:
					return "Blocked ground"
				continue
			reachable = reachable or not map.grid.is_point_solid(c)
			if not inside:
				continue
			var p := map.center(c)
			if map.on_bridge(p):
				return "Too close to a bridge"
			if teams[team].fog_at(p) == 0:
				return "Unexplored ground"
			wet += int(not map.is_land(p))
	if wet * 2 <= r.get_area():
		return "Must stand mostly in the water"
	return "" if reachable else "Too far from the shore"

## Turns a new shipyard towards the open sea and sets where its ships leave.
func _face_sea(b: Building) -> void:
	var best := -1
	var out := Vector2.DOWN
	for way in [Vector2i.DOWN, Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT]:
		var side := Rect2i(b.rect.position + way * 6, b.rect.size)
		var open := 0
		for x in range(side.position.x, side.end.x):
			for y in range(side.position.y, side.end.y):
				open += int(map.is_free(map.center(Vector2i(x, y)), true))
		if open > best:
			best = open
			out = Vector2(way)
	b.quay = map.nearest_free(b.pos + out * 10.0, b.pos, true)
	b.rotation.y = atan2(out.x, out.y)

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
	var list: Array = c.units.filter(func(u): return is_instance_valid(u) and u.alive and u.team == team and not u.aboard())
	if list.is_empty():
		return "No units"
	match c.type:
		"move", "amove":
			var i := 0
			for u in list:
				var o := "amove" if c.type == "amove" and u.def.has("dmg") else "move"
				if not u.riders.is_empty() and map.is_land(c.pos):
					o = "unload"
				u.set_order(o, _spread(c.pos, i, list.size(), 6.5 if u.floats() else 3.1))
				i += 1
		"guard":
			var ward: Entity = c.get("target")
			if c.get("target") != null and (not is_instance_valid(ward) or not ward.alive or ward.team != team):
				return "Invalid target"
			var guards := list.filter(func(u): return u.def.has("dmg") and u != ward)
			if guards.is_empty():
				return "Only armed units can guard"
			# Long range in the middle, short range around it, spread out but all inside the area.
			guards.sort_custom(func(a, b): return a.attack_range() > b.attack_range())
			var mid: Vector2 = ward.pos if ward else c.pos
			var first := 1 if ward else 0 # leave the middle to the friend
			var n := guards.size() + first
			var gap := minf(5.0, Unit.GUARD_AREA * 0.7 / sqrt(n))
			for i in guards.size():
				var u: Unit = guards[i]
				var post := _spread(mid, i + first, n, gap)
				u.guard_area(mid, post if u.flies() else map.nearest_free(post, mid, u.floats()), ward)
		"board":
			if not is_instance_valid(c.target) or not c.target is Unit or c.target.team != team or not c.target.def.has("seats"):
				return "Invalid target"
			var left: int = c.target.seats_left()
			var going := []
			for u in list:
				if u.seat() > 0 and u.seat() <= left:
					left -= u.seat()
					u.set_order("board", Vector2.ZERO, c.target)
					going.append(u)
			if going.is_empty():
				return "No room aboard" if list.any(func(u): return u.seat() > 0) else "Only land units can board"
			c.target.meet(going[0].pos)
		"unload":
			var full := list.filter(func(u): return not u.riders.is_empty())
			if full.is_empty():
				return "Nobody aboard"
			for u in full:
				u.set_order("unload", map.nearest_free(u.pos, u.pos))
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
			if c.key not in build_menu(team):
				return "Cannot be built here"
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
		"strike":
			if not b.def.has("strike") or not b.done:
				return "No superpower here"
			if b.charge < 1.0:
				return "%s is ready in %s" % [b.def.strike.name, Hud.clock_text(b.charge_left())]
			b.charge = 0.0
			var s := Strike.new(self, b, c.pos)
			strikes.append(s)
			message.emit(b.team, b.def.strike.name + " launched")
			message.emit(1 - b.team, "Warning: %s attack incoming!" % b.def.strike.name)
			launched.emit(s)
			_fog()
		"sell":
			for q in b.queue:
				t.credits += Data.item(q.key).cost
			b.queue.clear()
			t.credits += int(b.def.cost * 0.5 * b.progress)
			_remove_building(b)
		_:
			return "Unknown command"
	return ""

func _spread(p: Vector2, i: int, n: int, gap := 3.1) -> Vector2:
	if n == 1:
		return p
	return p + Vector2.from_angle(i * 2.39996) * gap * sqrt(float(i))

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
	_place(u)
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
	if b.def.has("naval"):
		b.position.y = GameMap.SEA
	b.add_child(Visuals.building(key, teams[team].faction))
	map.set_blocked(b.rect, true)
	if b.def.has("naval"):
		_face_sea(b)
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
	message.emit(b.team, b.def.name + (" built, charging" if b.def.has("strike") else " ready"))
	if b.def.has("strike"):
		message.emit(1 - b.team, "Warning: the enemy built a %s. Find it before it can attack" % b.def.name)
	if b.key == "refinery":
		spawn(b, "hauler")

func finish_item(b: Building, key: String) -> void:
	if Data.UPGRADES.has(key):
		teams[b.team].upgrades[key] = true
		if key == "add_plates":
			var all := units.duplicate()
			for u in units:
				all.append_array(u.riders)
			for u in all:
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
	var p := b.exit_point() + Vector2((i - 1) * 2.1 if i > 0 else 0.0, 0)
	if kind == "jet" or kind == "heli":
		p = b.pos
	var u := add_unit(b.team, key, p)
	b.door_until = time + 2.5
	teams[b.team].built += 1
	if u.floats():
		u.heading = b.rotation.y
		var out := Vector2(sin(u.heading), cos(u.heading))
		u.set_order("move", _spread(b.rally if b.rally != Vector2.INF else b.quay + out * 8.0, teams[b.team].built % 8, 8, 6.5))
	elif kind == "jet":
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
	removed.emit(e)
	for r in e.riders:
		r.position = e.position
		kill(r, _by)
	if e.home and is_instance_valid(e.home):
		var i: int = e.home.pads.find(e)
		if i >= 0:
			e.home.pads[i] = null
	e.queue_free()

func _remove_building(b: Building) -> void:
	b.alive = false
	buildings.erase(b)
	removed.emit(b)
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
	fired.emit(e, t.position + Vector3(0, 1.0 if t is Unit else 2.0, 0))
	var s := {"target": t, "to": t.pos, "dmg": dmg, "dtype": e.def.dtype, "team": e.team, "splash": e.def.get("splash", 0.0), "burn": e.key == "monsoon" and teams[e.team].upgrades.has("incendiary"), "hits": e.def.hits, "t": 0.0, "from": e.position + Vector3(0, 1.4, 0)}
	if e.def.shot <= 0.0:
		_hit(s)
		return
	s.life = maxf(e.pos.distance_to(t.pos) / float(e.def.shot), 0.05)
	s.arc = 12.0 if e.key in ["monsoon", "typhoon"] else 0.0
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
			goal = Vector3(s.to.x, s.target.position.y + 1.0, s.to.y)
		s.node.position = s.from.lerp(goal, k) + Vector3(0, sin(k * PI) * s.arc, 0)
		if k >= 1.0:
			exploded.emit(goal, 1.0 if s.splash > 0.0 else 0.4)
			_hit(s)
			s.node.queue_free()
			shots.erase(s)

func _hit(s: Dictionary) -> void:
	if s.splash <= 0.0:
		if is_instance_valid(s.target) and not s.target.aboard():
			s.target.take_damage(s.dmg, s.dtype, s.team)
		return
	for e in (units as Array) + (buildings as Array):
		if e.team != s.team and e.alive and (("a" if e.is_air() else "g") in s.hits):
			var g: float = e.dist_to(s.to)
			if g <= s.splash:
				e.take_damage(s.dmg * (1.0 - 0.5 * g / s.splash), s.dtype, s.team)
	if s.burn and map.is_land(s.to):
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
		var k := Vector4i(e.team, int(e.pos.x + map.half) / 4, int(e.pos.y + map.half) / 4, int(e.def.sight))
		if not seen.has(k):
			seen[k] = true
			teams[e.team].reveal(e.pos, e.def.sight)
	for e in buildings:
		teams[e.team].reveal(e.pos, e.def.sight if e.done else 8.0)
	for s in strikes:
		teams[s.team].reveal(s.pos, s.sight())
