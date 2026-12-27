class_name GameMap extends Node3D
## Terrain, blocked cells and path finding. Both halves of a map are mirror images.

const CELL := 2.0
## Lists hold one half of the map; "mirror" gives the other half. Each start is followed by the
## way out of that base, and "layout" flips the order in which the computer tries building sites
## there, so that its refineries end up on the ore side of both bases. A map with islands is sea everywhere else, and bridges join them.
const MAPS := {
	"saltpan": {
		"name": "Saltpan Crossing",
		"half": 128.0, # metres from the middle to each edge; a multiple of 4
		"start": [Vector2(-88, 88), Vector2(88, -88)],
		"exit": [Vector2(1, -1), Vector2(-1, 1)],
		"layout": [Vector2(1, 1), Vector2(1, 1)],
		"mirror": Vector2(-1, -1),
		"deposits": [[Vector2(-114, 66), 30000], [Vector2(-66, 114), 30000], [Vector2(-62, 14), 12000], [Vector2(-26, -26), 25000]],
		"rocks": [[Vector2(-20, 46), 7.0], [Vector2(-34, 34), 5.0], [Vector2(-8, 58), 4.0], [Vector2(-60, -30), 9.0], [Vector2(-74, -18), 5.0], [Vector2(-46, -44), 5.0], [Vector2(-90, -70), 10.0], [Vector2(-110, -100), 9.0], [Vector2(-12, 12), 4.0], [Vector2(-40, -90), 7.0], [Vector2(-100, -14), 6.0]],
		"islands": [], "bridges": [],
	},
	"bridges": {
		"name": "Twin Bridges",
		"half": 192.0,
		"start": [Vector2(-128, 60), Vector2(128, 60)],
		"exit": [Vector2(128, -130), Vector2(-128, -130)],
		"layout": [Vector2(-1, 1), Vector2(1, 1)],
		"mirror": Vector2(-1, 1),
		"deposits": [[Vector2(-162, 72), 30000], [Vector2(-126, 103), 30000], [Vector2(-24, -92), 25000], [Vector2(-10, -111), 12000]],
		"rocks": [[Vector2(-5, -70), 4.0], [Vector2(-42, -84), 3.0]],
		"islands": [[Vector2(-128, 60), Vector2(48, 56)], [Vector2(128, 60), Vector2(48, 56)], [Vector2(0, -70), Vector2(56, 56)]], # centre, radii
		"bridges": [[Vector2(-97.8, 29.4), Vector2(-33, -36.5)], [Vector2(97.8, 29.4), Vector2(33, -36.5)]],
	},
}
const SEABED := -4.0
const SEA := -0.7
const DECK := 1.8
const BRIDGE_HALF := 12.0
const ARCH := 4.6 ## how far a bridge rises in the middle, so that ships fit under it
const SPAN := 10.0 ## ships pass this far to either side of the middle, between the piers

const APRON := 260.0 ## scenery past the edge of the map, as far as the camera can see
## The start of the ground and sea shaders. seen() is the fog of war, with soft borders.
const FOG_SHADER := """shader_type spatial;
uniform sampler2D fog : filter_linear, repeat_disable;
uniform float half_size;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float seen() {
	if (max(abs(wp.x), abs(wp.z)) > half_size) { return 0.2; }
	vec2 uv = (wp.xz + half_size) / (half_size * 2.0);
	vec2 o = 0.75 / vec2(textureSize(fog, 0));
	return (texture(fog, uv + o).r + texture(fog, uv - o).r
		+ texture(fog, uv + vec2(o.x, -o.y)).r + texture(fog, uv + vec2(-o.x, o.y)).r) * 0.25;
}
"""

static var pictures := {}
static var noise: NoiseTexture2D

var key: String
var def: Dictionary
var grid := AStarGrid2D.new() ## for land units
var sea := AStarGrid2D.new() ## for ships
var half: float
var n: int ## cells per side
var fog_n: int ## fog cells per side
var fog_image: Image
var fog_texture: ImageTexture

func _init(k := "saltpan") -> void:
	key = k
	def = MAPS[key]
	half = def.half
	n = int(half * 2.0 / CELL)
	fog_n = int(half * 2.0 / Team.FOG_CELL)
	fog_image = Image.create(fog_n, fog_n, false, Image.FORMAT_L8)
	fog_texture = ImageTexture.create_from_image(fog_image)

