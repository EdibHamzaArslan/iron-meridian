class_name AI
## Computer commander. Uses only issue() and what its own fog of war shows.

const PLAN := [["power", 1], ["refinery", 1], ["barracks", 1], ["factory", 1], ["power", 2], ["turret", 1], ["refinery", 2], ["bank", 1], ["airfield", 1], ["turret", 2], ["bank", 2], ["tech", 1], ["power", 3], ["factory", 2], ["bank", 3], ["superpower", 1], ["turret", 4], ["barracks", 2], ["power", 4], ["bank", 5]]
const FLEET := 12 ## most ships at once, so the land army keeps its share
const SHIP_FUND := 3250 ## saved for each of the first two ships
const SPARE := ["tech", "airfield", "shipyard", "turret", "barracks", "factory"] ## sold in this order to buy a hauler
const WEIGHTS := {
	"vanguard": 3.0, "pike": 3.0, "coyote": 1.5, "bison": 4.0, "skylance": 0.6, "heron": 0.4, "dragonfly": 2.0, "shrike": 1.2,
	"rampart": 3.0, "breaker": 1.5, "ox": 4.0, "cicada": 1.0, "monsoon": 3.0, "basalt": 2.0, "swift": 0.7, "crane": 1.5,
	"marlin": 1.5, "orca": 3.0, "leviathan": 2.0, "egret": 2.0, "mantis": 3.0, "typhoon": 2.0,
}

var world: World
var team := 1
var clock := 0.0
var next_wave := 300.0
var wave_size := 8
var wave: Array = []
var wave_hp := 0.0
var wave_goal := Vector2.ZERO
var searching := false
var sailing := false
var plan := PLAN
var air_seen := 0
var known := {} ## enemy buildings seen: id -> position
var rng := RandomNumberGenerator.new()

func _init(w: World, t: int, easy := false, rng_seed := 1) -> void:
	world = w
	team = t
	rng.seed = rng_seed
	plan = PLAN.map(func(p): return [Data.superpower(w.teams[t].faction), 1] if p[0] == "superpower" else p)
	if w.map.has_sea():
		plan.insert(9, ["shipyard", 1])
	if easy:
		next_wave = 420.0
		world.teams[t].gather = 0.75

func tick(d: float) -> void:
	clock -= d
	if clock > 0.0:
		return
	clock = 1.0
	_observe()
	var saving := _build()
	_train(saving)
	_strike()
	_fight()
	_sail()

## Late on, both sides are poor and could rebuild forever. So it stops repairing and
## expanding, and puts everything but haulers into large attacks that finish the match.
func last_stand() -> bool:
	return world.time >= World.LATE

func mine(key: String) -> Array:
	return world.units.filter(func(u): return u.team == team and u.key == key)

func owned() -> Array:
	return world.buildings.filter(func(b): return b.team == team)

func _observe() -> void:
	var air := 0
	for u in world.units:
		if u.team != team and u.flies() and world.sees(team, u):
			air += 1
	air_seen = maxi(air_seen, air)
	var standing := {}
	for b in world.buildings:
		standing[b.get_instance_id()] = true
		if b.team != team and world.sees(team, b):
			known[b.get_instance_id()] = b.pos
	for id in known.keys():
		if world.teams[team].fog_at(known[id]) == 2 and not standing.has(id):
			known.erase(id)

## Returns the credits to hold back for the next building.
func _build() -> int:
	var engineers := mine("engineer")
	var bases := owned()
	var hqs := bases.filter(func(b): return b.key == "hq" and b.done)
	if engineers.size() < (2 if world.time > 150.0 else 1) and not hqs.is_empty() and hqs[0].queue.is_empty():
		world.issue(team, {"type": "train", "building": hqs[0], "key": "engineer"})
	var free := engineers.filter(func(u): return u.order in ["idle", "move"])
	var counts := {}
	for b in bases:
		counts[b.key] = counts.get(b.key, 0) + 1
	for u in engineers:
		if u.order == "build":
			counts[u.build_key] = counts.get(u.build_key, 0) + 1
	for b in bases:
		if free.is_empty() or last_stand():
			break
		var tended := engineers.any(func(u): return u.order == "repair" and u.target == b)
		if not tended and (not b.done or b.hp < b.max_hp * 0.7):
			world.issue(team, {"type": "repair", "units": [free.pop_back()], "target": b})
	var want := ""
	if hqs.is_empty() and not counts.has("hq"):
		want = "hq"
	elif world.teams[team].low_power() and world.has_built(team, "hq"):
		want = "power"
	else:
		for p in (plan if not last_stand() else PLAN.slice(0, 4)):
			if p[0] == "shipyard" and _shore_site(bases[0].pos).x < 0:
				continue # no explored shore yet
			if counts.get(p[0], 0) < p[1]:
				want = p[0]
				break
	if want == "":
		return 0
	var def: Dictionary = Data.BUILDINGS[want]
	if def.needs != "" and not world.has_built(team, def.needs):
		return 0
	if not free.is_empty() and world.teams[team].credits >= def.cost:
		var cell := _site(want, bases)
		if cell.x >= 0:
			world.issue(team, {"type": "build", "units": [free[0]], "key": want, "cell": cell})
	return def.cost

