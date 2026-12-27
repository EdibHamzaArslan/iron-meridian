extends SceneTree
## Frame rate with 80 units per side in view, about 20 seconds. godot --path . -s tests/bench.gd -- [PICTURE.png]
func _initialize() -> void:
	run()

func run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(0.3).timeout
	main.start("usa")
	await create_timer(0.5).timeout
	var p: Player = main.player
	var w: World = p.world
	p.edge_scroll = false
	w.teams[0].explored.fill(1)
	var sides := [["bison", "bison", "vanguard", "vanguard", "dragonfly"], ["ox", "ox", "rampart", "rampart", "crane"]]
	for i in 80:
		for t in 2:
			var u := w.add_unit(t, sides[t][i % 5], Vector2(-24 + (i % 16) * 3.2, (6 + i / 16 * 4) * (1 if t == 0 else -1)))
			u.max_hp = 1e9 # nobody dies, so every run draws the same number of units
			u.hp = 1e9
			u.set_order("amove", Vector2(-24 + (i % 16) * 3.2, 0))
	p.focus = Vector2.ZERO
	p.zoom = 52.0
	await create_timer(3.0).timeout
	var times: Array[float] = []
	var t0 := Time.get_ticks_usec()
	var last := t0
	while last - t0 < 12_000_000:
		await process_frame
		var now := Time.get_ticks_usec()
		times.append((now - last) / 1000.0)
		last = now
	times.sort()
	print("RESULT bench: %.0f fps average, %.1f ms for the slowest 1%%, %d units, %s" % [times.size() * 1e6 / (last - t0), times[int(times.size() * 0.99)], w.units.size(), RenderingServer.get_video_adapter_name()])
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(args[0])
	quit()
