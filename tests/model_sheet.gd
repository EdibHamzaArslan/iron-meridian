extends SceneTree
## Saves pictures of every model. godot --path . -s tests/model_sheet.gd -- OUTPUT_DIR
func _initialize() -> void:
	run()

func run() -> void:
	await process_frame
	var out := OS.get_cmdline_user_args()[0]
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 40, 0)
	sun.shadow_enabled = true
	root.add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("a8967a")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("b8c4d8")
	env.environment.ambient_light_energy = 0.6
	root.add_child(env)
	for page in [["units", 6, 6.5, 20.0], ["buildings", 6, 20.0, 62.0]]:
		var holder := Node3D.new()
		root.add_child(holder)
		var names := []
		if page[0] == "units":
			for k in Data.UNITS:
				names.append([k, "usa" if Data.UNITS[k].side != "china" else "china"])
		else:
			for side in ["usa", "china"]:
				for k in Data.BUILDINGS:
					names.append([k, side])
		for i in names.size():
			var n: Node3D = Visuals.unit(names[i][0], names[i][1]) if page[0] == "units" else Visuals.building(names[i][0], names[i][1])
			n.position = Vector3((i % page[1]) * page[2], 0, i / page[1] * page[2])
			n.rotation.y = 0.6
			if page[0] == "units" and Data.UNITS[names[i][0]].kind == "inf":
				n.scale = Vector3.ONE * 2.0 # soldiers enlarged for inspection
			holder.add_child(n)
		var mid := Vector3((page[1] - 1) * page[2] * 0.5, 0, page[2])
		cam.size = page[3]
		cam.position = mid + Vector3(0, 60, 60)
		cam.look_at(mid)
		for i in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out + "/models_" + page[0] + ".png")
		holder.free()
	quit()
