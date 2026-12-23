class_name GameMap extends Node3D
## Terrain, blocked cells and path finding. Everything is point-symmetric.

const N := 128
const CELL := 2.0
const HALF := 128.0
const START := [Vector2(-88, 88), Vector2(88, -88)]
const DEPOSITS := [[Vector2(-114, 66), 30000], [Vector2(-66, 114), 30000], [Vector2(-62, 14), 12000], [Vector2(-26, -26), 25000]]
const ROCKS := [[Vector2(-20, 46), 7.0], [Vector2(-34, 34), 5.0], [Vector2(-8, 58), 4.0], [Vector2(-60, -30), 9.0], [Vector2(-74, -18), 5.0], [Vector2(-46, -44), 5.0], [Vector2(-90, -70), 10.0], [Vector2(-110, -100), 9.0], [Vector2(-12, 12), 4.0], [Vector2(-40, -90), 7.0], [Vector2(-100, -14), 6.0]]

var grid := AStarGrid2D.new()
var fog_image := Image.create(Team.FOG, Team.FOG, false, Image.FORMAT_L8)
var fog_texture := ImageTexture.create_from_image(fog_image)

static func both(list: Array) -> Array:
	var out := []
	for e in list:
		out.append([e[0], e[1]])
		out.append([-e[0], e[1]])
	return out

static func height(p: Vector2) -> float:
	var h := 0.35 * sin(p.x * 0.05) * cos(p.y * 0.06)
	for s in START:
		var q: Vector2 = (p - s).abs()
		var d := maxf(q.x, q.y)
		var inward: Vector2 = (p - s) * Vector2(-signf(s.x), -signf(s.y))
		var ramp := (inward.x > 30.0 and q.y < 9.0) or (inward.y > 30.0 and q.x < 9.0)
		var k := 1.0 - (smoothstep(38.0, 56.0, d) if ramp else smoothstep(41.0, 44.0, d))
		h = lerpf(h, 4.0, k)
	return h

static func cell_of(p: Vector2) -> Vector2i:
	return Vector2i(((p + Vector2(HALF, HALF)) / CELL).floor())

static func center(c: Vector2i) -> Vector2:
	return (Vector2(c) + Vector2(0.5, 0.5)) * CELL - Vector2(HALF, HALF)

func setup() -> void:
	grid.region = Rect2i(0, 0, N, N)
	grid.cell_size = Vector2(CELL, CELL)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	var rocks := both(ROCKS)
	for x in N:
		for y in N:
			var p := center(Vector2i(x, y))
			var bad := x == 0 or y == 0 or x == N - 1 or y == N - 1
			var h := height(p)
			for o in [Vector2(CELL, 0), Vector2(0, CELL), Vector2(-CELL, 0), Vector2(0, -CELL)]:
				if absf(height(p + o) - h) > 1.0:
					bad = true
			for r in rocks:
				if p.distance_to(r[0]) < r[1]:
					bad = true
			if bad:
				grid.set_point_solid(Vector2i(x, y))

func is_free(p: Vector2) -> bool:
	var c := cell_of(p)
	return grid.is_in_boundsv(c) and not grid.is_point_solid(c)

func nearest_free(p: Vector2, from: Vector2) -> Vector2:
	var c := cell_of(p).clamp(Vector2i.ONE, Vector2i(N - 2, N - 2))
	if not grid.is_point_solid(c):
		return p.clamp(Vector2(-HALF + 2, -HALF + 2), Vector2(HALF - 2, HALF - 2))
	for r in range(1, 16):
		var best := Vector2.INF
		for x in range(-r, r + 1):
			for y in range(-r, r + 1):
				if maxi(absi(x), absi(y)) != r:
					continue
				var k := c + Vector2i(x, y)
				if grid.is_in_boundsv(k) and not grid.is_point_solid(k):
					var q := center(k)
					if best == Vector2.INF or q.distance_squared_to(from) < best.distance_squared_to(from):
						best = q
		if best != Vector2.INF:
			return best
	return from

func clear_line(from: Vector2, to: Vector2) -> bool:
	var n := int(from.distance_to(to)) + 1
	var side := (to - from).normalized().orthogonal() * 1.4
	for i in n + 1:
		var p := from.lerp(to, float(i) / n)
		if not is_free(p + side) or not is_free(p - side):
			return false
	return true

func find_path(from: Vector2, to: Vector2) -> PackedVector2Array:
	if from.distance_to(to) < 45.0 and clear_line(from, to):
		return PackedVector2Array([to])
	var goal := nearest_free(to, from)
	var start := nearest_free(from, from)
	var out := PackedVector2Array()
	for c in grid.get_id_path(cell_of(start), cell_of(goal), true):
		out.append(center(c))
	if out.size() > 1:
		out.remove_at(0)
	if out.size() > 0 and cell_of(out[-1]) == cell_of(goal):
		out[-1] = goal
	return out

func set_blocked(r: Rect2i, on: bool) -> void:
	grid.fill_solid_region(r, on)

## Ground and rocks are darkened by the player's fog of war.
func _ground_material(tint: Color) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """shader_type spatial;
uniform sampler2D fog : filter_linear, repeat_disable;
uniform vec3 tint : source_color;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float f = texture(fog, (wp.xz + 128.0) / 256.0).r;
	ALBEDO = pow(COLOR.rgb, vec3(2.2)) * tint * f;
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
}"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("tint", tint)
	mat.set_shader_parameter("fog", fog_texture)
	return mat

func build_visuals() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for x in N:
		for y in N:
			var a := Vector2(x, y) * CELL - Vector2(HALF, HALF)
			for o in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
				var p: Vector2 = a + o * CELL
				var h := height(p)
				var c := Color("b9a583").lerp(Color("8c7a5c"), clampf(h / 5.0, 0.0, 1.0))
				c = c.darkened(0.08 * absf(sin(p.x * 1.7) * cos(p.y * 1.3)))
				if absf(p.x + p.y) < 5.0 and absf(p.x) < 60.0:
					c = Color("55534f")
				st.set_color(c)
				st.add_vertex(Vector3(p.x, h, p.y))
	st.generate_normals()
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	m.material_override = _ground_material(Color.WHITE)
	add_child(m)
	for r in both(ROCKS):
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