## Fires the superpower where it catches the most enemy buildings it has seen.
func _strike() -> void:
	var b := world.strike_building(team)
	if b == null or b.charge < 1.0 or known.is_empty():
		return
	var best := Vector2.INF
	var most := 0
	for p: Vector2 in known.values():
		var n := known.values().filter(func(q): return p.distance_to(q) <= b.def.strike.radius).size()
		if n > most:
			most = n
			best = p
	world.issue(team, {"type": "strike", "building": b, "pos": best})

func _site(key: String, bases: Array) -> Vector2i:
	var size: Vector2i = Data.BUILDINGS[key].size
	var home: Vector2 = bases[0].pos
	if key == "shipyard":
		return _shore_site(home)
	var anchor := home
	if key == "turret":
		anchor = home + world.map.front(team) * 30.0 + Vector2(rng.randf_range(-14, 14), rng.randf_range(-14, 14))
	for i in 220:
		var way: Vector2 = Vector2.from_angle(i * 2.39996) * world.map.def.layout[team]
		var p := anchor + way * (2.0 if key == "turret" else 12.0) + way * 2.2 * sqrt(float(i))
		var cell := world.map.cell_of(p) - size / 2
		var lane := Rect2i(cell, size).grow(2)
		if bases.any(func(b): return b.rect.intersects(lane)):
			continue
		if world.placement_error(team, key, cell) == "":
			return cell
	return Vector2i(-1, -1)

func _shore_site(home: Vector2) -> Vector2i:
	var size: Vector2i = Data.BUILDINGS.shipyard.size
	for r in range(40, 68, 2):
		for i in 36:
			var cell := world.map.cell_of(home + Vector2.from_angle(i * TAU / 36.0) * r) - size / 2
			if world.placement_error(team, "shipyard", cell) == "":
				return cell
	return Vector2i(-1, -1)

func _train(saving: int) -> void:
	var t := world.teams[team]
	var haulers := mine("hauler").size()
	var army := _army().size()
	var broke := _broke(haulers)
	if broke:
		_raise_cash(haulers)
	# Ships cost more than most land units, so without savings the army always spends the money first.
	var navy := 0
	if army >= 6 and _fleet().size() < 2 and owned().any(func(b): return b.key == "shipyard" and b.done and b.queue.is_empty()):
		navy = SHIP_FUND
	for b in owned():
		# Rifles barely scratch buildings, so late money goes to vehicles.
		if last_stand() and b.key == "barracks" and world.has_built(team, "factory"):
			continue
		if not b.done or b.queue.size() >= 2 or (broke and b.key != "refinery"):
			continue
		if b.key == "refinery":
			var refs := owned().filter(func(o): return o.key == "refinery").size()
			if haulers < refs * 3 and b.queue.is_empty():
				world.issue(team, {"type": "train", "building": b, "key": "hauler"})
			continue
		if b.key == "hq":
			continue
		if b.key == "shipyard" and _fleet().size() >= FLEET:
			continue
		if b.rally == Vector2.INF and b.key != "shipyard":
			world.issue(team, {"type": "rally", "building": b, "pos": _rally()})
		var pick := _pick(b)
		if pick == "":
			continue
		var hold := (saving if army >= 6 else saving / 3) + navy
		if navy > 0 and b.key == "shipyard":
			hold = 0
		if t.credits >= Data.item(pick).cost + hold:
			world.issue(team, {"type": "train", "building": b, "key": pick})

## True while income must be restored before anything else is trained.
func _broke(haulers: int) -> bool:
	if world.nearest_deposit(team, Vector2.ZERO) == null:
		return false
	if not world.has_built(team, "refinery"):
		return world.has_built(team, "hq") or not mine("engineer").is_empty()
	return haulers < 2 and not owned().any(func(b): return b.key == "refinery" and not b.queue.is_empty())

## Sells one building when no hauler is left and there is no money to get one.
func _raise_cash(haulers: int) -> void:
	var refs := owned().filter(func(b): return b.key == "refinery")
	if haulers > 0 or refs.any(func(b): return not b.done):
		return
	var need: int = Data.BUILDINGS.refinery.cost if refs.is_empty() else Data.UNITS.hauler.cost
	if world.teams[team].credits >= need:
		return
	for key in SPARE:
		for b in owned():
			if b.key == key and b.done:
				world.issue(team, {"type": "sell", "building": b})
				return

