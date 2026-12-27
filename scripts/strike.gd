class_name Strike
## One superpower on its way to, or hitting, a spot on the map. Its look is in strike_fx.gd.

signal landed ## the single hit of a missile
signal dived(dive: Dictionary) ## one drone leaves the swarm for {target, to, t}

const DIVE_TIME := 0.7
const FADE := 12.0 ## the fog closes over this many seconds
const MARGIN := 10.0 ## metres seen around the circle

var world: World
var team := 0
var def := {} ## the "strike" entry of the building
var pos := Vector2.ZERO
var from := Vector2.ZERO
var t := 0.0
var hit := false
var sent := 0
var dives: Array = []
var hits := {} ## drones sent per target id

func _init(w: World, b: Building, p: Vector2) -> void:
	world = w
	team = b.team
	def = b.def.strike
	pos = p
	from = b.pos

func ends() -> float:
	return def.delay + def.get("lasts", 0.0)

## True while it still threatens the area.
func active() -> bool:
	return t < ends() or not dives.is_empty()

func over() -> bool:
	return t > ends() + FADE and dives.is_empty()

## How far the launching side sees around the target.
func sight() -> float:
	return (def.radius + MARGIN) * clampf(1.0 - (t - ends()) / FADE, 0.0, 1.0)

func tick(d: float) -> void:
	t += d
	if def.has("dives"):
		_swarm(d)
	elif not hit and t >= def.delay:
		hit = true
		world._hit({"splash": def.radius, "to": pos, "dmg": def.dmg, "dtype": "blast", "team": team, "hits": "g", "burn": false})
		landed.emit()

func _swarm(d: float) -> void:
	while sent < def.dives and t >= def.delay + def.lasts * sent / def.dives:
		sent += 1
		var e := _target()
		var to: Vector2 = pos + Vector2.from_angle(randf() * TAU) * def.radius * sqrt(randf())
		if e:
			hits[e.get_instance_id()] = hits.get(e.get_instance_id(), 0) + 1
			to = _point(e)
		var dive := {"target": e, "to": to, "t": 0.0}
		dives.append(dive)
		dived.emit(dive)
	for x in dives.duplicate():
		x.t += d
		var live: bool = is_instance_valid(x.target) and x.target.alive and not x.target.aboard()
		if live and x.target is Unit:
			x.to = x.target.pos
		if x.t >= DIVE_TIME:
			dives.erase(x)
			world.exploded.emit(world.at(x.to, 1.0), 1.3)
			if live:
				x.target.take_damage(def.dmg, "blast", team)

## Drones spread out: the next one takes the target with the fewest so far.
func _target() -> Entity:
	var best: Entity = null
	var least: int = def.max_hits
	var all := (world.units as Array) + (world.buildings as Array)
	all.shuffle()
	for e in all:
		if e.team != team and e.alive and not e.aboard() and not e.is_air() and e.dist_to(pos) <= def.radius:
			var n: int = hits.get(e.get_instance_id(), 0)
			if n < least:
				least = n
				best = e
	return best

func _point(e: Entity) -> Vector2:
	if e is Unit:
		return e.pos
	var r: Rect2 = e.world_rect()
	return r.position + r.size * Vector2(randf_range(0.2, 0.8), randf_range(0.2, 0.8))
