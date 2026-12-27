extends SceneTree
## godot --headless --path . -s tests/run_tests.gd [-- matches=N]

var failed := 0

func check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		failed += 1

func make(a := "usa", b := "china", map := "saltpan") -> World:
	var w := World.new()
	w.manual = true
	root.add_child(w)
	w.setup(a, b, map)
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
			jets()
			guarding()
			burning()
			superpowers()
			bridges()
			navy()
			transport()
		elif a == "combat":
			combat()
		elif a.begins_with("match="):
			play(int(a.get_slice("=", 1)), a.get_slice("=", 2) if a.count("=") > 1 else "saltpan")
	print("FAILED: %d" % failed if failed else "ALL PASSED")
	quit(1 if failed else 0)

func rules() -> void:
	var w := make()
	var hq := own(w, 0, "hq")
	var eng: Unit = w.units.filter(func(u): return u.team == 0 and u.key == "engineer")[0]
	var site := hq.rect.position + Vector2i(10, 0)
	var path := w.map.find_path(w.map.def.start[0], w.map.def.start[1])
	check(path.size() > 20 and path[-1].distance_to(w.map.def.start[1]) < 20.0, "bases are connected by a path")
	check(not w.units.any(func(u): return u.key == "hauler"), "no hauler before the first refinery")
	run(w, 60.0)
	check(w.teams.all(func(t): return t.credits == 5000), "both sides start with 5000 credits and get none for free")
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
	check(w.teams[0].credits > c, "haulers earn credits (+%d in 60 s, 1 hauler)" % (w.teams[0].credits - c))
	var bank := put(w, 1, "bank", own(w, 1, "hq").rect.position + Vector2i(-9, -1))
	c = w.teams[1].credits
	w.teams[1].made = 1000
	bank.pay_t = 0.0
	run(w, bank.def.pay_time * 2 + 1.0)
	check(w.teams[1].credits == c + bank.def.pays * 2, "a bank pays on time")
	w._power()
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

func superpowers() -> void:
	var w := make()
	var hq := own(w, 1, "hq")
	var home := own(w, 0, "hq").rect.position
	check("dark_eagle" in w.build_menu(0) and "sky_swarm" not in w.build_menu(0) and "sky_swarm" in w.build_menu(1), "each side is offered only its own superpower")
	var b := put(w, 0, "dark_eagle", home + Vector2i(10, 0))
	check(w.placement_error(0, "dark_eagle", home + Vector2i(0, -9)).begins_with("You can only"), "one superpower per side")
	w.teams[0].made = 1000
	w.teams[1].made = 1000
	run(w, 178.0)
	check(w.issue(0, {"type": "strike", "building": b, "pos": hq.pos}) != "", "cannot launch before the countdown ends")
	run(w, 3.0)
	var plant := put(w, 1, "power", hq.rect.position + Vector2i(7, 0))
	var tank := w.add_unit(1, "ox", hq.pos + Vector2(0, 8))
	check(w.teams[0].fog_at(hq.pos) != 2, "the target starts hidden")
	check(w.issue(0, {"type": "strike", "building": b, "pos": hq.pos}) == "" and b.charge == 0.0, "launches after 3 minutes and starts again")
	check(w.teams[0].fog_at(hq.pos) == 2, "the target is visible at once")
	run(w, 5.5)
	check(hq.alive and hq.hp < hq.max_hp * 0.3 and not tank.alive and not plant.alive, "Dark Eagle destroys what it hits, but a healthy Headquarters survives")
	run(w, 13.0)
	check(w.teams[0].fog_at(hq.pos) == 1 and w.strikes.is_empty(), "the fog closes again")
	w.free()

	w = make()
	hq = own(w, 0, "hq")
	b = put(w, 1, "sky_swarm", own(w, 1, "hq").rect.position + Vector2i(-9, 0))
	b.charge = 1.0
	var plants := [put(w, 0, "power", hq.rect.position + Vector2i(7, 0)), put(w, 0, "power", hq.rect.position + Vector2i(0, 7))]
	var men := range(5).map(func(i): return w.add_unit(0, "vanguard", hq.pos + Vector2(-8, i * 2 - 4)))
	w.issue(1, {"type": "strike", "building": b, "pos": hq.pos})
	run(w, 23.0)
	check(hq.alive and hq.hp < hq.max_hp and plants.all(func(p): return not is_instance_valid(p) or not p.alive) and men.all(func(m): return not is_instance_valid(m) or not m.alive), "Sky Swarm destroys a base area, but a healthy Headquarters survives")
	w.free()

