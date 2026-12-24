class_name Team

const FOG_CELL := 4.0

var id := 0
var fog_n: int ## fog cells per side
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

func _init(i: int, f: String, cells: int) -> void:
	id = i
	fog_n = cells
	faction = f
	fog.resize(fog_n * fog_n)
	explored.resize(fog_n * fog_n)

func low_power() -> bool:
	return used > made

func earn(n: int) -> void:
	credits += int(n * gather)

func fog_at(p: Vector2) -> int:
	var c := Vector2i((p / FOG_CELL + Vector2.ONE * fog_n / 2.0).floor()).clamp(Vector2i.ZERO, Vector2i(fog_n - 1, fog_n - 1))
	return fog[c.y * fog_n + c.x]

func clear_visible() -> void:
	fog = explored.duplicate()

func reveal(p: Vector2, r: float) -> void:
	var c := p / FOG_CELL + Vector2.ONE * fog_n / 2.0
	var k := r / FOG_CELL
	for y in range(maxi(0, int(c.y - k)), mini(fog_n, int(c.y + k) + 1)):
		var half := sqrt(maxf(0.0, k * k - (y + 0.5 - c.y) ** 2))
		for x in range(maxi(0, int(c.x - half + 0.5)), mini(fog_n, int(c.x + half + 0.5))):
			fog[y * fog_n + x] = 2
			explored[y * fog_n + x] = 1
