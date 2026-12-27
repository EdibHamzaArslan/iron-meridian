class_name Portrait extends TextureRect
## A small rendered picture of one unit or building, drawn once each time the subject changes.

const SHIP_FRAME := 22.75 ## metres shown for every ship, so that big ships look big

var view := SubViewport.new()
var cam := Camera3D.new()
var model: Node3D
var shown := ""

func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	expand_mode = EXPAND_IGNORE_SIZE

func _ready() -> void:
	view.size = Vector2i(size * 2.0)
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(view)
	texture = view.get_texture()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	view.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF # it is drawn once, so nothing may still be gliding
	view.add_child(cam)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 70, 0)
	sun.light_color = Color("fff0d8")
	sun.light_energy = 1.5
	view.add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("2b323b")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("b8c4d8")
	env.environment.ambient_light_energy = 0.7
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	view.add_child(env)

## key is a unit or building key, or "" for nothing.
func subject(key: String, faction: String) -> void:
	visible = key != ""
	if key == "" or key + faction == shown:
		return
	shown = key + faction
	if model:
		model.free()
	model = Visuals.unit(key, faction) if Data.UNITS.has(key) else Visuals.building(key, faction)
	view.add_child(model)
	var bounds := AABB()
	for m: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if m.visible and not m.name.begins_with("Rotor"):
			var a := m.global_transform * m.get_aabb()
			bounds = a if bounds.size == Vector3.ZERO else bounds.merge(a)
	# Models face +Z, so this looks at the front from slightly above. Ships are long, so theirs is steeper.
	var ship: bool = Data.UNITS.has(key) and Data.UNITS[key].kind == "ship"
	var mid := bounds.get_center()
	cam.position = mid + (Vector3(0.4, 0.95, 0.75) if ship else Vector3(0.75, 0.5, 1.0)).normalized() * (bounds.size.length() + 1.0)
	cam.look_at(mid)
	var reach := Vector2.ZERO
	for i in 8:
		var q := cam.global_transform.affine_inverse() * bounds.get_endpoint(i)
		reach = reach.max(Vector2(absf(q.x), absf(q.y)))
	cam.size = SHIP_FRAME if ship else maxf(reach.y, reach.x * size.y / size.x) * 2.06
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