## A list from the map with its mirror image added.
func both(list: String) -> Array:
	var out := []
	for e in def[list]:
		out.append([e[0], e[1]])
		out.append([e[0] * def.mirror, e[1]])
	return out

## Unit vector from a base towards the way out of it.
func front(team: int) -> Vector2:
	return def.exit[team].normalized()

func has_sea() -> bool:
	return not def.islands.is_empty()

## Metres from the middle of the bridge over p, or INF when there is none.
func _from_midspan(p: Vector2) -> float:
	for b in def.bridges:
		var along: Vector2 = b[1] - b[0]
		var q: Vector2 = (p - (b[0] + b[1]) / 2.0).rotated(-along.angle())
		if absf(q.x) <= along.length() / 2.0 and absf(q.y) <= BRIDGE_HALF:
			return q.x
	return INF

func on_bridge(p: Vector2) -> bool:
	return _from_midspan(p) != INF

func _deck(x: float, length: float) -> float:
	return DECK + ARCH * pow(cos(x / length * PI), 2.0)

## Roughly how many metres p is inside the nearest coast; negative at sea.
func _inland(p: Vector2) -> float:
	var best := -INF
	for i in def.islands:
		best = maxf(best, (1.0 - ((p - i[0]) / i[1]).length()) * minf(i[1].x, i[1].y))
	return best

## False on water, which only aircraft can cross.
func is_land(p: Vector2) -> bool:
	return not has_sea() or _inland(p) > 3.0 or on_bridge(p)

## The surface land units stand on, or the water.
func height(p: Vector2) -> float:
	if not has_sea():
		return ground_height(p)
	var x := _from_midspan(p)
	if x != INF:
		return _deck(x, def.bridges[0][0].distance_to(def.bridges[0][1]))
	return maxf(ground_height(p), SEA)

## The terrain itself, which passes under bridges.
func ground_height(p: Vector2) -> float:
	if has_sea():
		return lerpf(SEABED, 1.6 + 0.1 * sin(p.x * 0.09) * cos(p.y * 0.11), smoothstep(-3.0, 6.0, _inland(p)))
	var h := 0.35 * sin(p.x * 0.05) * cos(p.y * 0.06)
	for s in def.start:
		var q: Vector2 = (p - s).abs()
		var d := maxf(q.x, q.y)
		var inward: Vector2 = (p - s) * Vector2(-signf(s.x), -signf(s.y))
		var ramp := (inward.x > 30.0 and q.y < 9.0) or (inward.y > 30.0 and q.x < 9.0)
		var k := 1.0 - (smoothstep(38.0, 56.0, d) if ramp else smoothstep(41.0, 44.0, d))
		h = lerpf(h, 4.0, k)
	return h

func cell_of(p: Vector2) -> Vector2i:
	return Vector2i(((p + Vector2(half, half)) / CELL).floor())

func center(c: Vector2i) -> Vector2:
	return (Vector2(c) + Vector2(0.5, 0.5)) * CELL - Vector2(half, half)

func setup() -> void:
	for g: AStarGrid2D in [grid, sea]:
		g.region = Rect2i(0, 0, n, n)
		g.cell_size = Vector2(CELL, CELL)
		g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		g.update()
	set_blocked(grid.region, false)

func _is_edge(c: Vector2i) -> bool:
	return c.x == 0 or c.y == 0 or c.x == n - 1 or c.y == n - 1

func _land_open(c: Vector2i) -> bool:
	var p := center(c)
	if _is_edge(c) or not is_land(p):
		return false
	var h := height(p)
	for o in [Vector2(CELL, 0), Vector2(0, CELL), Vector2(-CELL, 0), Vector2(0, -CELL)]:
		if absf(height(p + o) - h) > 1.0:
			return false
	for r in both("rocks"):
		if p.distance_to(r[0]) < r[1]:
			return false
	return true

func _sea_open(c: Vector2i) -> bool:
	if not has_sea() or _is_edge(c):
		return false
	var p := center(c)
	var x := _from_midspan(p)
	return _inland(p) < -3.0 and (x == INF or absf(x) < SPAN)

func _nav(afloat: bool) -> AStarGrid2D:
	return sea if afloat else grid

func is_free(p: Vector2, afloat := false) -> bool:
	var c := cell_of(p)
	return grid.is_in_boundsv(c) and not _nav(afloat).is_point_solid(c)

