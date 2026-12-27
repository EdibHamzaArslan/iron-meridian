class_name Overlay extends Control
## Selection rings, health bars, production bars and the drag box.

var player: Player

func _process(_d: float) -> void:
	queue_redraw()

func _draw() -> void:
	var world := player.world
	var px := 900.0 / player.zoom
	var view := get_rect().grow(60)
	for e in (world.units as Array) + (world.buildings as Array):
		if not e.visible or player.cam.is_position_behind(e.position):
			continue
		var p := player.screen_of(e)
		if not view.has_point(p):
			continue
		var chosen: bool = e in player.selected
		var r: float = e.def.radius if e is Unit else e.rect.size.x * 0.9
		var mine: bool = e.team == Player.TEAM
		var c := Color("7dff8a") if mine else Color("ff6a5a")
		if chosen:
			var pts := PackedVector2Array()
			for i in 25:
				pts.append(p + Vector2(cos(i * TAU / 24), sin(i * TAU / 24) * 0.7) * r * px * 1.25)
			draw_polyline(pts, c, 1.5, true)
		if chosen or e.hp < e.max_hp - 1.0:
			_bar(p - Vector2(0, r * px * 0.8 + 14), maxf(r * px * 1.6, 22), e.hp / e.max_hp, c if e.hp > e.max_hp * 0.35 else Color("ffb030"))
		if player.mode == "strike" and player.aim.visible and not mine and not e.is_air() and e.dist_to(Vector2(player.aim.position.x, player.aim.position.z)) <= player.aim.size.x * 0.5:
			draw_arc(p, maxf(r * px * 0.6, 9.0), 0, TAU, 20, Color("ffd040"), 2.5) # would be hit
		if e is Building and mine:
			if not e.done:
				_bar(p - Vector2(0, r * px * 0.8 + 22), r * px * 1.6, e.progress, Color("f0f0f0"))
			elif not e.queue.is_empty():
				_bar(p - Vector2(0, r * px * 0.8 + 22), r * px * 1.6, e.queue[0].t / Data.item(e.queue[0].key).time, Color("6ab8ff"))
			if chosen and e.rally != Vector2.INF:
				var q := player.cam.unproject_position(world.at(e.rally))
				draw_dashed_line(p, q, Color(1, 1, 1, 0.6), 1.5, 6)
				draw_circle(q, 4, Color.WHITE)
	if player.drag_from != Vector2.INF:
		var r := Rect2(player.drag_from, get_local_mouse_position() - player.drag_from).abs()
		draw_rect(r, Color(0.5, 1, 0.6, 0.12))
		draw_rect(r, Color(0.5, 1, 0.6, 0.9), false, 1.5)
	if player.mode in ["amove", "guard"]:
		draw_arc(get_local_mouse_position(), 14, 0, TAU, 20, Color("ff9040") if player.mode == "amove" else Color("50b0ff"), 2.5)

func _bar(mid: Vector2, w: float, k: float, c: Color) -> void:
	var r := Rect2(mid - Vector2(w * 0.5, 2), Vector2(w, 4))
	draw_rect(r.grow(1), Color(0, 0, 0, 0.7))
	draw_rect(Rect2(r.position, Vector2(w * clampf(k, 0, 1), 4)), c)
