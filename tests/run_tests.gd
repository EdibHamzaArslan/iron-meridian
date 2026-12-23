extends SceneTree
## godot --headless --path . -s tests/run_tests.gd [-- matches=N]

var failed := 0

func check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		failed += 1

func make(a := "usa", b := "china") -> World:
	var w := World.new()
	w.manual = true
	root.add_child(w)
	w.setup(a, b)
	return w

func run(w: World, secs: float) -> void:
	for i in int(secs * 20.0):
		w.step(0.05)

func own(w: World, team: int, key: String) -> Building:
	return w.nearest_building(team, key, Vector2.ZERO)

func put(w: World, team: int, key: String, cell: Vector2i) -> Building:
	var b := w.add_building(team, key, cell)
	b.construct(999.0)
	return b

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "rules":
			rules()
		elif a == "combat":
			combat()
		elif a.begins_with("match="):
			play(int(a.get_slice("=", 1)))
	print("FAILED: %d" % failed if failed else "ALL PASSED")
	quit(1 if failed else 0)

func rules() -> void:
	var w := make()
	var hq := own(w, 0, "hq")
	var eng: Unit = w.units.filter(func(u): return u.team == 0 and u.key == "engineer")[0]
	var site := hq.rect.position + Vector2i(10, 0)
	var path := w.map.find_path(GameMap.START[0], GameMap.START[1])
	check(path.size() > 20 and path[-1].distance_to(GameMap.START[1]) < 20.0, "bases are connected by a path")
	check(w.issue(0, {"type": "build", "units": [eng], "key": "barracks", "cell": site}) == "Requires Power Plant", "prerequisite enforced")
	check(w.issue(0, {"type": "build", "units": [eng], "key": "power", "cell": hq.rect.position}) != "", "cannot build on a building")
	check(w.issue(1, {"type": "stop", "units": [eng]}) != "", "cannot command enemy units")
	check(w.issue(0, {"type": "build", "units": [eng], "key": "power", "cell": site}) == "", "power plant accepted")
	run(w, 25.0)
	check(w.has_built(0, "power") and w.teams[0].made == 120, "power plant constructed and supplies power")
	var bar := put(w, 0, "barracks", hq.rect.position + Vector2i(0, -9))
	var c := w.teams[0].credits
	check(w.issue(0, {"type": "train", "building": bar, "key": "vanguard"}) == "" and w.teams[0].credits == c - int(Data.UNITS.vanguard.cost), "training charges credits")
	check(w.issue(0, {"type": "cancel", "building": bar, "index": 0}) == "" and w.teams[0].credits == c, "cancel refunds in full")
	check(w.issue(0, {"type": "train", "building": bar, "key": "rampart"}) != "", "cannot train the other side's units")
	w.issue(0, {"type": "train", "building": bar, "key": "vanguard"})
	run(w, 8.0)
	check(w.units.any(func(u): return u.key == "vanguard"), "soldier trained")
	put(w, 0, "refinery", hq.rect.position + Vector2i(-9, -1))
	c = w.teams[0].credits
	run(w, 60.0)
	check(w.teams[0].credits > c, "haulers earn credits (+%d in 60 s, 2 haulers)" % (w.teams[0].credits - c))
	put(w, 0, "factory", hq.rect.position + Vector2i(-1, 9))
	var air := put(w, 0, "airfield", hq.rect.position + Vector2i(9, 8))
	put(w, 0, "tech", hq.rect.position + Vector2i(-10, 9))
	w.teams[0].credits = 20000
	var got := 0
	for i in 6:
		if w.issue(0, {"type": "train", "building": air, "key": "shrike"}) == "":
			got += 1
	check(got == 4, "jets limited to four pads")
	w.issue(0, {"type": "sell", "building": hq})
	check(not hq.alive and w.winner == -1, "selling one building does not end the match")
	for b in w.buildings.duplicate():
		if b.team == 0:
			w.issue(0, {"type": "sell", "building": b})
	check(w.winner == 1, "losing every building ends the match")
	w.free()

func duel(a: String, na: int, b: String, nb: int) -> int:
	var w := make()
	for i in na:
		w.add_unit(0, a, Vector2(-8 + i * 2, 90)).set_order("amove", Vector2(6, 70))
	for i in nb:
		w.add_unit(1, b, Vector2(-8 + i * 2, 72)).set_order("amove", Vector2(6, 92))
	run(w, 60.0)
	var left := [0, 0]
	for u in w.units:
		if u.def.has("dmg"):
			left[u.team] += 1
	w.free()
	return left[0] - left[1]

func combat() -> void:
	check(duel("vanguard", 6, "breaker", 4) > 0, "rifles beat rocket infantry")
	check(duel("pike", 6, "ox", 3) > 0, "rocket infantry beats tanks for equal cost")
	check(duel("bison", 2, "rampart", 6) > 0, "tanks beat rifles")
	check(duel("dragonfly", 2, "cicada", 3) < 0, "anti-air beats aircraft")
	check(duel("dragonfly", 2, "ox", 4) > 0, "aircraft beat tanks without cover")

func play(i: int) -> void:
	var sides := ["usa", "china"] if i % 2 == 0 else ["china", "usa"]
	seed(i + 1)
	var w := make(sides[0], sides[1])
	w.ais = [AI.new(w, 0, false, i * 2 + 1), AI.new(w, 1, false, i * 2 + 2)]
	var t0 := Time.get_ticks_msec()
	var peak := 0
	var ticks := 0
	var mark := -1
	var since := 0.0
	while w.winner < 0 and w.time < 2400.0:
		# A match where nothing is built or lost for 6 minutes has stalled: fail it now.
		var now: int = w.teams[0].built + w.teams[1].built + w.teams[0].lost + w.teams[1].lost + w.buildings.size() * 1000
		if now != mark:
			mark = now
			since = w.time
		elif w.time - since > 360.0:
			break
		w.step(0.05)
		ticks += 1
		peak = maxi(peak, w.units.size())
	var who: String = "none" if w.winner < 0 else sides[w.winner]
	print("RESULT match %d (%s first): %s at %.1f min, peak %d, %.2f ms/tick, built %d/%d lost %d/%d" % [i, sides[0], who, w.time / 60.0, peak, float(Time.get_ticks_msec() - t0) / ticks, w.teams[0].built, w.teams[1].built, w.teams[0].lost, w.teams[1].lost])
	if w.winner < 0:
		for b in w.buildings:
			print("  team %d %s at %s fog(enemy) %d" % [b.team, b.key, b.pos, w.teams[1 - b.team].fog_at(b.pos)])
		for x in w.units.slice(0, 12):
			print("  team %d %s %s at %s dest %s stuck %d path %d/%d" % [x.team, x.key, x.order, x.pos, x.dest, x.stuck_n, x.path_i, x.path.size()])
		for t in 2:
			var c := {}
			for e in (w.units as Array) + (w.buildings as Array):
				if e.team == t:
					var k: String = e.key + ("/" + e.order if e is Unit else "")
					c[k] = c.get(k, 0) + 1
			print("  team %d credits %d power %d/%d wave %d: %s" % [t, w.teams[t].credits, w.teams[t].used, w.teams[t].made, w.ais[t].wave.size(), c])
	check(w.winner >= 0, "match %d has a winner within 40 minutes" % i)
	w.free()
