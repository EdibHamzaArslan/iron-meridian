class_name Unit extends Entity

const LOAD := 250
const CRUISE := 14.0 ## jet altitude

var order := "idle" ## idle move attack amove harvest build repair
var target: Entity
var dest := Vector2.ZERO
var goal := Vector2.ZERO ## where the current path was asked to lead
var guard := Vector2.ZERO
var build_key := ""
var build_cell := Vector2i.ZERO
var path := PackedVector2Array()
var path_i := 0
var repath := 0.0
var think := 0.0
var push_t := 0.0
var best_dist := INF
var stuck_t := 0.0
var stuck_n := 0
var heading := 0.0
# hauler
var deposit: Deposit
var cargo := 0
var work_t := 0.0
# aircraft
var alt := 0.0
var ammo := 0
var home: Building
var phase := "air" ## jets: parked, out (taxi and take-off), air, final (approach), in (roll and taxi)
var leg := 0
var pace := 0.0
var final_len := 1.0

func armor() -> String:
	return def.armor

func kind() -> String:
	return def.kind

func flies() -> bool:
	return def.kind in ["heli", "jet"]

func is_air() -> bool:
	return alt > 1.0

func dist_to(p: Vector2) -> float:
	return maxf(pos.distance_to(p) - float(def.radius), 0.0)

func attack_range() -> float:
	var r: float = def.get("range", 0.0)
	return r + 4.0 if key == "bison" and world.teams[team].upgrades.has("long_barrel") else r

func speed() -> float:
	return pace if kind() == "jet" else float(def.speed)

func set_order(o: String, p := Vector2.ZERO, t: Entity = null) -> void:
	order = o
	target = t
	dest = p
	repath = 0.0
	path = PackedVector2Array()
	path_i = 0
	if o in ["move", "amove"]:
		go(p)
	if o == "idle":
		guard = pos

func go(p: Vector2) -> void:
	goal = p
	path = PackedVector2Array([p]) if flies() else world.map.find_path(pos, p)
	path_i = 0
	best_dist = INF
	stuck_t = 0.0
	stuck_n = 0

func arrived() -> bool:
	return path_i >= path.size()

func tick(d: float) -> void:
	cooldown -= d
	think -= d
	repath -= d
	if kind() == "heli":
		alt = move_toward(alt, 9.0, d * 7.0)
	# Freed objects are falsy but not null, so clear them explicitly.
	if not is_instance_valid(target):
		target = null
	if not is_instance_valid(home):
		home = null
	if kind() == "jet" and _runway(d):
		return
	match order:
		"idle": _idle(d)
		"move":
			if _advance(d):
				set_order("idle")
		"attack":
			if not _valid(target):
				set_order("idle")
			else:
				_engage(d)
		"amove": _attack_move(d)
		"harvest": _harvest(d)
		"build": _build(d)
		"repair": _repair(d)

func _valid(t: Entity) -> bool:
	return t != null and t.alive and can_hit(t) and world.sees(team, t)

func _look() -> void:
	if think <= 0.0:
		think = 0.4
		if def.has("dmg") and not _valid(target):
			target = world.acquire(self, maxf(attack_range(), float(def.sight) * 0.9))

func _idle(d: float) -> void:
	if kind() == "jet":
		if phase == "air":
			_return_to_pad(d)
		else:
			ammo = mini(ammo, int(def.ammo))
			if ammo < int(def.ammo):
				work_t += d
				if work_t > 3.0:
					work_t = 0.0
					ammo += 1
		return
	_look()
	if _valid(target):
		if target.dist_to(guard) < attack_range() + 10.0:
			_engage(d)
			return
		target = null
	if pos.distance_to(guard) > 6.0:
		if arrived():
			go(guard)
		if _advance(d):
			guard = pos # could not get closer, so settle here
	else:
		path_i = path.size()
		_push(d)

