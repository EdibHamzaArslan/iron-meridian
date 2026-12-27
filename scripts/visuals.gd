class_name Visuals
## Loads the models made by tools/build_models.py and colours them for a side.

static func _mat(c: Color, glow := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.8
	if glow:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = 2.0
	return m

static func _box(parent: Node3D, size: Vector3, p: Vector3, c: Color) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	m.mesh = b
	m.position = p
	m.material_override = _mat(c)
	parent.add_child(m)
	return m

static var _scenes := {}
static var _team_mats := {}

static func _model(file: String, faction: String) -> Node3D:
	if not _scenes.has(file):
		_scenes[file] = load("res://models/%s.glb" % file)
	var root: Node3D = _scenes[file].instantiate()
	root.name = "Model"
	if not _team_mats.has(faction):
		_team_mats[faction] = _mat(Data.FACTIONS[faction].color)
	for m: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		for i in m.mesh.get_surface_count():
			if m.mesh.surface_get_material(i).resource_name == "Team":
				m.set_surface_override_material(i, _team_mats[faction])
		if m.name.begins_with("Up_"):
			m.visible = false
	return root

## Models face +Z. Parts named Turret, Rotor, LegL, Door and so on are moved by Player.
static func unit(key: String, faction: String) -> Node3D:
	var root := _model(key, faction)
	root.scale = Vector3.ONE * (1.6 if Data.UNITS[key].kind == "inf" else 1.3) # drawn large, to be easy to see
	return root

static func building(key: String, faction: String) -> Node3D:
	return _model(key + "_" + faction, faction)

## A missile or drone sent by a superpower.
static func craft(file: String, faction: String) -> Node3D:
	var root := _model(file, faction)
	for m: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		m.layers = 2
	return root

static func deposit() -> Node3D:
	var root := Node3D.new()
	for i in 9:
		var a := i * 2.4
		var b := _box(root, Vector3(1.1, 1.6 + fmod(i * 0.7, 1.4), 1.1), Vector3(cos(a), 0, sin(a)) * (0.6 + i * 0.35) + Vector3(0, 0.5, 0), Color("5f8fd6"))
		b.rotation = Vector3(0.3 * sin(a), a, 0.3 * cos(a))
	return root

static func shot(dtype: String) -> Node3D:
	var m := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.3 if dtype == "blast" else 0.2
	s.height = s.radius * 2.0
	s.radial_segments = 6
	s.rings = 3
	m.mesh = s
	m.material_override = _mat(Color("ffd070"), true)
	return m