func burning() -> void:
	var w := make()
	w.teams[1].upgrades["incendiary"] = true
	var lit := [0]
	w.ignited.connect(func(_at): lit[0] += 1)
	var foe := w.add_unit(0, "bison", Vector2(0, 40))
	w.fire(w.add_unit(1, "monsoon", Vector2(0, 10)), foe)
	run(w, 3.0)
	check(lit[0] == 1 and w.fires.size() == 1, "an upgraded Monsoon salvo lights the ground once")
	run(w, World.BURN_TIME)
	check(w.fires.is_empty(), "burning ground goes out")
	w.free()

func jets() -> void:
	var w := make()
	var air := put(w, 0, "airfield", own(w, 0, "hq").rect.position + Vector2i(9, 8))
	var all := []
	for i in 4:
		all.append(w.spawn(air, "shrike"))
	# A move order flies there and comes straight home, so one order covers the whole trip.
	w.issue(0, {"type": "move", "units": all, "pos": Vector2(0, 40)})
	var out := [0.0, 0.0, 0.0, 0.0] ## metres rolled before take-off
	var back := [0.0, 0.0, 0.0, 0.0] ## and after landing
	var top := [0.0, 0.0, 0.0, 0.0]
	var gap := INF
	var jumped := false
	for t in 800:
		var was := all.map(func(u): return [u.pos, u.alt])
		w.step(0.05)
		for i in 4:
			var step: float = all[i].pos.distance_to(was[i][0])
			jumped = jumped or step > 2.0 or absf(all[i].alt - was[i][1]) > 1.0
			top[i] = maxf(top[i], all[i].alt)
			if all[i].alt <= 0.0 and was[i][1] <= 0.0:
				var side := out if top[i] <= 0.0 else back
				side[i] += step
			for j in i:
				if all[i].alt <= 0.0 and all[j].alt <= 0.0:
					gap = minf(gap, all[i].pos.distance_to(all[j].pos))
	check(top.min() > 10.0 and out.min() > 12.0, "four jets taxi out and take off (shortest roll %.1f m)" % out.min())
	check(all.all(func(u): return u.phase == "parked" and u.alt == 0.0 and u.pos.distance_to(air.pad_pos(air.pads.find(u))) < 0.1) and back.min() > 10.0, "four jets land, taxi in and park (shortest roll %.1f m)" % back.min())
	check(gap > 3.0 and not jumped, "jets keep apart on the ground (closest %.1f m) and never jump" % gap)
	w.issue(0, {"type": "move", "units": [all[0]], "pos": Vector2(0, 40)})
	run(w, 0.5)
	w.kill(all[0], 1)
	w.issue(0, {"type": "move", "units": [all[1]], "pos": Vector2(0, 40)})
	run(w, 6.0)
	check(all[1].phase == "air", "a jet destroyed on the strip does not block it")
	w.issue(0, {"type": "move", "units": [all[2]], "pos": Vector2(0, 40)})
	run(w, 0.5)
	w.issue(0, {"type": "sell", "building": air})
	run(w, 6.0)
	check(all[2].phase == "air" and all[3].phase == "air", "jets take off when their airfield is sold")
	w.free()