func _attack_move(d: float) -> void:
	if kind() == "jet" and ammo <= 0:
		set_order("idle")
		return
	_look()
	if _valid(target):
		_engage(d)
		if not _valid(target):
			target = null
			go(dest)
		return
	if target:
		target = null
		go(dest)
	if _advance(d):
		set_order("idle")

func _engage(d: float) -> void:
	if kind() == "jet" and ammo <= 0:
		set_order("idle")
		return
	var gap := target.dist_to(pos)
	var to := target.pos - pos
	aim = atan2(to.x, to.y)
	if gap < float(def.get("min_range", 0.0)):
		if repath <= 0.0:
			repath = 1.0
			go(pos - to.normalized() * 12.0)
		_advance(d)
		return
	if gap <= attack_range():
		path_i = path.size()
		if kind() == "inf" or flies():
			heading = lerp_angle(heading, aim, minf(d * 8.0, 1.0))
		_push(d)
		if cooldown <= 0.0:
			world.fire(self, target)
			if def.has("ammo"):
				ammo -= 1
		return
	if repath <= 0.0:
		repath = 0.8
		if arrived() or goal.distance_to(target.pos) > 4.0:
			go(target.pos)
	_advance(d)

## Moves along the path; true once there.
func _advance(d: float) -> bool:
	if arrived():
		return true
	var next := path[path_i]
	var last := path_i == path.size() - 1
	var gap := pos.distance_to(next)
	if gap < (0.7 if last else 1.7):
		path_i += 1
		best_dist = INF
		return arrived()
	if gap < best_dist - 0.3:
		best_dist = gap
		stuck_t = 0.0
	else:
		stuck_t += d
		if stuck_t > 1.2:
			stuck_t = 0.0
			best_dist = INF
			stuck_n += 1
			if last and gap < 8.0 or stuck_n > 5:
				path_i = path.size()
				return true
			if not flies():
				path = world.map.find_path(pos, path[-1])
				path_i = 0
			return arrived()
	var dir := (next - pos) / gap
	var v := (dir + world.separation(self)).limit_length(1.0)
	heading = lerp_angle(heading, atan2(dir.x, dir.y), minf(d * 7.0, 1.0))
	if not _valid(target):
		aim = heading
	_shift(v * minf(speed() * d, gap))
	return false

func _push(d: float) -> void:
	# Standing units only need to spread out now and then.
	push_t -= d
	if push_t > 0.0:
		return
	push_t = 0.15
	var s := world.separation(self)
	if s.length() > 0.25:
		_shift(s.limit_length(1.0) * speed() * 0.5 * 0.15)

func _shift(v: Vector2) -> void:
	var edge := GameMap.HALF - 2.0
	if flies() or not world.map.is_free(pos) or world.map.is_free(pos + v):
		pos = (pos + v).clamp(Vector2(-edge, -edge), Vector2(edge, edge))
	elif world.map.is_free(pos + Vector2(v.x, 0)):
		pos.x += v.x
	elif world.map.is_free(pos + Vector2(0, v.y)):
		pos.y += v.y

func _travel(d: float, p: Vector2) -> void:
	if repath <= 0.0 and arrived():
		repath = 1.0
		go(p)
	_advance(d)

# --- jets ---
## Taxi, take-off and landing. True while the airfield, not the order, steers the jet.
func _runway(d: float) -> bool:
	if phase != "air" and (home == null or not home.alive or not home.pads.has(self)):
		phase = "air"
	if phase == "air":
		pace = move_toward(pace, def.speed, d * 22.0)
		alt = move_toward(alt, CRUISE, d * 7.0)
		return false
	var slot := home.pads.find(self)
	var pad := home.pad_pos(slot)
	var turn := home.strip(pad.x - home.pos.x)
	var end := home.strip(home.strip_end(slot))
	match phase:
		"parked":
			heading = lerp_angle(heading, 0.0, minf(d * 4.0, 1.0))
			aim = heading
			if order == "idle" or (order != "move" and ammo <= 0) or (order == "attack" and not _valid(target)):
				return false
			if home.take_strip(self):
				phase = "out"
				leg = 0
				pace = 0.0
		"out":
			if leg == 0:
				if _roll(d, turn, 6.0):
					leg = 1
			elif _roll(d, end, def.speed):
				phase = "air"
				home.strip_user = null
		"final":
			if order != "idle": # called away before touching down
				phase = "air"
				home.strip_user = null
				return false
			var there := _roll(d, end, 18.0)
			alt = minf(alt, CRUISE * pos.distance_to(end) / final_len)
			if there:
				phase = "in"
				leg = 0
		"in":
			if leg == 0:
				if _roll(d, turn, 5.0):
					leg = 1
			elif _roll(d, pad, 5.0):
				phase = "parked"
				home.strip_user = null
				work_t = 0.0
	return true

