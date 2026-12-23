class_name Minimap extends Control

var player: Player
var ground: ImageTexture

func _ready() -> void:
	var img := Image.create(GameMap.N, GameMap.N, false, Image.FORMAT_RGB8)
	for x in GameMap.N:
		for y in GameMap.N:
			var h := GameMap.height(GameMap.center(Vector2i(x, y)))
			var c := Color("a8967a").darkened(clampf(h / 9.0, 0, 0.5))
			# Buildings are drawn as dots, so only permanent obstacles belong here.
			if player.world.map.grid.is_point_solid(Vector2i(x, y)) and not player.world.buildings.any(func(b): return b.rect.has_point(Vector2i(x, y))):
				c = Color("54483c")
			img.set_pixel(x, y, c)
	ground = ImageTexture.create_from_image(img)

func _process(_d: float) -> void:
	queue_redraw()

func _to_map(p: Vector2) -> Vector2:
	return (p + Vector2(128, 128)) / 256.0 * size

func _draw() -> void:
	var w := player.world
	draw_texture_rect(ground, Rect2(Vector2.ZERO, size), false)
	var cell := size / Team.FOG
	var fog := w.teams[Player.TEAM].fog
	for y in Team.FOG:
		var x := 0
		while x < Team.FOG: # merge equal cells into one strip
			var v := fog[y * Team.FOG + x]
			var from := x
			while x < Team.FOG and fog[y * Team.FOG + x] == v:
				x += 1
			if v < 2:
				draw_rect(Rect2(Vector2(from, y) * cell, Vector2((x - from) * cell.x, cell.y)), Color(0, 0, 0, 0.88 if v == 0 else 0.4))
	for x in w.deposits:
		if x.visible:
			draw_circle(_to_map(x.pos), 3, Color("6fa8ff"))
	for e in (w.buildings as Array) + (w.units as Array):
		if e.visible:
			var c: Color = Data.FACTIONS[w.teams[e.team].faction].color.lightened(0.2)
			var s := 6.0 if e is Building else 3.0
			draw_rect(Rect2(_to_map(e.pos) - Vector2(s, s) * 0.5, Vector2(s, s)), c)
	var v := player.get_viewport().get_visible_rect().size - Vector2(0, Hud.HEIGHT)
	var pts := PackedVector2Array()
	for c in [Vector2.ZERO, Vector2(v.x, 0), v, Vector2(0, v.y), Vector2.ZERO]:
		pts.append(_to_map(player.ground(c)).clamp(Vector2.ZERO, size))
	draw_polyline(pts, Color.WHITE, 1.5)
	draw_rect(Rect2(Vector2.ZERO, size), Color("3a4048"), false, 2)

func _gui_input(ev: InputEvent) -> void:
	var p: Vector2 = ev.position / size * 256.0 - Vector2(128, 128) if ev is InputEventMouse else Vector2.ZERO
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_RIGHT:
		player.order_at(p, null)
	elif ev is InputEventMouse and ev.button_mask & MOUSE_BUTTON_MASK_LEFT:
		player.focus = p
