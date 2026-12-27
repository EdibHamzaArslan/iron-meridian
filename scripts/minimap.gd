class_name Minimap extends Control

var player: Player
var ground: ImageTexture

func _ready() -> void:
	ground = GameMap.picture(player.world.map.key)

func _process(_d: float) -> void:
	queue_redraw()

func _to_map(p: Vector2) -> Vector2:
	return (p / player.world.map.half + Vector2.ONE) / 2.0 * size

func _draw() -> void:
	var w := player.world
	draw_texture_rect(ground, Rect2(Vector2.ZERO, size), false)
	var cell := size / w.map.fog_n
	var fog := w.teams[Player.TEAM].fog
	for y in w.map.fog_n:
		var x := 0
		while x < w.map.fog_n: # merge equal cells into one strip
			var v := fog[y * w.map.fog_n + x]
			var from := x
			while x < w.map.fog_n and fog[y * w.map.fog_n + x] == v:
				x += 1
			if v < 2:
				draw_rect(Rect2(Vector2(from, y) * cell, Vector2((x - from) * cell.x, cell.y)), Color(0, 0, 0, 0.55 if v == 0 else 0.28))
	for x in w.deposits:
		if x.visible:
			draw_circle(_to_map(x.pos), 3, Color("6fa8ff"))
	for e in (w.buildings as Array) + (w.units as Array):
		if e.visible:
			var c: Color = Data.FACTIONS[w.teams[e.team].faction].color.lightened(0.2)
			var s := 6.0 if e is Building else 3.0
			draw_rect(Rect2(_to_map(e.pos) - Vector2(s, s) * 0.5, Vector2(s, s)), c)
	for s in w.strikes:
		if s.active():
			var beat := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.012)
			draw_circle(_to_map(s.pos), maxf(s.def.radius / w.map.half * size.x * 0.5, 5.0), Color(1, 0.2, 0.1, 0.25 + 0.5 * beat))
			draw_arc(_to_map(s.pos), 12.0 + 6.0 * beat, 0, TAU, 24, Color(1, 0.3, 0.2), 2.0)
	var v := player.get_viewport().get_visible_rect().size - Vector2(0, Hud.HEIGHT)
	var pts := PackedVector2Array()
	for c in [Vector2.ZERO, Vector2(v.x, 0), v, Vector2(0, v.y), Vector2.ZERO]:
		pts.append(_to_map(player.ground(c)).clamp(Vector2.ZERO, size))
	draw_polyline(pts, Color.WHITE, 1.5)
	draw_rect(Rect2(Vector2.ZERO, size), Color("3a4048"), false, 2)

func _gui_input(ev: InputEvent) -> void:
	var p: Vector2 = (ev.position / size * 2.0 - Vector2.ONE) * player.world.map.half if ev is InputEventMouse else Vector2.ZERO
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_RIGHT:
		player.order_at(p, null)
	elif ev is InputEventMouse and ev.button_mask & MOUSE_BUTTON_MASK_LEFT:
		player.focus = p