## Moves straight to p, turning on the spot first when on the ground. True once there.
func _roll(d: float, p: Vector2, top: float) -> bool:
	if pos.distance_to(p) > 0.05:
		var want := atan2(p.x - pos.x, p.y - pos.y)
		heading = lerp_angle(heading, want, minf(d * 7.0, 1.0))
		aim = heading
		if alt <= 0.0 and absf(angle_difference(heading, want)) > 0.35:
			return false
	pace = move_toward(pace, top, d * 22.0)
	pos = pos.move_toward(p, pace * d)
	return pos.distance_to(p) < 0.05

func _return_to_pad(d: float) -> void:
	if home == null or not home.alive:
		home = world.claim_pad(self)
		if home == null:
			return
	var slot := home.pads.find(self)
	var gate := home.gate(slot)
	if pos.distance_to(gate) < 14.0 and home.take_strip(self):
		phase = "final"
		final_len = pos.distance_to(home.strip(home.strip_end(slot)))
		return
	if arrived(): # circle until the strip is free
		go(gate + Vector2.from_angle(world.time * 1.5 + slot * 1.6) * 10.0)
	_advance(d)

# --- hauler ---
func _harvest(d: float) -> void:
	if cargo >= LOAD:
		var ref := world.nearest_building(team, "refinery", pos)
		if ref == null:
			return
		if ref.dist_to(pos) > 3.5:
			_travel(d, ref.exit_point())
			return
		work_t += d
		if work_t > 1.5:
			work_t = 0.0
			world.teams[team].earn(cargo)
			cargo = 0
			path_i = path.size()
			repath = 0.0
		return
	if deposit == null or not is_instance_valid(deposit) or deposit.amount <= 0:
		deposit = world.nearest_deposit(team, pos)
		if deposit == null:
			return
	if pos.distance_to(deposit.pos) > 5.5:
		_travel(d, deposit.pos)
		return
	work_t += d
	if work_t > 4.0:
		work_t = 0.0
		cargo = mini(LOAD, deposit.amount)
		deposit.take(cargo)
		if cargo < LOAD and cargo > 0:
			cargo = LOAD
		path_i = path.size()
		repath = 0.0

# --- engineer ---
func _build(d: float) -> void:
	var size: Vector2i = Data.BUILDINGS[build_key].size
	var site := Rect2(GameMap.center(build_cell) - Vector2.ONE, Vector2(size) * GameMap.CELL)
	if pos.distance_to(pos.clamp(site.position, site.end)) > 4.5:
		if arrived() and stuck_n > 5:
			set_order("idle")
			return
		_travel(d, site.get_center())
		return
	var b := world.start_building(self, build_key, build_cell)
	if b:
		set_order("repair", Vector2.ZERO, b)
	else:
		set_order("idle")

func _repair(d: float) -> void:
	var b := target as Building
	if b == null or not b.alive or (b.done and b.hp >= b.max_hp):
		set_order("idle")
		return
	if b.dist_to(pos) > 5.0:
		_travel(d, b.pos)
		return
	path_i = path.size()
	if not b.done:
		b.construct(d)
	else:
		b.hp = minf(b.hp + 40.0 * d, b.max_hp)
