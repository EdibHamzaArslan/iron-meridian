class_name Entity extends Node3D
## Anything with a team and health. pos is the simulation position (x, z).

var world: World
var team := 0
var key := ""
var def := {}
var pos := Vector2.ZERO
var hp := 1.0
var max_hp := 1.0
var alive := true
var marked_until := -1.0
var cooldown := 0.0
var aim := 0.0 ## turret direction

func armor() -> String:
	return "structure"

func is_air() -> bool:
	return false

func floats() -> bool:
	return false

## True while carried by a transport, out of play.
func aboard() -> bool:
	return false

func dist_to(p: Vector2) -> float:
	return pos.distance_to(p)

func attack_range() -> float:
	return def.get("range", 0.0)

func can_hit(e: Entity) -> bool:
	return def.has("hits") and ("a" if e.is_air() else "g") in def.hits

func take_damage(amount: float, dtype: String, by: int) -> void:
	if not alive:
		return
	if world.time < marked_until:
		amount *= 1.15
	hp -= amount * Data.DAMAGE[dtype][armor()]
	world.alert(self, by)
	if hp <= 0.0:
		world.kill(self, by)