func _pick(b: Building) -> String:
	var total := 0.0
	var opts := {}
	for k in Data.makes(b.key, world.teams[team].faction):
		var w: float = WEIGHTS.get(k, 0.0)
		if Data.UPGRADES.has(k):
			w = 0.0 if world.teams[team].upgrades.has(k) else 1.0
		if k in ["skylance", "cicada", "pike", "swift"]:
			w += air_seen * 0.8
		var def := Data.item(k)
		if def.has("needs") and not world.has_built(team, def.needs):
			w = 0.0
		if def.get("kind", "") == "jet" and b.free_pads() <= 0:
			w = 0.0
		if w > 0.0:
			opts[k] = w
			total += w
	var r := rng.randf() * total
	for k in opts:
		r -= opts[k]
		if r <= 0.0:
			return k
	return ""

func _army() -> Array:
	return world.units.filter(func(u): return u.team == team and u.def.has("dmg") and not u.floats())

func _fleet() -> Array:
	return world.units.filter(func(u): return u.team == team and u.floats())

## Ships gather, then sail against one known enemy building after another.
func _sail() -> void:
	var fleet := _fleet()
	if fleet.size() < 2:
		sailing = false
	var ready := fleet.filter(func(u): return u.order == "idle")
	if ready.is_empty():
		return
	var goal := _threat(true)
	if goal == Vector2.INF:
		sailing = sailing or fleet.size() >= 4 or last_stand()
		if not sailing:
			return
		goal = world.map.def.start[1 - team] if known.is_empty() else known.values()[rng.randi() % known.size()]
	world.issue(team, {"type": "amove", "units": ready, "pos": goal})

func _fight() -> void:
	var army := _army()
	var threat := _threat()
	wave = wave.filter(func(u): return is_instance_valid(u) and u.alive)
	var home := army.filter(func(u): return u not in wave)
	if threat != Vector2.INF:
		var idle := home.filter(func(u): return u.order in ["idle", "move"])
		if not idle.is_empty():
			world.issue(team, {"type": "amove", "units": idle, "pos": threat})
	if wave.is_empty():
		if last_stand():
			wave_size = 24 # small waves only feed the defences
		elif world.time > next_wave + 120.0:
			wave_size = 8 # cannot afford a bigger army, so attack with what there is
		if world.time >= next_wave and home.size() >= wave_size and threat == Vector2.INF:
			# Early attacks stay small. Sized by value, because some units are cheap and come in groups.
			var budget := wave_size * 500
			for u in home:
				if budget > 0:
					wave.append(u)
					budget -= int(u.def.cost) / int(u.def.get("count", 1))
			wave_hp = _hp(wave)
			wave_goal = _goal()
			wave_size = mini(wave_size + 4, 60)
			world.issue(team, {"type": "amove", "units": wave, "pos": wave_goal})
		return
	if not last_stand() and _hp(wave) < wave_hp * 0.3:
		world.issue(team, {"type": "move", "units": wave, "pos": _rally()})
		wave = []
		next_wave = world.time + 60.0
		return
	if searching and not known.is_empty():
		wave_goal = _goal()
		world.issue(team, {"type": "amove", "units": wave, "pos": wave_goal})
	var ready := wave.filter(func(u): return u.order == "idle" and (not u.def.has("ammo") or u.ammo >= u.def.ammo))
	if not ready.is_empty():
		if wave.any(func(u): return u.pos.distance_to(wave_goal) < 14.0):
			wave_goal = _goal()
		world.issue(team, {"type": "amove", "units": ready, "pos": wave_goal})
	# Reinforce a wave that is going well.
	var spare := home.filter(func(u): return u.order == "idle")
	if world.time > 900.0 and spare.size() >= 8 and threat == Vector2.INF:
		wave.append_array(spare)
		wave_hp += _hp(spare)
		world.issue(team, {"type": "amove", "units": spare, "pos": wave_goal})

func _hp(list: Array) -> float:
	var n := 0.0
	for u in list:
		n += u.hp
	return n

func _rally() -> Vector2:
	var s: Vector2 = world.map.def.start[team]
	return s + world.map.front(team) * 62.0 # outside the base, clear of building sites

func _threat(at_sea := false) -> Vector2:
	for u in world.units:
		if u.floats() == at_sea and u.team != team and u.def.has("dmg") and world.sees(team, u):
			for b in world.buildings:
				if b.team == team and b.dist_to(u.pos) < (50.0 if at_sea else 24.0):
					return u.pos
	return Vector2.INF

func _goal() -> Vector2:
	searching = known.is_empty()
	var from := _rally()
	if not wave.is_empty():
		from = wave[0].pos
	var best := Vector2.INF
	for id in known:
		if best == Vector2.INF or from.distance_to(known[id]) < from.distance_to(best):
			best = known[id]
	if best != Vector2.INF:
		return best
	var start: Vector2 = world.map.def.start[1 - team]
	if world.teams[team].fog_at(start) == 0:
		return start
	var p := Vector2.ZERO
	for i in 30: # look where it has not been yet
		var far: float = world.map.half - 13.0
		var q := Vector2(rng.randf_range(-far, far), rng.randf_range(-far, far))
		if not world.map.is_land(q):
			continue
		p = q
		if world.teams[team].fog_at(p) == 0:
			break
	return p