func nearest_free(p: Vector2, from: Vector2, afloat := false) -> Vector2:
	var nav := _nav(afloat)
	var c := cell_of(p).clamp(Vector2i.ONE, Vector2i(n - 2, n - 2))
	if not nav.is_point_solid(c):
		return p.clamp(Vector2(-half + 2, -half + 2), Vector2(half - 2, half - 2))
	for r in range(1, n):
		var best := Vector2.INF
		for x in range(-r, r + 1):
			for y in range(-r, r + 1):
				if maxi(absi(x), absi(y)) != r:
					continue
				var k := c + Vector2i(x, y)
				if nav.is_in_boundsv(k) and not nav.is_point_solid(k):
					var q := center(k)
					if best == Vector2.INF or q.distance_squared_to(from) < best.distance_squared_to(from):
						best = q
		if best != Vector2.INF:
			return best
	return from

func clear_line(from: Vector2, to: Vector2, afloat := false) -> bool:
	var n := int(from.distance_to(to)) + 1
	var side := (to - from).normalized().orthogonal() * 1.4
	for i in n + 1:
		var p := from.lerp(to, float(i) / n)
		if not is_free(p + side, afloat) or not is_free(p - side, afloat):
			return false
	return true

func find_path(from: Vector2, to: Vector2, afloat := false) -> PackedVector2Array:
	if from.distance_to(to) < 45.0 and clear_line(from, to, afloat):
		return PackedVector2Array([to])
	var goal := nearest_free(to, from, afloat)
	var start := nearest_free(from, from, afloat)
	var out := PackedVector2Array()
	for c in _nav(afloat).get_id_path(cell_of(start), cell_of(goal), true):
		out.append(center(c))
	if out.size() > 1:
		out.remove_at(0)
	if out.size() > 0 and cell_of(out[-1]) == cell_of(goal):
		out[-1] = goal
	return out

## Unblocking restores what the terrain allows.
func set_blocked(r: Rect2i, on: bool) -> void:
	for x in range(r.position.x, r.end.x):
		for y in range(r.position.y, r.end.y):
			var c := Vector2i(x, y)
			grid.set_point_solid(c, on or not _land_open(c))
			sea.set_point_solid(c, on or not _sea_open(c))

static func _noise() -> NoiseTexture2D:
	if noise == null:
		noise = NoiseTexture2D.new()
		noise.seamless = true
		noise.noise = FastNoiseLite.new()
		noise.noise.frequency = 0.02
	return noise

## Ground and rocks are darkened by the player's fog of war.
func _ground_material(tint: Color, grass := false) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = FOG_SHADER + """
uniform vec3 tint : source_color;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform bool grass;
void fragment() {
	float f = seen();
	vec3 c = pow(COLOR.rgb, vec3(2.2)) * tint;
	if (grass) { // sand with faint patches of dry grass, calm enough for units to stand out
		float patches = texture(noise, wp.xz * 0.006).r * 0.6 + texture(noise, wp.zx * 0.023).r * 0.4;
		float tufts = texture(noise, wp.xz * 0.07).r * 0.5 + texture(noise, wp.zx * 0.19 + wp.xz * 0.06).r * 0.5;
		c *= mix(vec3(0.86, 0.85, 0.8), vec3(1.08, 1.06, 1.04), smoothstep(0.3, 0.65, patches));
		c *= mix(vec3(0.93, 0.93, 0.9), vec3(1.03), smoothstep(0.2, 0.6, tufts));
	}
	ALBEDO = c * f;
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
}"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("tint", tint)
	mat.set_shader_parameter("grass", grass)
	mat.set_shader_parameter("noise", _noise())
	mat.set_shader_parameter("fog", fog_texture)
	mat.set_shader_parameter("half_size", half)
	return mat

## Top view of the land, sea, bridges and rocks, for the minimap and the menu.
static func picture(key: String) -> ImageTexture:
	if not pictures.has(key):
		var map := GameMap.new(key)
		map.setup()
		var img := Image.create(map.n, map.n, false, Image.FORMAT_RGB8)
		for x in map.n:
			for y in map.n:
				var c := Vector2i(x, y)
				var p := map.center(c)
				var tint := Color("b0976f").darkened(clampf(map.height(p) / 9.0, 0, 0.5))
				if map.on_bridge(p):
					tint = Color("c9ccd0")
				elif not map.is_land(p):
					tint = Color("28415f")
				elif map.grid.is_point_solid(c):
					tint = Color("54483c")
				img.set_pixel(x, y, tint)
		map.free()
		pictures[key] = ImageTexture.create_from_image(img)
	return pictures[key]

func _box(parent: Node3D, size: Vector3, at: Vector3, tint: Color, tilt := 0.0) -> void:
	var m := MeshInstance3D.new()
	m.mesh = BoxMesh.new()
	m.mesh.size = size
	m.position = at
	m.rotation.z = tilt
	m.material_override = _ground_material(tint)
	parent.add_child(m)

func _build_bridge(from: Vector2, to: Vector2) -> void:
	var b := Node3D.new()
	var mid := (from + to) / 2.0
	var length := from.distance_to(to)
	b.position = Vector3(mid.x, 0, mid.y)
	b.rotation.y = -(to - from).angle() # local x runs along the bridge
	add_child(b)
	var step := length / 20.0
	for i in 20:
		var x := -length / 2.0 + (i + 0.5) * step
		var a := _deck(x - step / 2.0, length)
		var z := _deck(x + step / 2.0, length)
		var y := (a + z) / 2.0
		var tilt := atan2(z - a, step)
		var l := Vector2(step, z - a).length() + 0.05
		_box(b, Vector3(l, 0.7, BRIDGE_HALF * 2.0), Vector3(x, y - 0.35, 0), Color("6b6d70"), tilt)
		for side in [-1.0, 1.0]:
			_box(b, Vector3(l, 0.9, 0.5), Vector3(x, y + 0.45, side * (BRIDGE_HALF - 0.25)), Color("a9acb0"), tilt)
		if i % 2 == 0:
			_box(b, Vector3(l, 0.04, 0.35), Vector3(x, y + 0.03, 0), Color("d8d2b0"), tilt)
	var x := SPAN + 3.5
	while x < length / 2.0 - 6.0:
		var top := _deck(x, length) - 0.6
		for side in [-x, x]:
			_box(b, Vector3(2.0, top - SEABED, BRIDGE_HALF * 1.8), Vector3(side, (top + SEABED) / 2.0, 0), Color("8b8d90"))
		x += 16.0

func _build_sea() -> void:
	var sh := Shader.new()
	sh.code = FOG_SHADER + """