func guarding() -> void:
	var w := make()
	w.ais.clear()
	var mid := Vector2(0, 40)
	var all := []
	for k in ["bison", "bison", "vanguard", "vanguard", "monsoon", "dragonfly"]:
		all.append(w.add_unit(0, k, Vector2(-6 + all.size() * 2, 75)))
	var truck := w.add_unit(0, "engineer", Vector2(10, 75))
	check(w.issue(0, {"type": "guard", "units": [truck], "pos": mid}) == "Only armed units can guard", "unarmed units cannot guard")
	check(w.issue(0, {"type": "guard", "units": all + [truck], "pos": mid}) == "" and truck.order == "idle", "a mixed group guards with its armed units")
	run(w, 25.0)
	var gap := INF
	for i in all.size():
		for j in i:
			gap = minf(gap, all[i].pos.distance_to(all[j].pos))
	check(all.all(func(u): return u.order == "guard" and u.pos.distance_to(mid) < 18.0) and gap > 2.0, "guards spread out over the area (closest %.1f m)" % gap)
	check(all[4].dest.distance_to(mid) < 3.0, "the longest range stands in the middle")
	var foe := w.add_unit(1, "ox", mid + Vector2(0, -24))
	run(w, 25.0)
	check(not is_instance_valid(foe) or not foe.alive, "guards destroy an enemy in the area")
	check(all.all(func(u): return is_instance_valid(u) and u.order == "guard" and u.pos.distance_to(u.dest) < 4.0), "and return to their posts")
	var bait := w.add_unit(1, "ox", mid + Vector2(0, -24))
	bait.hp = 1e6
	bait.set_order("move", mid + Vector2(0, -100))
	run(w, 25.0)
	check(all.all(func(u): return is_instance_valid(u) and u.pos.distance_to(mid) < 20.0), "guards are not lured away")
	w.kill(bait, 0)
	w.issue(0, {"type": "guard", "units": all, "pos": truck.pos, "target": truck})
	w.issue(0, {"type": "move", "units": [truck], "pos": mid})
	run(w, 25.0)
	check(all.all(func(u): return u.pos.distance_to(truck.pos) < 18.0), "guards follow the unit they protect")
	w.kill(truck, 1)
	run(w, 2.0)
	check(all.all(func(u): return u.order == "guard" and u.area.distance_to(mid) < 5.0), "and hold the place where it was lost")
	w.issue(0, {"type": "stop", "units": all})
	check(all.all(func(u): return u.order == "idle"), "stop ends guarding")
	for u in all:
		w.kill(u, 1)
	var air := put(w, 0, "airfield", own(w, 0, "hq").rect.position + Vector2i(9, 8))
	var jet := w.spawn(air, "shrike")
	w.issue(0, {"type": "guard", "units": [jet], "pos": mid})
	run(w, 20.0)
	check(jet.phase == "air" and jet.pos.distance_to(mid) < 20.0 and jet.ammo == 2, "a guarding jet circles over the area")
	foe = w.add_unit(1, "ox", mid)
	foe.hp = 1e6
	var landed := 0
	var sorties := 0
	var was := "air"
	for t in 2400:
		w.step(0.05)
		landed += int(jet.phase == "parked" and was != "parked")
		sorties += int(jet.phase == "air" and was == "out" and jet.ammo == 2)
		was = jet.phase
	check(landed >= 2 and sorties >= 2 and jet.order == "guard", "it rearms fully and returns by itself (%d landings, %d new sorties)" % [landed, sorties])
	w.issue(0, {"type": "stop", "units": [jet]})
	run(w, 30.0)
	check(jet.phase == "parked", "stop sends the jet home for good")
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

func bridges() -> void:
	var w := make("usa", "china", "bridges")
	var a: Vector2 = w.map.def.start[0]
	var b: Vector2 = w.map.def.start[1]
	var path := w.map.find_path(a, b)
	var decks := [false, false]
	for p in path:
		if w.map.on_bridge(p):
			decks[int(p.x > 0.0)] = true
	check(path[-1].distance_to(b) < 20.0 and decks == [true, true], "the only way between the islands is over both bridges")
	check(Array(path).all(func(p): return w.map.is_land(p)), "ground paths stay off the water")
	check(not w.map.is_free(Vector2(0, 58)) and not w.map.is_free(Vector2(-120, -120)), "the sea blocks ground units")
	check(w.deposits.all(func(d): return w.map.is_free(d.pos) and w.map.find_path(a, d.pos)[-1].distance_to(d.pos) < 3.0), "every deposit can be reached")
	var mid: Vector2 = (w.map.def.bridges[0][0] + w.map.def.bridges[0][1]) / 2.0
	w.teams[0].reveal(mid, 30.0)
	check(w.placement_error(0, "turret", w.map.cell_of(mid)) == "Cannot build on a bridge", "bridges cannot be built on")
	var tank := w.add_unit(0, "bison", a + Vector2(14, -14))
	var heli := w.add_unit(0, "dragonfly", a + Vector2(0, -20))
	w.issue(0, {"type": "move", "units": [tank], "pos": Vector2(0, -50)})
	w.issue(0, {"type": "move", "units": [heli], "pos": Vector2(0, 58)})
	var wet := false
	for t in 1200:
		w.step(0.05)
		wet = wet or not w.map.is_land(tank.pos)
	check(tank.pos.distance_to(Vector2(0, -50)) < 8.0 and not wet, "a tank drives over the bridge to the middle island")
	check(heli.pos.distance_to(Vector2(0, 58)) < 8.0, "aircraft cross the sea")
	w.free()

## The first place a team may put a shipyard, searching the whole map.
func shore(w: World, team: int, near: Vector2) -> Vector2i:
	var ai := AI.new(w, team)
	return ai._shore_site(near)

