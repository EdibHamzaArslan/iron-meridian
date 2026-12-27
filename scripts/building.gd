class_name Building extends Entity

var rect := Rect2i()
var progress := 0.0 ## construction, 0..1
var done := false
var strip_user: Unit ## the one jet allowed on the strip
var queue: Array = [] ## of {key, t}
var rally := Vector2.INF
var pay_t := 0.0 ## time since a bank last paid
var charge := 0.0 ## a superpower is ready at 1
var quay := Vector2.ZERO ## where a shipyard launches ships
var door_until := 0.0 ## the door stays open until this time
var pads: Array = [null, null, null, null] ## jets by parking pad

func world_rect() -> Rect2:
	return Rect2(Vector2(rect.position) * GameMap.CELL - Vector2(world.map.half, world.map.half), Vector2(rect.size) * GameMap.CELL)

func dist_to(p: Vector2) -> float:
	var r := world_rect()
	return p.distance_to(p.clamp(r.position, r.end))

func exit_point() -> Vector2:
	if def.has("naval"):
		return quay
	return pos + Vector2(0, world_rect().size.y * 0.5 + 1.5)

func pad_pos(i: int) -> Vector2:
	return pos + Vector2(-6.0 + 4.0 * i, 1.0)

## A point on the airfield's strip, which runs along its front edge.
func strip(x: float) -> Vector2:
	return pos + Vector2(x, 5.6)

## Each jet uses the far end, so every take-off and landing has room to roll.
func strip_end(slot: int) -> float:
	return 9.0 if slot < 2 else -9.0

## Where a jet turns in to land.
func gate(slot: int) -> Vector2:
	var edge := world.map.half - 4.0
	return strip(strip_end(slot) + signf(strip_end(slot)) * 30.0).clamp(Vector2(-edge, -edge), Vector2(edge, edge))

func take_strip(u: Unit) -> bool:
	if strip_user and is_instance_valid(strip_user) and strip_user.alive and strip_user != u:
		return false
	strip_user = u
	return true

func construct(d: float) -> void:
	var step := d / float(def.time)
	progress = minf(progress + step, 1.0)
	hp = minf(hp + max_hp * step * 0.9, max_hp)
	if progress >= 1.0:
		done = true
		world.building_done(self)

## Seconds until the superpower is ready.
func charge_left() -> float:
	return (1.0 - charge) * def.strike.charge * (2.0 if world.teams[team].low_power() else 1.0)

func queued_jets() -> int:
	return queue.filter(func(q): return Data.item(q.key).get("kind", "") == "jet").size()

func free_pads() -> int:
	return pads.count(null) - queued_jets()

func tick(d: float) -> void:
	if not done:
		return
	var low: bool = world.teams[team].low_power()
	if not queue.is_empty():
		queue[0].t += d * (0.5 if low else 1.0)
		if queue[0].t >= Data.item(queue[0].key).time:
			var k: String = queue.pop_front().key
			world.finish_item(self, k)
	if def.has("pays"):
		pay_t += d * (0.5 if low else 1.0)
		if pay_t >= def.pay_time:
			pay_t -= def.pay_time
			world.teams[team].earn(def.pays)
			world.paid.emit(self)
	if def.has("strike") and charge < 1.0:
		charge = minf(charge + d * (0.5 if low else 1.0) / float(def.strike.charge), 1.0)
		if charge >= 1.0:
			world.message.emit(team, def.strike.name + " ready to launch")
			world.message.emit(1 - team, "Warning: the enemy %s can attack now" % def.strike.name)
	if def.has("dmg") and not low:
		cooldown -= d
		if cooldown <= 0.0:
			var t := world.acquire(self, attack_range(), pos)
			if t:
				world.fire(self, t)
			else:
				cooldown = 0.3
