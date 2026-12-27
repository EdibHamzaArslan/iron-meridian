"""Builds every game model. Usage: blender -b --factory-startup -P tools/build_models.py -- OUT_DIR [units|buildings|all] [NAME...]
Coordinates below are Godot's: x right, y up, z forward. Separate named parts are moved by the game."""
import bpy, bmesh, sys, math, os
from mathutils import Matrix, Vector

COL = {"Team": (0.18, 0.7, 0.66), "steel": (0.40, 0.44, 0.46), "pale": (0.66, 0.68, 0.66), "olive": (0.40, 0.41, 0.29), "sand": (0.60, 0.53, 0.38),
       "dark": (0.075, 0.08, 0.09), "rubber": (0.045, 0.045, 0.05), "glass": (0.08, 0.2, 0.28), "skin": (0.62, 0.43, 0.32), "concrete": (0.52, 0.49, 0.43),
       "slab": (0.30, 0.30, 0.29), "rust": (0.50, 0.24, 0.12), "yellow": (0.80, 0.58, 0.12), "ore": (0.25, 0.42, 0.78), "lamp": (1.0, 0.8, 0.45)}
def lin(c): return tuple(x ** 2.2 for x in c) + (1.0,)

class Model:
    def __init__(s, name):
        s.name, s.parts, s.cur = name, {}, None
        s.part("Body")
    def part(s, name, pivot=(0, 0, 0), parent=None):
        s.parts[name] = [bmesh.new(), [], pivot, parent]; s.cur = name; return s
    def _add(s, bm, mat, pos, rot, bevel):
        if bevel: bmesh.ops.bevel(bm, geom=bm.edges[:], offset=bevel, segments=1, affect='EDGES', clamp_overlap=True)
        r = [math.radians(a) for a in rot]
        m = Matrix.Translation((pos[0], -pos[2], pos[1])) @ Matrix.Rotation(r[1], 4, 'Z') @ Matrix.Rotation(-r[2], 4, 'Y') @ Matrix.Rotation(r[0], 4, 'X')
        bm.transform(m)
        dst, mats = s.parts[s.cur][:2]
        if mat not in mats: mats.append(mat)
        for f in bm.faces: f.material_index = mats.index(mat)
        me = bpy.data.meshes.new("t"); bm.to_mesh(me); dst.from_mesh(me); bpy.data.meshes.remove(me); bm.free()
    def box(s, mat, size, pos, rot=(0, 0, 0), bevel=0.05, top=(1, 1), shift=0.0):
        """top scales the upper face in x and z, shift slides it forward."""
        bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1.0)
        for v in bm.verts:
            up = v.co.z > 0
            v.co = Vector((v.co.x * size[0] * (top[0] if up else 1), v.co.y * size[2] * (top[1] if up else 1) - (shift if up else 0), v.co.z * size[1]))
        s._add(bm, mat, pos, rot, min(bevel, min(size) * 0.3)); return s
    def cyl(s, mat, r, length, pos, axis='y', r2=None, n=12, rot=(0, 0, 0), bevel=0.0):
        bm = bmesh.new(); bmesh.ops.create_cone(bm, cap_ends=True, segments=n, radius1=r, radius2=r if r2 is None else r2, depth=length)
        if axis == 'z': bm.transform(Matrix.Rotation(math.pi / 2, 4, 'X'))
        if axis == 'x': bm.transform(Matrix.Rotation(math.pi / 2, 4, 'Y'))
        s._add(bm, mat, pos, rot, bevel); return s
    def plate(s, mat, pts, thick, pos, rot=(0, 0, 0), bevel=0.02):
        """Flat outline of (x, z) points, for wings."""
        bm = bmesh.new()
        lo = [bm.verts.new((x, -z, -thick / 2)) for x, z in pts]; hi = [bm.verts.new((x, -z, thick / 2)) for x, z in pts]
        bm.faces.new(lo); bm.faces.new(hi)
        for i in range(len(pts)):
            j = (i + 1) % len(pts); bm.faces.new((lo[i], lo[j], hi[j], hi[i]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        s._add(bm, mat, pos, rot, bevel); return s
    def both(s, f):
        for k in (-1, 1): f(k)
        return s
    def save(s, out):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        mats, objs = {}, {}
        for name, (bm, used, pivot, parent) in s.parts.items():
            me = bpy.data.meshes.new(name); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(me); bm.free()
            for u in used:
                if u not in mats:
                    m = bpy.data.materials.new(u); m.use_nodes = True; b = m.node_tree.nodes["Principled BSDF"]
                    b.inputs["Base Color"].default_value = lin(COL[u]); b.inputs["Roughness"].default_value = 0.25 if u == "glass" else 0.75
                    b.inputs["Metallic"].default_value = 0.3 if u in ("dark", "steel") else 0.0
                    if u == "lamp": b.inputs["Emission Color"].default_value = lin(COL[u]); b.inputs["Emission Strength"].default_value = 2.0
                    mats[u] = m
                me.materials.append(mats[u])
            o = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(o); objs[name] = o
            o.location = (pivot[0], -pivot[2], pivot[1])
            if parent: o.parent = objs[parent]
        bpy.ops.export_scene.gltf(filepath=os.path.join(out, s.name + ".glb"), export_format='GLB', export_yup=True)
        print("MODEL", s.name)

# --- shared pieces ---
def wheels(m, xs, zs, r, w=0.4):
    for x in xs:
        for z in zs:
            m.cyl("rubber", r, w, (x, r, z), 'x', bevel=0.05); m.cyl("steel", r * 0.5, w + 0.06, (x, r, z), 'x', n=8)
def track(m, x, length, h, w, z=0.0, n=5):
    m.box("rubber", (w, h, length), (x, h / 2, z), bevel=h * 0.3)
    for i in range(n):
        m.cyl("dark", h * 0.32, w + 0.08, (x, h * 0.42, z - length / 2 + length * (i + 0.7) / (n + 0.4)), 'x', n=8)
def soldier(m, cloth, helmet):
    for k, n in ((-1, "LegL"), (1, "LegR")):
        m.part(n, (0.14 * k, 0.85, 0)); m.box(cloth, (0.21, 0.78, 0.25), (0, -0.38, 0)); m.box("dark", (0.22, 0.16, 0.36), (0, -0.77, 0.05))
    m.part("Torso", (0, 0.85, 0))
    m.box(cloth, (0.52, 0.6, 0.32), (0, 0.32, 0), top=(1.1, 1)); m.box("Team", (0.56, 0.2, 0.36), (0, 0.5, 0))
    m.box("dark", (0.5, 0.1, 0.34), (0, 0.04, 0)); m.cyl("skin", 0.13, 0.26, (0, 0.76, 0), n=8)
    m.cyl(helmet, 0.2, 0.2, (0, 0.91, 0), r2=0.12, n=9)
    m.box(cloth, (0.16, 0.17, 0.5), (0.3, 0.42, 0.18), rot=(15, -18, 0)); m.box(cloth, (0.16, 0.17, 0.5), (-0.28, 0.4, 0.2), rot=(15, 32, 0))

# --- units ---
def vanguard(m):
    soldier(m, "steel", "pale"); m.box("glass", (0.28, 0.08, 0.1), (0, 0.84, 0.14)); m.box("dark", (0.07, 0.13, 0.85), (0.12, 0.45, 0.5))
    m.box("steel", (0.36, 0.42, 0.18), (0, 0.38, -0.24)); m.cyl("dark", 0.015, 0.6, (-0.14, 0.85, -0.26), n=5)
def pike(m):
    soldier(m, "steel", "pale"); m.box("pale", (0.24, 0.26, 1.2), (0.3, 0.72, 0.15)); m.box("dark", (0.2, 0.2, 0.05), (0.3, 0.72, 0.77)); m.box("glass", (0.12, 0.14, 0.2), (0.1, 0.78, 0.3))
def rampart(m):
    soldier(m, "olive", "olive"); m.cyl("olive", 0.26, 0.05, (0, 0.83, 0), n=10); m.box("dark", (0.07, 0.12, 0.75), (0.12, 0.45, 0.5)); m.box("dark", (0.06, 0.25, 0.1), (0.12, 0.32, 0.5), rot=(-15, 0, 0))
    m.cyl("sand", 0.12, 0.5, (0, 0.6, -0.24), 'x', n=8)
def breaker(m):
    soldier(m, "olive", "olive"); m.cyl("olive", 0.11, 1.3, (0.3, 0.72, 0.1), 'z', n=8); m.cyl("rust", 0.17, 0.4, (0.3, 0.72, 0.9), 'z', r2=0.02, n=8); m.cyl("dark", 0.17, 0.2, (0.3, 0.72, -0.6), 'z', r2=0.11, n=8)
    m.box("sand", (0.4, 0.5, 0.22), (-0.05, 0.36, -0.27))
def coyote(m):
    wheels(m, (-0.95, 0.95), (-1.05, 1.1), 0.46); m.box("steel", (1.7, 0.45, 3.2), (0, 0.72, 0), top=(0.92, 0.94)); m.box("pale", (1.5, 0.35, 1.0), (0, 1.0, 1.0), top=(0.9, 0.5), shift=-0.2)
    m.box("glass", (1.45, 0.45, 1.3), (0, 1.15, 0.0), top=(0.8, 0.7)); m.box("Team", (1.56, 0.12, 0.5), (0, 1.0, -1.1)); m.box("dark", (1.7, 0.18, 0.16), (0, 0.6, 1.66))
    m.both(lambda k: m.cyl("lamp", 0.09, 0.06, (0.6 * k, 0.8, 1.6), 'z', n=8))
    m.part("Turret", (0, 1.42, -0.25)); m.cyl("dark", 0.36, 0.14, (0, 0, 0)); m.box("steel", (0.5, 0.32, 0.6), (0, 0.22, 0)); m.cyl("dark", 0.055, 1.2, (0, 0.25, 0.8), 'z', n=6)
def bison(m):
    m.both(lambda k: track(m, 1.15 * k, 4.3, 0.85, 0.55, n=6)); m.box("steel", (2.0, 0.6, 4.2), (0, 0.85, 0), top=(1.0, 0.8), shift=-0.15)
    m.both(lambda k: m.box("pale", (0.62, 0.3, 3.9), (1.17 * k, 0.95, 0), top=(0.8, 0.95))); m.box("Team", (2.0, 0.08, 0.7), (0, 1.17, -1.35)); m.box("dark", (1.3, 0.1, 0.6), (0, 1.17, -0.75))
    m.part("Turret", (0, 1.2, -0.15)); m.box("steel", (1.9, 0.6, 2.1), (0, 0.32, 0), top=(0.62, 0.7), shift=-0.15, bevel=0.08); m.box("Team", (0.3, 0.05, 1.0), (-0.42, 0.64, -0.2)); m.cyl("dark", 0.24, 0.16, (0.35, 0.68, -0.15), n=8)
    m.box("dark", (0.5, 0.36, 0.4), (0, 0.32, 1.1)); m.cyl("steel", 0.105, 2.3, (0, 0.34, 2.2), 'z', n=8)
    m.part("Up_long_barrel", (0, 0, 0), "Turret"); m.cyl("pale", 0.17, 0.5, (0, 0.34, 2.5), 'z', n=8); m.cyl("steel", 0.1, 1.1, (0, 0.34, 3.8), 'z', n=8); m.box("dark", (0.34, 0.22, 0.3), (0, 0.34, 4.35))
def skylance(m):
    wheels(m, (-1.05, 1.05), (-1.4, -0.3, 1.3), 0.5); m.box("steel", (1.7, 0.4, 4.0), (0, 0.8, 0)); m.box("pale", (1.8, 1.0, 1.1), (0, 1.3, 1.45), top=(0.9, 0.7), shift=-0.12); m.box("glass", (1.6, 0.4, 0.1), (0, 1.5, 1.88), rot=(-18, 0, 0)); m.box("Team", (1.84, 0.12, 1.12), (0, 1.0, 1.45))
    m.part("Turret", (0, 1.05, -0.75)); m.cyl("dark", 0.6, 0.25, (0, 0.1, 0)); m.box("steel", (0.4, 0.7, 0.5), (0, 0.5, 0))
    for x in (-0.52, 0.52):
        for y in (0.75, 1.2): m.box("pale", (0.42, 0.38, 1.9), (x, y, 0.1), rot=(-28, 0, 0)); m.box("dark", (0.3, 0.26, 0.06), (x, y + 0.45, 0.94), rot=(-28, 0, 0))
def heron(m):
    m.cyl("pale", 0.2, 2.0, (0, 0, 0), 'z', r2=0.12, n=8); m.cyl("pale", 0.26, 0.5, (0, 0.05, 0.9), 'z', r2=0.14, n=8); m.plate("steel", [(-2.3, -0.1), (-2.3, 0.1), (0, 0.4), (2.3, 0.1), (2.3, -0.1), (0, -0.15)], 0.06, (0, 0.12, 0))
    m.both(lambda k: m.plate("Team", [(0, -0.2), (0, 0.25), (0.7, 0), (0.7, -0.2)], 0.05, (0, 0.05, -0.9), rot=(0, 0, 35) if k > 0 else (0, 180, 35))); m.cyl("glass", 0.13, 0.18, (0, -0.2, 0.7), n=8)
    m.both(lambda k: m.plate("Team", [(1.9 * k, -0.1), (1.9 * k, 0.13), (2.32 * k, 0.12), (2.32 * k, -0.1)], 0.08, (0, 0.12, 0)))
def dragonfly(m):
    m.box("steel", (0.85, 0.85, 3.2), (0, 0, 0), top=(0.7, 0.85), bevel=0.15); m.box("glass", (0.72, 0.55, 0.9), (0, 0.12, 1.5), top=(0.7, 0.4), shift=-0.2, bevel=0.1); m.box("Team", (0.9, 0.16, 1.3), (0, 0.1, -0.5))
    m.both(lambda k: m.box("steel", (1.0, 0.1, 0.55), (0.85 * k, -0.1, 0.1))); m.both(lambda k: m.cyl("dark", 0.17, 1.0, (1.2 * k, -0.25, 0.15), 'z', n=8))
    m.box("pale", (0.3, 0.6, 0.5), (0, 0.6, -1.4)); m.box("pale", (0.3, 0.35, 0.5), (0, 0.5, 0.85)); m.both(lambda k: m.box("steel", (0.8, 0.07, 0.4), (0.5 * k, 0.3, -1.6)))
    for n, y, z in (("Rotor", 0.72, 0.85), ("Rotor2", 0.98, -1.4)):
        m.part(n, (0, y, z)); m.cyl("dark", 0.1, 0.14, (0, 0, 0), n=8)
        for a in (0, 60, 120): m.box("dark", (2.7, 0.03, 0.15), (0, 0.05, 0), rot=(0, a, 0), bevel=0)
    m.part("Up_missile_racks"); m.both(lambda k: [m.box("pale", (0.5, 0.35, 1.2), (1.62 * k, -0.2, 0.15)), m.box("dark", (0.4, 0.25, 0.04), (1.62 * k, -0.2, 0.77))])
def jet_body(m, c, y=0.75):
    m.cyl(c, 0.42, 2.8, (0, y, -0.3), 'z', r2=0.36, n=8); m.cyl(c, 0.36, 1.4, (0, y, 1.8), 'z', r2=0.04, n=8); m.box("glass", (0.36, 0.3, 1.0), (0, y + 0.32, 0.95), top=(0.6, 0.6), bevel=0.08)
    m.both(lambda k: m.cyl("dark", 0.07, 0.6, (0.7 * k, 0.32, -0.6), n=6)); m.cyl("dark", 0.07, 0.6, (0, 0.32, 1.3), n=6)
def shrike(m):
    jet_body(m, "steel"); m.both(lambda k: m.plate("pale", [(0.2 * k, -1.5), (0.2 * k, 0.0), (2.4 * k, 0.75), (2.4 * k, 0.35)], 0.09, (0, 0.72, 0)))
    m.both(lambda k: m.plate("Team", [(1.9 * k, 0.05), (1.9 * k, 0.62), (2.44 * k, 0.8), (2.44 * k, 0.35)], 0.12, (0, 0.72, 0))); m.both(lambda k: m.box("Team", (0.08, 0.9, 0.8), (0.5 * k, 1.2, -1.4), rot=(0, 0, -18 * k), top=(1, 0.5), shift=-0.2))
    m.both(lambda k: m.cyl("dark", 0.24, 0.5, (0.27 * k, 0.75, -1.8), 'z', n=8)); m.both(lambda k: m.box("steel", (0.4, 0.45, 1.5), (0.5 * k, 0.65, 0.1)))
def swift(m):
    jet_body(m, "sand"); m.plate("sand", [(-2.0, -1.5), (-2.0, -1.2), (-0.3, 0.9), (0.3, 0.9), (2.0, -1.2), (2.0, -1.5)], 0.09, (0, 0.68, 0)); m.both(lambda k: m.plate("olive", [(0.25 * k, 0), (0.25 * k, 0.5), (0.95 * k, 0.1), (0.95 * k, -0.05)], 0.06, (0, 0.85, 1.1)))
    m.box("Team", (0.09, 1.1, 1.1), (0, 1.5, -1.2), top=(1, 0.45), shift=-0.3); m.both(lambda k: m.plate("Team", [(1.4 * k, -1.52), (1.4 * k, -0.5), (2.04 * k, -1.2), (2.04 * k, -1.52)], 0.12, (0, 0.68, 0))); m.cyl("dark", 0.34, 0.5, (0, 0.75, -1.85), 'z', n=8)
def crane(m):
    m.box("olive", (1.3, 1.1, 2.6), (0, 0, 0.1), top=(0.75, 0.85), bevel=0.15); m.box("glass", (1.0, 0.5, 0.5), (0, 0.18, 1.35), top=(0.7, 0.4), shift=-0.15); m.box("olive", (0.4, 0.4, 2.0), (0, 0.25, -2.0), top=(0.6, 1)); m.box("Team", (0.12, 1.0, 0.6), (0, 0.6, -2.9), top=(1, 0.6)); m.box("Team", (1.34, 0.18, 1.0), (0, 0.0, -0.4))
    m.both(lambda k: m.box("sand", (1.1, 0.14, 0.7), (1.0 * k, -0.15, 0))); m.both(lambda k: m.cyl("dark", 0.28, 0.9, (1.4 * k, -0.35, 0.1), 'z', n=6)); m.cyl("dark", 0.14, 0.6, (0, 0.8, 0), n=8)
    for n, y in (("Rotor", 0.8), ("Rotor2", 1.05)):
        m.part(n, (0, y, 0))
        for a in (0, 60, 120): m.box("dark", (4.6, 0.03, 0.18), (0, 0, 0), rot=(0, a, 0), bevel=0)
def ox(m):
    m.both(lambda k: track(m, 1.0 * k, 3.7, 0.8, 0.5, n=5)); m.box("olive", (1.8, 0.6, 3.6), (0, 0.8, 0), top=(1.0, 0.75)); m.box("Team", (1.8, 0.08, 0.5), (0, 1.12, -1.0)); m.both(lambda k: m.cyl("sand", 0.2, 0.9, (0.45 * k, 1.05, -1.75), 'x', n=8))
    m.part("Turret", (0, 1.1, 0.15)); m.cyl("olive", 0.85, 0.6, (0, 0.3, 0), r2=0.5, n=8, bevel=0.05); m.cyl("Team", 0.3, 0.14, (-0.18, 0.64, -0.1), n=8); m.cyl("dark", 0.1, 1.9, (0, 0.3, 1.5), 'z', n=8); m.cyl("olive", 0.17, 0.4, (0, 0.3, 1.6), 'z', n=8)
    m.part("Up_add_plates"); m.both(lambda k: [m.box("rust", (0.14, 0.6, 1.05), (1.33 * k, 0.72, z), bevel=0.03) for z in (-1.15, 0, 1.15)]); m.box("rust", (1.7, 0.14, 0.9), (0, 1.05, 1.5), rot=(28, 0, 0))
def cicada(m):
    m.both(lambda k: track(m, 1.0 * k, 3.5, 0.7, 0.45, n=5)); m.box("olive", (1.8, 0.7, 3.4), (0, 0.8, 0), top=(0.85, 0.8)); m.box("Team", (1.62, 0.08, 0.6), (0, 1.17, 1.0))
    m.part("Turret", (0, 1.15, -0.2)); m.box("sand", (1.0, 0.7, 1.3), (0, 0.4, 0), top=(0.75, 0.75)); m.both(lambda k: [m.cyl("dark", 0.22, 0.7, (0.7 * k, 0.45, 0.1), 'z', n=8)] + [m.cyl("dark", 0.05, 1.5, (0.7 * k + dx, 0.45 + dy, 1.1), 'z', n=5) for dx, dy in ((-.09, 0), (.09, 0), (0, .1))])
    m.cyl("dark", 0.05, 0.5, (0, 0.95, -0.5), n=6); m.cyl("Team", 0.5, 0.1, (0, 1.25, -0.42), 'z', r2=0.3, n=10, rot=(-15, 0, 0))
def monsoon(m):
    wheels(m, (-1.05, 1.05), (-1.6, -0.7, 0.8, 1.7), 0.46); m.box("olive", (1.7, 0.35, 4.6), (0, 0.8, 0)); m.box("olive", (1.8, 0.95, 1.0), (0, 1.35, 1.75), top=(0.95, 0.85)); m.box("glass", (1.5, 0.35, 0.08), (0, 1.55, 2.24)); m.box("Team", (1.84, 0.12, 1.02), (0, 1.05, 1.75))
    m.part("Turret", (0, 1.0, -0.9)); m.cyl("dark", 0.65, 0.25, (0, 0.08, 0)); m.box("sand", (1.75, 0.9, 2.3), (0, 0.85, 0), rot=(-24, 0, 0), bevel=0.06)
    for i in range(5):
        for j in range(2): m.cyl("rust", 0.13, 0.12, (-0.68 + 0.34 * i, 1.13 + 0.38 * j, 1.09 - 0.17 * j), 'z', n=7, rot=(-24, 0, 0))
    m.part("Up_incendiary", (0, 0, 0), "Turret"); m.both(lambda k: m.cyl("yellow", 0.22, 1.5, (1.05 * k, 0.8, 0), 'z', n=8, rot=(-24, 0, 0)))
def basalt(m):
    for z in (-1.75, 1.75): m.both(lambda k: track(m, 1.75 * k, 2.6, 1.15, 0.85, z, n=3))
    m.box("sand", (3.0, 0.95, 5.4), (0, 1.35, 0), top=(0.85, 0.85), bevel=0.1); m.both(lambda k: m.box("olive", (0.95, 0.2, 2.5), (1.75 * k, 1.28, 1.75))); m.both(lambda k: m.box("olive", (0.95, 0.2, 2.5), (1.75 * k, 1.28, -1.75))); m.box("Team", (2.5, 0.1, 0.8), (0, 1.85, -1.8))
    m.part("Turret", (0, 1.8, -0.1)); m.cyl("sand", 1.45, 1.0, (0, 0.5, 0), r2=1.0, n=6, bevel=0.08); m.box("olive", (0.9, 0.7, 0.8), (0, 0.5, 1.2)); m.cyl("dark", 0.24, 3.0, (0, 0.52, 2.9), 'z', n=8); m.cyl("olive", 0.34, 0.6, (0, 0.52, 4.2), 'z', n=8)
    m.cyl("Team", 0.5, 0.18, (0.3, 1.08, -0.2), n=8); m.both(lambda k: m.box("rust", (0.5, 0.6, 1.3), (1.5 * k, 0.55, -0.2)))
def hull(m, c, length, w, h):
    """Pointed hull with its waterline at y = 0."""
    def shape(k): return [(-w / 2 * k, -length / 2), (w / 2 * k, -length / 2), (w / 2 * k, length * 0.18), (w * 0.22 * k, length * 0.42), (0, length / 2 * k), (-w * 0.22 * k, length * 0.42), (-w / 2 * k, length * 0.18)]
    m.plate("rust", shape(0.9), 0.9, (0, -0.3, 0)); m.plate(c, shape(1.0), h, (0, 0.15 + h / 2, 0), bevel=0.06)
    m.plate("Team", shape(1.015), 0.16, (0, h - 0.1, 0)); m.plate("dark", shape(0.93), 0.08, (0, h + 0.17, 0))
def mast(m, y, z, h):
    m.cyl("steel", 0.09, h, (0, y + h / 2, z), n=6); m.box("pale", (1.3, 0.14, 0.2), (0, y + h * 0.65, z)); m.box("dark", (0.8, 0.35, 0.14), (0, y + h * 0.9, z))
def gun(m, c, pos, w, barrels, length):
    m.part("Turret", pos); m.cyl("dark", w * 0.55, 0.2, (0, 0.1, 0)); m.box(c, (w, w * 0.5, w * 1.2), (0, 0.2 + w * 0.25, 0), top=(0.75, 0.7), bevel=0.06)
    for x in barrels: m.cyl("dark", 0.09, length, (x, 0.2 + w * 0.28, w * 0.5 + length / 2), 'z', n=8)
def marlin(m):
    hull(m, "steel", 7.4, 2.3, 0.8); m.box("pale", (1.5, 0.9, 1.9), (0, 1.4, -0.5), top=(0.8, 0.7)); m.box("glass", (1.3, 0.3, 0.1), (0, 1.55, 0.33), rot=(-15, 0, 0)); m.box("Team", (1.1, 0.1, 0.9), (0, 1.9, -0.6))
    mast(m, 1.9, -0.9, 1.3); m.both(lambda k: m.box("dark", (0.5, 0.5, 0.8), (0.6 * k, 1.1, -2.9))); gun(m, "steel", (0, 0.97, 1.4), 0.8, (-0.16, 0.16), 0.9)
def orca(m):
    hull(m, "steel", 12.5, 3.2, 1.1); m.box("pale", (2.4, 1.3, 3.4), (0, 1.9, -0.2), top=(0.8, 0.8)); m.box("steel", (1.8, 0.9, 1.7), (0, 2.95, 0.2), top=(0.8, 0.7)); m.box("glass", (1.6, 0.3, 0.1), (0, 3.05, 0.98), rot=(-15, 0, 0))
    m.box("Team", (1.9, 0.1, 1.1), (0, 2.58, -1.2)); mast(m, 3.3, 0.0, 1.6); m.box("dark", (1.1, 0.9, 1.0), (0, 2.0, -2.5), top=(0.8, 0.8))
    m.both(lambda k: [m.box("dark", (0.42, 0.06, 0.42), (0.5 * k, 1.34, 1.9 + 0.55 * i)) for i in range(3)]); m.box("slab", (2.4, 0.08, 2.4), (0, 1.32, -4.6)); m.box("pale", (0.9, 0.05, 0.15), (0, 1.38, -4.6)); gun(m, "pale", (0, 1.27, 4.0), 1.1, (0,), 1.7)
def leviathan(m):
    hull(m, "steel", 15.5, 4.0, 1.4); m.box("pale", (3.0, 1.2, 5.4), (0, 2.15, -2.2), top=(0.85, 0.9)); m.box("steel", (2.3, 1.2, 2.4), (0, 3.3, -1.4), top=(0.8, 0.75)); m.box("glass", (2.0, 0.35, 0.1), (0, 3.45, -0.35), rot=(-14, 0, 0))
    m.box("Team", (2.2, 0.1, 1.6), (0, 2.78, -3.7)); mast(m, 3.8, -1.7, 1.5); m.cyl("dark", 0.55, 1.2, (0, 3.2, -3.7), r2=0.45, n=10); m.both(lambda k: m.box("dark", (0.35, 0.4, 0.9), (1.55 * k, 1.8, 0.9)))
    gun(m, "steel", (0, 1.57, 2.9), 2.0, (-0.45, 0, 0.45), 3.0); m.box("Team", (0.5, 0.06, 1.2), (0, 1.22, 0))
def pelican(m):
    m.box("rust", (3.6, 0.9, 9.4), (0, -0.3, -0.2)); m.box("steel", (4.0, 0.7, 10.0), (0, 0.45, -0.2), bevel=0.06); m.box("dark", (3.0, 0.08, 7.0), (0, 0.83, 1.0)); m.box("Team", (4.06, 0.16, 10.06), (0, 0.62, -0.2))
    m.both(lambda k: m.box("steel", (0.4, 1.0, 9.6), (1.8 * k, 1.25, -0.3))); m.box("pale", (3.0, 1.3, 0.25), (0, 1.35, 4.95), rot=(18, 0, 0)); m.both(lambda k: m.box("yellow", (0.18, 0.06, 5.6), (0.9 * k, 0.89, 1.2)))
    m.box("pale", (3.4, 1.9, 1.9), (0, 1.8, -3.9), top=(0.85, 0.85)); m.box("glass", (2.8, 0.45, 0.1), (0, 2.25, -2.98), rot=(-8, 0, 0)); m.box("Team", (2.6, 0.1, 1.1), (0, 2.8, -4.0)); mast(m, 2.8, -4.2, 1.2)
def egret(m):
    hull(m, "olive", 7.6, 2.2, 0.75); m.box("sand", (1.4, 0.8, 1.6), (0, 1.3, 0.4), top=(0.8, 0.65)); m.box("glass", (1.2, 0.28, 0.1), (0, 1.45, 1.08), rot=(-18, 0, 0)); mast(m, 1.7, 0.1, 1.2); m.box("Team", (1.0, 0.1, 0.7), (0, 1.75, 0.3))
    m.part("Turret", (0, 0.95, -1.7)); m.cyl("dark", 0.6, 0.15, (0, 0.07, 0)); m.both(lambda k: m.cyl("olive", 0.26, 2.0, (0.4 * k, 0.55, 0), 'z', n=8, rot=(-12, 0, 0))); m.both(lambda k: m.cyl("rust", 0.2, 0.06, (0.4 * k, 0.76, 1.0), 'z', n=8, rot=(-12, 0, 0)))
def mantis(m):
    hull(m, "olive", 12.0, 3.3, 1.1); m.box("sand", (2.5, 1.2, 4.0), (0, 1.85, -0.9), top=(0.9, 0.9)); m.box("olive", (2.0, 1.0, 1.5), (0, 2.9, 0.1), top=(0.85, 0.8)); m.box("glass", (1.7, 0.3, 0.1), (0, 3.0, 0.76), rot=(-12, 0, 0))
    m.cyl("rust", 0.5, 1.5, (0, 3.0, -1.9), r2=0.4, n=10); m.box("Team", (2.1, 0.1, 0.8), (0, 2.48, -1.0)); mast(m, 3.4, -0.2, 1.4); m.both(lambda k: m.box("rust", (0.4, 0.5, 1.5), (1.35 * k, 1.5, 1.9)))
    m.cyl("dark", 0.5, 0.4, (0, 1.4, -4.2)); m.both(lambda k: m.cyl("dark", 0.07, 1.2, (0.2 * k, 1.7, -4.8), 'z', n=6)); gun(m, "olive", (0, 1.27, 3.5), 1.3, (-0.25, 0.25), 1.7)
def typhoon(m):
    hull(m, "olive", 14.5, 4.0, 1.3); m.box("sand", (3.0, 1.9, 2.4), (0, 2.4, -4.2), top=(0.85, 0.8)); m.box("glass", (2.4, 0.35, 0.1), (0, 2.85, -3.08), rot=(-12, 0, 0)); m.box("Team", (2.3, 0.1, 1.4), (0, 3.38, -4.3)); mast(m, 3.4, -4.4, 1.7)
    m.both(lambda k: m.cyl("rust", 0.35, 1.3, (0.9 * k, 2.1, -6.0), r2=0.28, n=8)); m.box("rust", (2.4, 0.5, 1.2), (0, 1.7, 3.9)); m.box("Team", (0.5, 0.06, 1.2), (0, 1.52, 2.9))
    m.part("Turret", (0, 1.47, 0.2)); m.cyl("dark", 1.2, 0.3, (0, 0.15, 0)); m.box("olive", (2.6, 1.2, 3.2), (0, 1.1, 0), rot=(-20, 0, 0))
    for x in (-0.9, -0.3, 0.3, 0.9):
        for y in (-0.3, 0.3): m.cyl("rust", 0.22, 0.12, (x, 1.1 + 0.55 + y * 0.94, 1.5 + y * -0.34), 'z', n=8, rot=(-20, 0, 0))
def engineer(m):
    wheels(m, (-0.85, 0.85), (-1.0, 1.0), 0.45); m.box("steel", (1.4, 0.35, 3.2), (0, 0.72, 0)); m.box("yellow", (1.5, 0.95, 1.0), (0, 1.3, 1.05), top=(0.9, 0.75)); m.box("glass", (1.3, 0.4, 0.08), (0, 1.45, 1.53), rot=(-10, 0, 0)); m.box("Team", (1.54, 0.14, 1.02), (0, 0.98, 1.05)); m.box("rust", (1.4, 0.4, 0.8), (0, 1.05, -0.05))
    m.part("Turret", (0, 0.95, -1.0)); m.cyl("dark", 0.4, 0.3, (0, 0.1, 0)); m.box("yellow", (0.25, 0.25, 2.2), (0, 0.95, 0.65), rot=(-32, 0, 0)); m.cyl("dark", 0.03, 0.8, (0, 1.15, 1.6), n=5); m.box("dark", (0.25, 0.2, 0.25), (0, 0.75, 1.6))
def hauler(m):
    wheels(m, (-1.1, 1.1), (-1.35, -0.3, 1.35), 0.55, 0.5); m.box("steel", (1.7, 0.4, 4.2), (0, 0.85, 0)); m.box("pale", (1.7, 1.1, 1.0), (0, 1.55, 1.6), top=(0.9, 0.8)); m.box("glass", (1.5, 0.45, 0.08), (0, 1.75, 2.06), rot=(-8, 0, 0)); m.box("Team", (1.74, 0.14, 1.02), (0, 1.15, 1.6))
    m.box("yellow", (2.0, 0.15, 2.7), (0, 1.1, -0.6)); m.both(lambda k: m.box("yellow", (0.14, 0.8, 2.7), (1.05 * k, 1.5, -0.6), rot=(0, 0, -10 * k))); m.box("yellow", (2.1, 0.8, 0.14), (0, 1.5, 0.75)); m.box("yellow", (2.1, 0.6, 0.14), (0, 1.4, -1.95))
    m.part("Cargo", (0, 1.2, -0.6))
    for i in range(7): m.box("ore", (0.6, 0.6, 0.6), (math.sin(i * 2.4) * 0.5, 0.2 + 0.05 * (i % 3), math.cos(i * 1.7) * 0.9), rot=(i * 40, i * 55, 0))

# --- buildings: side is "usa" (angular light panels) or "china" (heavy sloped concrete) ---
def base(m, w, d): m.box("slab", (w - 0.2, 0.5, d - 0.2), (0, 0.05, 0), bevel=0.1)
def hall(m, u, size, pos, trim=True):
    x, h, z = size; px, py, pz = pos
    if u:
        m.box("pale", (x, h, z), (px, py + h / 2, pz), top=(0.94, 0.9), shift=-0.03 * z, bevel=0.18)
        m.box("steel", (x * 0.8, 0.25, z * 0.7), (px, py + h + 0.08, pz)); 
        if trim: m.box("Team", (x * 1.0, 0.28, z * 0.985), (px, py + h * 0.74, pz))
    else:
        m.box("concrete", (x, h, z), (px, py + h / 2, pz), top=(0.8, 0.8), bevel=0.12); m.box("olive", (x * 0.88, 0.35, z * 0.88), (px, py + h + 0.1, pz), bevel=0.08)
        if trim: m.box("Team", (x * 0.93, 0.3, z * 0.93), (px, py + h * 0.5, pz))
def door(m, w, h, z, name="Door"):
    m.box("dark", (w + 0.4, h + 0.3, 0.3), (0, h / 2 + 0.25, z)); m.part(name, (0, 0.3, z + 0.18))
    for i in range(4): m.box("steel", (w, h / 4 - 0.04, 0.12), (0, h * (i + 0.5) / 4, 0), bevel=0.02)
    m.part("Extra")
def hq(m, u):
    base(m, 12, 12); hall(m, u, (9.5, 4.2, 9), (0, 0.3, -0.5)); hall(m, u, (5, 3, 4.5), (-1.2 if u else 0, 4.6, -1.2))
    m.box("glass", (4.2, 0.8, 0.2), (-1.2 if u else 0, 6.3, 0.98 if u else 0.85)); m.box("dark", (2.4, 2.2, 0.4), (0, 1.3, 4.0)); m.box("Team", (3.2, 0.3, 1.2), (0, 2.6, 4.3))
    if u: m.cyl("pale", 1.3, 0.35, (3, 6.0, -2), r2=0.5, rot=(25, 0, 0)); m.cyl("dark", 0.12, 1.6, (3, 5.2, -2)); m.cyl("steel", 0.07, 4, (-2.8, 9.5, -2.4), n=6)
    else:
        for x in (-4.3, 4.3): m.box("concrete", (1.6, 6.2, 1.6), (x, 3.3, 3.6), top=(0.75, 0.75)); m.box("lamp", (0.9, 0.35, 0.9), (x, 6.5, 3.6))
        m.cyl("rust", 0.1, 4.5, (0, 10, -1.5), n=6); m.box("Team", (1.5, 0.9, 0.06), (0.8, 11.6, -1.5))
def power(m, u):
    base(m, 8, 8); hall(m, u, (6.5, 2.2, 3), (0, 0.3, 2))
    if u: [(m.cyl("pale", 1.25, 4.6, (x, 2.6, -1.4), r2=0.95, n=12), m.cyl("lamp", 0.7, 0.2, (x, 4.95, -1.4)), m.cyl("Team", 1.17, 0.4, (x, 3.6, -1.4), r2=1.12)) for x in (-1.8, 1.8)]
    else: m.cyl("concrete", 2.3, 5.6, (-1, 3.1, -1.3), r2=1.5, n=12); m.cyl("dark", 1.3, 0.1, (-1, 5.92, -1.3)); m.cyl("Team", 1.8, 0.5, (-1, 4.6, -1.3), r2=1.7); m.cyl("rust", 0.45, 7, (2.5, 3.8, -1.8), n=8)
def refinery(m, u):
    base(m, 10, 10); hall(m, u, (4.6, 4, 6), (2, 0.3, -1)); c = "pale" if u else "rust"
    for z in (-2.8, 0.4): m.cyl(c, 1.35, 5, (-2.7, 2.8, z), n=12, bevel=0.15); m.cyl("Team", 1.4, 0.4, (-2.7, 4.2, z)); m.cyl("steel", 0.18, 3.2, (-0.8, 4.6, z), 'x', n=6)
    m.box("yellow", (5.5, 0.25, 2.2), (0, 0.4, 3.6)); m.box("dark", (3, 1.8, 0.3), (2, 1.2, 2.1)); m.cyl("steel", 0.35, 8, (3.4, 4.2, -3.2), n=8)
def barracks(m, u):
    base(m, 8, 10); hall(m, u, (6.4, 3.2, 7), (0, 0.3, -0.6))
    for z in (-2.8, -0.8, 1.2): m.both(lambda k: m.box("glass", (0.14, 0.7, 1.0), ((3.16 if u else 2.95) * k, 1.6, z)))
    if u: m.box("steel", (2.4, 0.9, 2.4), (1.2, 4.0, -2)); m.box("Team", (3.2, 0.2, 1.4), (0, 2.9, 3.3))
    else: m.cyl("olive", 2.2, 5.6, (0, 3.4, -0.6), 'z', n=10); m.box("Team", (2.8, 0.3, 0.6), (0, 2.9, 2.8))
    door(m, 1.7, 2.1, 2.85)
def factory(m, u):
    base(m, 12, 12); hall(m, u, (9.8, 4.6, 8.6), (0, 0.3, -1))
    if u: [m.box("glass", (8, 0.7, 1.2), (0, 5.3, z), rot=(25, 0, 0)) for z in (-3.6, -1.4, 0.8)]
    else: [(m.cyl("rust", 0.55, 4.5, (x, 6, -3.2), r2=0.4, n=8), m.cyl("dark", 0.38, 0.1, (x, 8.26, -3.2), n=8)) for x in (-3, -1.2)]; m.box("olive", (2.8, 1.2, 3.6), (2.6, 5.6, -1))
    m.both(lambda k: m.box("yellow", (0.35, 3.8, 0.8), (3.1 * k, 2.1, 3.5))); m.box("Team", (6.6, 0.5, 0.9), (0, 4.1, 3.5)); door(m, 5.2, 3.4, 3.35)
def airfield(m, u):
    m.box("slab", (17.8, 0.4, 13.8), (0, 0.02, 0), bevel=0.1)
    for i in range(4): x = -6 + 4 * i; m.box("Team", (3.4, 0.05, 0.18), (x, 0.24, -1.6)); m.both(lambda k: m.box("pale", (0.14, 0.05, 4.6), (x + 1.7 * k, 0.24, 0.8))); m.box("pale", (1.8, 0.05, 0.16), (x, 0.24, 5.2)); m.cyl("lamp", 0.12, 0.14, (x, 0.28, 6.7), n=6)
    hall(m, u, (6.5, 3, 3.4), (3.5, 0.2, -4.5)); hall(m, u, (2.4, 5.6, 2.4), (-6, 0.2, -4.6), False); m.box("glass", (2.7, 0.9, 2.7), (-6, 6.2, -4.6), top=(1.1, 1.1)); m.box("Team", (3, 0.25, 3), (-6, 6.9, -4.6)); m.cyl("steel", 0.06, 2, (-6, 8, -4.6), n=5)
def tech(m, u):
    base(m, 10, 8); hall(m, u, (5, 3.6, 5.8), (-2, 0.3, -0.3))
    if u: m.cyl("glass", 1.9, 3.8, (2.7, 2.2, 0), r2=1.5, n=8); m.cyl("Team", 1.75, 0.35, (2.7, 4.2, 0), r2=1.7, n=8); m.cyl("pale", 1.6, 0.4, (2.7, 5.8, 0), r2=0.4, rot=(30, 20, 0)); m.cyl("steel", 0.12, 1.6, (2.7, 5, 0))
    else: m.box("concrete", (3.2, 6.6, 3.2), (2.7, 3.5, 0), top=(0.6, 0.6)); m.box("Team", (2.6, 0.35, 2.6), (2.7, 4.6, 0)); m.both(lambda k: m.cyl("rust", 0.9, 0.25, (2.7 + 1.1 * k, 6.2, 0.4), 'z', r2=0.4)); m.cyl("steel", 0.08, 3.4, (2.7, 8.4, 0), n=5)
def bank(m, u):
    """A columned front under a gable, with a vault door and a gold sign."""
    base(m, 10, 10); hall(m, u, (7.6, 4.0, 5.6), (0, 0.3, -1.2)); wall = "pale" if u else "concrete"
    for i in range(3): m.box(wall, (7.8 - i * 0.3, 0.25, 2.6 - i * 0.5), (0, 0.4 + i * 0.25, 3.0 - i * 0.25))
    for x in (-3.1, -1.6, 1.6, 3.1): m.cyl(wall, 0.32, 3.2, (x, 2.6, 2.6), n=10)
    m.box(wall, (7.8, 0.6, 1.8), (0, 4.5, 2.3)); m.box("Team", (7.9, 0.3, 1.9), (0, 4.95, 2.3)); m.box(wall, (7.4, 1.3, 1.6), (0, 5.7, 2.3), top=(0.1, 1.0))
    m.cyl("steel", 1.1, 0.3, (0, 2.2, 1.7), 'z', n=16); m.cyl("dark", 0.4, 0.4, (0, 2.2, 1.8), 'z', n=8)
    m.cyl("yellow", 1.5, 0.45, (0, 6.0, -1.6), n=20); m.cyl("yellow", 1.3, 0.45, (0.2, 6.45, -1.6), n=20); m.cyl("yellow", 1.4, 0.45, (-0.1, 6.9, -1.6), n=20)
def turret(m, u):
    base(m, 4, 4)
    if u: m.cyl("pale", 1.4, 1.9, (0, 1.1, 0), r2=1.0, n=8, bevel=0.1)
    else: m.box("concrete", (2.9, 1.9, 2.9), (0, 1.1, 0), top=(0.7, 0.7), bevel=0.12)
    m.cyl("dark", 0.85, 0.2, (0, 2.1, 0)); m.part("Turret", (0, 2.2, 0)); c = "steel" if u else "olive"
    m.box(c, (1.5, 0.9, 1.8), (0, 0.45, 0), top=(0.75, 0.7), bevel=0.08); m.box("Team", (0.9, 0.08, 0.8), (0, 0.93, -0.1)); m.both(lambda k: m.cyl("dark", 0.11, 2.1, (0.3 * k, 0.5, 1.7), 'z', n=8))
def shipyard(m, u):
    """Stands in the water, open towards +z where ships leave. The quay is higher than a beach, which may reach under it."""
    m.box("slab", (12, 4.8, 3.4), (0, 0.3, -4.3), bevel=0.1); m.both(lambda k: m.box("slab", (2.2, 4.8, 8.8), (4.9 * k, 0.3, 1.4), bevel=0.1)); m.both(lambda k: [m.cyl("dark", 0.28, 1.0, (5.6 * k, 3.0, z), n=8) for z in (-1, 2, 5)])
    hall(m, u, (7.4, 3.6, 2.8), (0, 2.7, -4.3)); m.box("Team", (7.7, 0.4, 0.3), (0, 5.5, -2.85)); m.both(lambda k: m.box("yellow", (0.5, 6.2, 0.5), (4.9 * k, 5.8, 1.6)))
    m.box("yellow", (10.6, 0.6, 0.8), (0, 9.0, 1.6)); m.box("dark", (1.0, 0.7, 1.1), (1.4, 8.5, 1.6)); m.cyl("steel", 0.05, 2.4, (1.4, 7.1, 1.6), n=5); m.both(lambda k: m.box("Team", (2.24, 0.08, 0.5), (4.9 * k, 2.73, 5.2)))

# --- superpowers: one building per side, and the craft they send ---
def eagle_missile(m):
    """The glide body on its booster, nose towards +z."""
    m.cyl("pale", 0.42, 4.4, (0, 0, -0.9), 'z', n=16); m.cyl("Team", 0.44, 0.35, (0, 0, 0.7), 'z', n=16); m.cyl("dark", 0.44, 0.2, (0, 0, -0.6), 'z', n=16)
    m.cyl("dark", 0.40, 2.2, (0, 0, 2.4), 'z', r2=0.03, n=16); m.cyl("dark", 0.3, 0.4, (0, 0, -3.2), 'z', r2=0.4, n=12)
    m.both(lambda k: m.plate("dark", [(0, 1.0), (0.75 * k, -0.7), (0, -0.7)], 0.06, (0.3 * k, 0, 1.6)))
    for a in range(4): m.box("steel", (0.06, 0.8, 0.8), (0.6 * math.cos(math.radians(45 + a * 90)), 0.6 * math.sin(math.radians(45 + a * 90)), -2.6), rot=(0, 0, a * 90 - 45), top=(1, 0.5))
def dark_eagle(m, u):
    """A launcher trailer on a blast pad. The Arm with two tubes tips up around its rear end."""
    base(m, 12, 12); m.cyl("dark", 3.0, 0.06, (0, 0.34, -3.0), n=20); m.cyl("yellow", 3.2, 0.04, (0, 0.33, -3.0), n=20)
    hall(m, True, (2.6, 2.6, 5), (-4.3, 0.3, 1.6)); m.box("glass", (2.0, 0.6, 0.12), (-4.3, 2.0, 4.12))
    m.cyl("steel", 0.1, 3.2, (-4.3, 4.5, 0.4), n=6); m.cyl("pale", 1.1, 0.3, (-4.3, 5.9, 0.6), r2=0.35, rot=(40, 0, 0)); m.cyl("lamp", 0.1, 0.2, (-4.3, 6.4, 0), n=6)
    m.box("olive", (2.7, 0.5, 8.4), (0.4, 1.35, 0.2)); m.box("dark", (1.5, 0.4, 8.0), (0.4, 1.0, 0.2))
    for z in (-3.0, -1.7, -0.4, 2.6): m.both(lambda k: m.cyl("rubber", 0.6, 0.5, (0.4 + 1.25 * k, 0.9, z), 'x', n=14)); m.both(lambda k: m.cyl("steel", 0.28, 0.54, (0.4 + 1.25 * k, 0.9, z), 'x', n=8))
    m.box("olive", (2.7, 1.7, 1.7), (0.4, 2.0, 4.5), top=(0.9, 0.75), shift=-0.12); m.box("glass", (2.2, 0.65, 0.12), (0.4, 2.35, 5.22), rot=(-14, 0, 0)); m.box("Team", (2.74, 0.22, 1.6), (0.4, 1.5, 4.5))
    m.both(lambda k: [m.box("steel", (0.5, 0.3, 0.7), (0.4 + 1.9 * k, 0.5, z)) or m.box("steel", (0.9, 0.2, 0.25), (0.4 + 1.5 * k, 1.1, z)) for z in (-3.9, 1.4)])
    m.box("concrete", (7.5, 2.2, 0.6), (0.4, 1.2, -5.4), top=(0.95, 0.5)); m.box("Team", (7.0, 0.25, 0.7), (0.4, 1.9, -5.35))
    for x in (4.0, 5.0): m.cyl("pale", 0.45, 3.2, (x, 0.9, 2.6), 'z', n=12); m.box("dark", (0.8, 0.3, 2.6), (x, 0.45, 2.6))
    m.box("steel", (1.7, 1.5, 1.7), (4.5, 1.0, -1.2)); m.box("yellow", (1.72, 0.2, 1.72), (4.5, 1.5, -1.2))
    m.part("Arm", (0.4, 1.9, -3.7))
    m.box("steel", (2.3, 0.25, 6.6), (0, -0.05, 3.2))
    def tube(k):
        m.cyl("olive", 0.56, 6.9, (0.62 * k, 0.6, 3.3), 'z', n=16)
        for z in (0.2, 2.3, 4.4, 6.5): m.cyl("dark", 0.61, 0.18, (0.62 * k, 0.6, z), 'z', n=16)
        m.cyl("Team", 0.585, 0.5, (0.62 * k, 0.6, 5.5), 'z', n=16); m.cyl("dark", 0.42, 0.9, (0.62 * k, 0.6, 7.1), 'z', r2=0.05, n=14)
    m.both(tube)
def swarm_drone(m):
    m.box("dark", (0.28, 0.2, 1.3), (0, 0, 0), top=(0.6, 0.7)); m.plate("dark", [(0, 0.35), (1.0, -0.45), (1.0, -0.65), (0, -0.35), (-1.0, -0.65), (-1.0, -0.45)], 0.05, (0, 0, 0))
    m.cyl("lamp", 0.1, 0.12, (0, 0.02, 0.66), 'z', n=8); m.cyl("steel", 0.32, 0.03, (0, 0, -0.7), 'z', n=10)
def swarm_carrier(m, y=0.0):
    """A long-winged jet drone with a belly bay, nose towards +z."""
    m.box("pale", (1.7, 1.25, 7.0), (0, y, 0.2), top=(0.7, 0.86), bevel=0.25); m.box("pale", (1.3, 0.9, 1.6), (0, y - 0.05, 4.2), top=(0.5, 0.4), bevel=0.2)
    m.box("dark", (1.3, 0.12, 4.2), (0, y - 0.65, 0.2)); m.cyl("dark", 0.28, 0.3, (0, y - 0.6, 3.9), n=10)
    m.plate("pale", [(0, 1.4), (5.6, -0.3), (5.6, -1.0), (0, -0.9), (-5.6, -1.0), (-5.6, -0.3)], 0.16, (0, y + 0.25, 0.4))
    m.both(lambda k: m.plate("Team", [(0, 0.3), (0.9 * k, 0.02), (0.9 * k, -0.62), (0, -0.62)], 0.19, (4.5 * k, y + 0.25, 0.4)))
    m.cyl("steel", 0.55, 2.4, (0, y + 0.95, -2.1), 'z', n=14); m.cyl("dark", 0.43, 0.1, (0, y + 0.95, -0.88), 'z', n=14); m.cyl("lamp", 0.32, 0.1, (0, y + 0.95, -3.32), 'z', n=12)
    m.both(lambda k: m.box("pale", (0.12, 1.7, 1.2), (0.95 * k, y + 0.9, -3.0), rot=(0, 0, -28 * k), top=(1, 0.6))); m.box("Team", (1.74, 0.2, 1.0), (0, y + 0.1, 2.2))
    for x in (-2.2, 2.2): m.cyl("dark", 0.2, 1.3, (x, y - 0.05, 0.3), 'z', n=8)
def sky_swarm(m, u):
    """A launch pad for the carrier between racks of drones."""
    base(m, 12, 12); m.cyl("dark", 4.9, 0.08, (0, 0.33, 0.8), n=8); m.cyl("Team", 4.4, 0.05, (0, 0.38, 0.8), n=32); m.cyl("dark", 4.1, 0.05, (0, 0.4, 0.8), n=32); m.box("yellow", (0.3, 0.04, 7.0), (0, 0.44, 0.8))
    hall(m, False, (4.2, 3.4, 2.6), (-3.4, 0.3, -4.4)); m.box("glass", (2.6, 0.6, 0.15), (-3.4, 2.7, -3.15)); m.cyl("rust", 0.09, 4.2, (-4.6, 6.0, -4.6), n=6); m.cyl("lamp", 0.16, 0.2, (-4.6, 8.1, -4.6), n=6)
    m.cyl("rust", 1.0, 0.25, (-2.6, 5.0, -4.6), r2=0.3, rot=(35, 20, 0)); m.cyl("steel", 0.1, 1.2, (-2.6, 4.4, -4.6), n=6)
    for i in range(3):
        x = 0.5 + i * 2.0; m.box("olive", (1.7, 2.6, 2.2), (x, 1.6, -4.6)); m.box("Team", (1.74, 0.2, 2.24), (x, 2.75, -4.6))
        for r in range(3):
            for c in range(2): m.box("dark", (0.62, 0.55, 0.1), (x - 0.38 + c * 0.76, 0.85 + r * 0.7, -3.48)); m.box("lamp", (0.08, 0.08, 0.06), (x - 0.38 + c * 0.76, 0.85 + r * 0.7, -3.42))
    m.both(lambda k: [m.cyl("lamp", 0.12, 0.25, (5.3 * k, 0.45, z), n=6) for z in (-2, 1, 4)])
    m.both(lambda k: m.box("steel", (0.25, 1.1, 0.3), (0.8 * k, 0.9, -1.0))); m.box("steel", (0.25, 0.9, 0.3), (0, 0.8, 4.2))
    m.part("Payload", (0, 2.1, 0.8)); swarm_carrier(m)

UNITS = [vanguard, pike, rampart, breaker, coyote, bison, skylance, heron, dragonfly, shrike, swift, crane, ox, cicada, monsoon, basalt, engineer, hauler, marlin, orca, leviathan, egret, mantis, typhoon, pelican]
BUILDINGS = [hq, power, refinery, barracks, factory, airfield, tech, turret, shipyard, bank]
ONE_SIDED = [(dark_eagle, "usa"), (sky_swarm, "china")]
CRAFT = [eagle_missile, swarm_drone, swarm_carrier]
args = sys.argv[sys.argv.index("--") + 1:]
what = args[1] if len(args) > 1 else "all"
def chosen(fs): return [f for f in fs if len(args) < 3 or f.__name__ in args[2:]]
if what in ("units", "all"):
    for f in chosen(UNITS): m = Model(f.__name__); f(m); m.save(args[0])
if what in ("buildings", "all"):
    for f in chosen(BUILDINGS):
        for side in ("usa", "china"): m = Model(f.__name__ + "_" + side); f(m, side == "usa"); m.save(args[0])
    for f, side in ONE_SIDED:
        if f in chosen([f]): m = Model(f.__name__ + "_" + side); f(m, side == "usa"); m.save(args[0])
    for f in chosen(CRAFT): m = Model(f.__name__); f(m); m.save(args[0])