func navy() -> void:
	var dry := make()
	check("shipyard" not in dry.build_menu(0) and dry.placement_error(0, "shipyard", Vector2i(40, 40)) == "Needs a shore", "no shipyard on a map without sea")
	dry.free()
	var w := make("usa", "china", "bridges")
	check("shipyard" in w.build_menu(0), "the shipyard is offered on the sea map")
	var pools := 0
	var seen := {}
	for x in w.map.n:
		for y in w.map.n:
			var c := Vector2i(x, y)
			if w.map.sea.is_point_solid(c) or seen.has(c):
				continue
			pools += 1
			var open := [c]
			seen[c] = true
			while not open.is_empty():
				var at: Vector2i = open.pop_back()
				for o in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
					if w.map.sea.is_in_boundsv(at + o) and not w.map.sea.is_point_solid(at + o) and not seen.has(at + o):
						seen[at + o] = true
						open.append(at + o)
	check(pools == 1, "the sea is one connected water (%d)" % pools)
	for t in 2:
		w.teams[t].explored.fill(1)
		w.teams[t].fog.fill(1)
		w.teams[t].credits = 50000
	var hq := own(w, 0, "hq")
	check(w.placement_error(0, "shipyard", hq.rect.position + Vector2i(9, 0)) == "Must stand mostly in the water", "a shipyard cannot stand on land")
	check(w.placement_error(0, "shipyard", w.map.cell_of(Vector2(0, 40))) == "Too far from the shore", "a shipyard cannot stand in open sea")
	check(w.placement_error(0, "power", w.map.cell_of(Vector2(0, 40))) != "", "other buildings cannot stand in the water")
	put(w, 0, "power", hq.rect.position + Vector2i(-7, 0))
	put(w, 0, "factory", hq.rect.position + Vector2i(0, 9))
	var across := [] # west from the base, over the beach and out to sea
	for x in range(0, hq.rect.position.x):
		if w.placement_error(0, "shipyard", Vector2i(x, hq.rect.position.y)) == "":
			across.append(x)
	check(across.size() >= 6 and across[-1] - across[0] == across.size() - 1, "a shipyard fits anywhere along %d m of beach and water" % (across.size() * 2))
	var cell := Vector2i(across[-1], hq.rect.position.y)
	var dry_cells := 0
	for x in 6:
		for y in 6:
			dry_cells += int(w.map.is_land(w.map.center(cell + Vector2i(x, y))))
	check(dry_cells > 0, "a shipyard may stand partly on land (%d of 36 cells)" % dry_cells)
	var farthest := Vector2i(across[0], hq.rect.position.y)
	var eng: Unit = w.units.filter(func(u): return u.team == 0 and u.key == "engineer")[0]
	check(w.issue(0, {"type": "build", "units": [eng], "key": "shipyard", "cell": cell}) == "", "a shipyard is accepted at a shore")
	run(w, 60.0)
	var yard := own(w, 0, "shipyard")
	check(yard != null, "an Engineer Truck builds the shipyard from the shore")
	if yard == null:
		return
	check(w.issue(0, {"type": "train", "building": yard, "key": "leviathan"}) == "Requires Tech Lab", "the big ships need a Tech Lab")
	check(w.issue(0, {"type": "train", "building": yard, "key": "egret"}) != "", "the USA cannot build Chinese ships")
	w.issue(0, {"type": "train", "building": yard, "key": "marlin"})
	run(w, 25.0)
	var boats := w.units.filter(func(u): return u.key == "marlin")
	check(boats.size() == 1 and w.map.is_free(boats[0].pos, true), "a ship is launched into the water")
	# From the northern water to the southern one, which only leads under a bridge.
	var ship := w.add_unit(0, "orca", w.map.nearest_free(Vector2(-90, -60), Vector2.ZERO, true))
	w.issue(0, {"type": "move", "units": [ship], "pos": Vector2(0, 50)})
	var under := false
	var ashore := false
	for t in 1600:
		w.step(0.05)
		under = under or w.map.on_bridge(ship.pos)
		ashore = ashore or not w.map.is_free(ship.pos, true)
	check(under and not ashore and ship.pos.distance_to(Vector2(0, 50)) < 8.0, "a ship sails under a bridge and never touches land")
	w.issue(0, {"type": "move", "units": [ship], "pos": Vector2(-66, 60)})
	run(w, 14.0)
	var tank := w.add_unit(1, "ox", Vector2(-88, 60))
	run(w, 8.0)
	check(not tank.alive or tank.hp < tank.max_hp, "a ship fires at land units in range")
	var foe := w.add_unit(1, "mantis", ship.pos + Vector2(0, 24))
	run(w, 8.0)
	check(foe.hp < foe.max_hp and (not ship.alive or ship.hp < ship.max_hp), "warships fight each other")
	for key in ["egret", "typhoon", "leviathan"]:
		w.add_unit(1 if key != "leviathan" else 0, key, w.map.nearest_free(Vector2(0, 90), Vector2.ZERO, true))
	run(w, 5.0)
	w.issue(0, {"type": "sell", "building": yard})
	check(w.map.grid.is_point_solid(cell) and w.map.grid.is_point_solid(cell + Vector2i(3, 3)), "selling a shipyard leaves water, not land")
	for u in w.units.filter(func(x): return x.floats()):
		w.kill(u, 1)
	check(w.placement_error(0, "shipyard", farthest) == "", "the farthest site is free again")
	eng.pos = hq.pos + Vector2(-20, 0)
	w.issue(0, {"type": "build", "units": [eng], "key": "shipyard", "cell": farthest})
	run(w, 50.0)
	check(own(w, 0, "shipyard") != null and own(w, 0, "shipyard").done, "a truck on the beach finishes the farthest shipyard")
	w.free()

