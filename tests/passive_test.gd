extends SceneTree
## Real game loop, sped up: a player who does nothing must be attacked and lose.
## godot --headless --path . -s tests/passive_test.gd -- usa|china [easy] [bridges]

func _initialize() -> void:
	run()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.easy = "easy" in args
	main.map_key = "bridges" if "bridges" in args else "saltpan"
	main.start(args[0])
	# time_scale stretches each physics step, so raise the tick rate to keep steps at 1/30 s.
	Engine.time_scale = 40.0
	Engine.physics_ticks_per_second = 30 * 40
	Engine.max_physics_steps_per_frame = 60
	var w: World = main.player.world
	var hit := [0.0]
	w.message.connect(func(t, text): if t == 0 and hit[0] == 0.0 and "attack" in text: hit[0] = w.time)
	var t0 := Time.get_ticks_msec()
	while w.winner < 0 and w.time < 1500.0 and Time.get_ticks_msec() - t0 < 80000:
		await process_frame
	await process_frame
	await process_frame
	var ok: bool = w.winner == 1 and main.screen != null
	print("%s passive %s: winner %d at %.1f min, first attack %.1f min" % ["ok   " if ok else "FAIL ", args, w.winner, w.time / 60.0, hit[0] / 60.0])
	quit(0 if ok else 1)
