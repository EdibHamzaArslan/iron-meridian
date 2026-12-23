class_name Building extends Entity

var rect := Rect2i()
var progress := 0.0 ## construction, 0..1
var done := false
var queue: Array = [] ## of {key, t}
var rally := Vector2.INF
var door_until := 0.0 ## the door stays open until this time
var pads: Array = [null, null, null, null] ## jets by parking pad

func world_rect() -> Rect2:
	return Rect2(Vector2(rect.position) * GameMap.CELL - Vector2(GameMap.HALF, GameMap.HALF), Vector2(rect.size) * GameMap.CELL)

func dist_to(p: Vector2) -> float:
	var r := world_rect()
	return p.distance_to(p.clamp(r.position, r.end))

func exit_point() -> Vector2:
	return pos + Vector2(0, world_rect().size.y * 0.5 + 1.5)

func pad_pos(i: int) -> Vector2:
	return pos + Vector2(-6.0 + 4.0 * i, 2.0)

func construct(d: float) -> void:
	var step := d / float(def.time)
	progress = minf(progress + step, 1.0)
	hp = minf(hp + max_hp * step * 0.9, max_hp)
	if progress >= 1.0:
		done = true
		world.building_done(self)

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
	if def.has("dmg") and not low:
		cooldown -= d
		if cooldown <= 0.0:
			var t := world.acquire(self, attack_range())
			if t:
				world.fire(self, t)
			else:
				cooldown = 0.3