func transport() -> void:
	var w := make("usa", "china", "bridges")
	var home: Vector2 = w.map.def.start[0]
	var ship := w.add_unit(0, "pelican", w.map.nearest_free(Vector2(-60, 140), home, true))
	var men := []
	for i in 4:
		men.append(w.add_unit(0, "vanguard", home + Vector2(16 + i * 2, 10)))
	men.append(w.add_unit(0, "bison", home + Vector2(16, 16)))
	men.append(w.add_unit(0, "bison", home + Vector2(22, 16)))
	var count := w.unit_count(0)
	check(w.issue(0, {"type": "board", "units": [ship], "target": ship}) == "Only land units can board", "ships cannot board")
	check(w.issue(0, {"type": "board", "units": men, "target": ship}) == "", "land units accept the order to board")
	run(w, 40.0)
	var on: Array = men.filter(func(u): return u.aboard())
	check(on.size() == 5 and ship.seats_left() == 2, "the transport fetches 4 soldiers and 1 tank, and the second tank finds no room (%d aboard)" % on.size())
	check(on.all(func(u): return u not in w.units) and w.unit_count(0) == count, "riders are out of play but still count")
	check(w.issue(0, {"type": "move", "units": on, "pos": home}) == "No units", "riders take no orders")
	var beach := Vector2(0, -26) # the middle island, straight across the water
	w.issue(0, {"type": "move", "units": [ship], "pos": beach})
	run(w, 45.0)
	check(ship.riders.is_empty() and on.all(func(u): return u in w.units and w.map.is_free(u.pos) and u.pos.distance_to(beach) < 14.0), "right clicking land lands the riders there")
	check(w.map.is_free(ship.pos, true), "the transport stays in the water")
	w.issue(0, {"type": "board", "units": on, "target": ship})
	run(w, 20.0)
	check(ship.riders.size() == 5, "they board again where the ship waits")
	w.issue(0, {"type": "unload", "units": [ship]})
	run(w, 10.0)
	check(ship.riders.is_empty(), "the unload button empties the ship at the nearest shore")
	w.issue(0, {"type": "board", "units": on, "target": ship})
	run(w, 20.0)
	var lost: int = w.teams[0].lost
	w.kill(ship, 1)
	run(w, 1.0)
	check(w.teams[0].lost == lost + 6, "riders go down with the ship")
	w.free()

func play(i: int, map: String) -> void:
	var sides := ["usa", "china"] if i % 2 == 0 else ["china", "usa"]
	seed(i + 1)
	var w := make(sides[0], sides[1], map)
	w.ais = [AI.new(w, 0, false, i * 2 + 1), AI.new(w, 1, false, i * 2 + 2)]
	var t0 := Time.get_ticks_msec()
	var peak := 0
	var ships := {}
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
		if map == "bridges" and ticks % 200 == 0:
			for u in w.units:
				if u.floats():
					ships[u.get_instance_id()] = u.team
	var who: String = "none" if w.winner < 0 else sides[w.winner]
	print("RESULT %s match %d (%s first): %s at %.1f min, peak %d, %.2f ms/tick, built %d/%d lost %d/%d" % [map, i, sides[0], who, w.time / 60.0, peak, float(Time.get_ticks_msec() - t0) / ticks, w.teams[0].built, w.teams[1].built, w.teams[0].lost, w.teams[1].lost])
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
	if map == "bridges":
		check(ships.values().has(0) and ships.values().has(1), "both computers build ships (%d)" % ships.size())
	check(w.winner >= 0, "%s match %d has a winner within 40 minutes" % [map, i])
	w.free()
