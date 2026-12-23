extends SceneTree
## Plays through the real interface with injected mouse and keys, saving screenshots.
## godot --path . -s tests/ui_test.gd -- OUTPUT_DIR

var out := ""
var main: Node
var failed := 0

func check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	failed += int(not ok)

func wait(secs: float) -> void:
	await create_timer(secs).timeout

func shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/" + n + ".png")

func mouse(p: Vector2, button := MOUSE_BUTTON_LEFT, to := Vector2.INF) -> void:
	var xf := root.get_final_transform()
	for down in [true, false]:
		var q := p if down or to == Vector2.INF else to
		var m := InputEventMouseMotion.new()
		m.position = xf * q
		m.global_position = m.position
		m.button_mask = MOUSE_BUTTON_MASK_LEFT if not down and button == MOUSE_BUTTON_LEFT else 0
		Input.parse_input_event(m)
		var e := InputEventMouseButton.new()
		e.position = xf * q
		e.global_position = e.position
		e.button_index = button
		e.pressed = down
		Input.parse_input_event(e)
		await process_frame
		await process_frame

func key(k: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = k
		e.physical_keycode = k
		e.pressed = down
		Input.parse_input_event(e)
		await process_frame

func _initialize() -> void:
	out = OS.get_cmdline_user_args()[0]
	run()

func run() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await wait(0.5)
	await shot("1_menu")
	main.start("usa")
	await wait(1.0)
	var p: Player = main.player
	var w: World = p.world
	p.edge_scroll = false # the real pointer must not move the camera
	Engine.time_scale = 4.0
	Engine.physics_ticks_per_second = 120 # keeps each step at 1/30 s
	Engine.max_physics_steps_per_frame = 32
	var eng: Unit = w.units.filter(func(u): return u.team == 0 and u.key == "engineer")[0]
	await mouse(p.screen_of(eng))
	check(p.my_engineer() == eng, "click selects the engineer")
	await process_frame
	check(p.hud.portrait.visible and p.hud.portrait.shown == "engineerusa", "the unit card shows the engineer's portrait")
	await key(KEY_Q)
	check(p.mode == "build", "Q starts placing a power plant")
	var spot := Vector2(-68, 88)
	await mouse(p.cam.unproject_position(w.at(spot)))
	check(eng.order == "build", "click places the building")
	await wait(1.0)
	await shot("2_building")
	await wait(20.0)
	check(w.has_built(0, "power"), "power plant finished")
	await mouse(p.screen_of(eng))
	await key(KEY_E)
	await mouse(p.cam.unproject_position(w.at(Vector2(-106, 90))))
	await wait(30.0)
	var bar := w.nearest_building(0, "barracks", Vector2.ZERO)
	check(bar != null, "barracks finished")
	if bar:
		await mouse(p.cam.unproject_position(w.at(bar.pos)))
		check(p.my_building() == bar, "click selects the barracks")
		await key(KEY_Q)
		await key(KEY_W)
		check(bar.queue.size() == 2, "hotkeys queue two soldiers")
		await shot("3_production")
		await wait(18.0)
	# Bring the soldiers into the middle of the view, clear of the bottom bar.
	p.focus = w.units.filter(func(u): return u.team == 0 and u.def.has("dmg"))[0].pos
	await wait(0.5)
	await mouse(Vector2(150, 60), MOUSE_BUTTON_LEFT, Vector2(1450, 660))
	check(p.my_units().size() == 2, "drag box selects both soldiers")
	await process_frame
	await shot("3b_card")
	var pic: Image = p.hud.portrait.view.get_texture().get_image()
	var rows := range(pic.get_height()).filter(func(y): return range(pic.get_width()).any(func(x): return not pic.get_pixel(x, y).is_equal_approx(pic.get_pixel(0, 0))))
	check(p.hud.portrait.shown == "vanguardusa" and rows.size() > pic.get_height() * 0.6, "the portrait follows the selection and fills its frame")
	await mouse(p.cam.unproject_position(w.at(Vector2(-80, 70))), MOUSE_BUTTON_RIGHT)
	check(p.my_units().all(func(u): return u.order == "move"), "right click orders a move")
	# A staged battle for the screenshot and frame rate.
	Engine.time_scale = 1.0
	Engine.physics_ticks_per_second = 30
	var ours := ["bison", "bison", "vanguard", "pike", "coyote", "dragonfly", "skylance"]
	var theirs := ["ox", "ox", "rampart", "breaker", "cicada", "crane", "basalt", "monsoon"]
	for i in 75:
		w.add_unit(0, ours[i % 7], Vector2(-20 + (i % 15) * 3, 30 + i / 15 * 3)).set_order("amove", Vector2(0, -20))
		w.add_unit(1, theirs[i % 8], Vector2(-20 + (i % 15) * 3, -12 - i / 15 * 3)).set_order("amove", Vector2(0, 30))
	p.focus = Vector2(0, 10)
	p.zoom = 60.0
	await wait(2.5)
	var f0 := Engine.get_process_frames()
	var t0 := Time.get_ticks_msec()
	await wait(3.0)
	print("RESULT battle: %.0f fps with %d units" % [(Engine.get_process_frames() - f0) * 1000.0 / (Time.get_ticks_msec() - t0), w.units.size()])
	await shot("4_battle")
	var heard: Dictionary = p.audio.played
	check(p.audio.music.playing and ["inf", "rifle", "cannon", "boom"].all(func(k): return heard.has(k)), "music, unit replies and battle sounds play")
	print("INFO sounds ", heard)
	w.ignited.emit(w.at(Vector2(0, 10)))
	await process_frame
	check(get_nodes_in_group("fires").size() > 0, "burning ground shows flames")
	await key(KEY_ESCAPE)
	check(paused, "Escape pauses")
	main.resume()
	for b in w.buildings.duplicate():
		if b.team == 1:
			b.take_damage(1e6, "blast", 0)
	await wait(0.6)
	check(w.winner == 0 and main.screen != null, "destroying the enemy base shows the result")
	await shot("5_result")
	print("UI FAILED: %d" % failed if failed else "UI PASSED")
	quit(1 if failed else 0)