void fragment() {
	float f = seen();
	float w = sin(wp.x * 0.35 + TIME * 0.8 + sin(wp.z * 0.21)) * sin(wp.z * 0.45 - TIME * 0.6 + sin(wp.x * 0.17));
	ALBEDO = mix(vec3(0.018, 0.06, 0.13), vec3(0.035, 0.11, 0.2), w * 0.5 + 0.5) * f;
	ROUGHNESS = 0.6;
	SPECULAR = 0.2 * f;
}"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("fog", fog_texture)
	mat.set_shader_parameter("half_size", half)
	var m := MeshInstance3D.new()
	m.mesh = PlaneMesh.new()
	m.mesh.size = Vector2.ONE * (half + APRON) * 2.0
	m.position.y = SEA
	m.material_override = mat
	add_child(m)

func build_visuals() -> void:
	if has_sea():
		_build_sea()
	for b in def.bridges:
		_build_bridge(b[0], b[1])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for x in n:
		for y in n:
			var a := Vector2(x, y) * CELL - Vector2(half, half)
			for o in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
				var p: Vector2 = a + o * CELL
				var h := ground_height(p)
				var c := Color("b49a72").lerp(Color("9f8862"), clampf(h / 5.0, 0.0, 1.0))
				c = c.darkened(0.08 * absf(sin(p.x * 1.7) * cos(p.y * 1.3)))
				if not has_sea() and absf(p.x + p.y) < 5.0 and absf(p.x) < 60.0:
					c = Color("55534f")
				st.set_color(c)
				st.add_vertex(Vector3(p.x, h, p.y))
	st.generate_normals()
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	m.material_override = _ground_material(Color.WHITE, true)
	add_child(m)
	if not has_sea():
		var apron := MeshInstance3D.new()
		apron.mesh = PlaneMesh.new()
		apron.mesh.size = Vector2.ONE * (half + APRON) * 2.0
		apron.position.y = -0.4 # just under the lowest ground
		apron.material_override = _ground_material(Color("b49a72"), true)
		add_child(apron)
	for r in both("rocks"):
		var rock := MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radius = r[1]
		s.height = r[1] * 1.5
		s.radial_segments = 9
		s.rings = 4
		rock.mesh = s
		rock.position = Vector3(r[0].x, height(r[0]), r[0].y)
		rock.rotation.y = r[0].x
		rock.material_override = _ground_material(Color("7a6652"))
		add_child(rock)
