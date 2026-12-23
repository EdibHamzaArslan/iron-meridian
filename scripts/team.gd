class_name Team

const FOG := 64 ## fog cells per side, 4 m each

var id := 0
var faction := "usa"
var credits := 5000
var gather := 1.0
var made := 0
var used := 0
var upgrades := {}
var built := 0
var lost := 0
var fog := PackedByteArray() ## 0 unexplored, 1 explored, 2 visible
var explored := PackedByteArray()

func _init(i: int, f: String) -> void:
	id = i
	faction = f
	fog.resize(FOG * FOG)
	explored.resize(FOG * FOG)

func low_power() -> bool:
	return used > made

func earn(n: int) -> void:
	credits += int(n * gather)

func fog_at(p: Vector2) -> int:
	var c := Vector2i(((p + Vector2(128, 128)) / 4.0).floor()).clamp(Vector2i.ZERO, Vector2i(FOG - 1, FOG - 1))
	return fog[c.y * FOG + c.x]

func clear_visible() -> void:
	fog = explored.duplicate()

func reveal(p: Vector2, r: float) -> void:
	var c := (p + Vector2(128, 128)) / 4.0
	var k := r / 4.0
	for y in range(maxi(0, int(c.y - k)), mini(FOG, int(c.y + k) + 1)):
		var half := sqrt(maxf(0.0, k * k - (y + 0.5 - c.y) ** 2))
		for x in range(maxi(0, int(c.x - half + 0.5)), mini(FOG, int(c.x + half + 0.5))):
			fog[y * FOG + x] = 2
			explored[y * FOG + x] = 1
