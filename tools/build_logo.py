"""Builds the game logo. Usage: blender -b --factory-startup -P tools/build_logo.py -- OUT [icon | FIRST LAST | FRAME]
With only OUT (a .png) it renders the finished logo on a clear background, and with "icon" just the globe and blade. With frame numbers, OUT is a folder for
the intro animation, 30 frames a second: 0-47 the author's name, 48-143 the logo coming together, 144-227 the end card."""
import bpy, math, random, sys
from mathutils import Vector

args = sys.argv[sys.argv.index("--") + 1:]
icon = args[1:] == ["icon"]
still = icon or len(args) == 1
FONT = "/usr/share/fonts/opentype/urw-base35/NimbusSansNarrow-Bold.otf"
END = 228
random.seed(4)
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene

def material(name, color, rough=0.3, metal=1.0, glow=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*color, 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    b.inputs["Emission Color"].default_value = (*color, 1)
    b.inputs["Emission Strength"].default_value = glow
    return m

STEEL = material("steel", (0.50, 0.54, 0.60), 0.27)
DARK = material("dark", (0.10, 0.11, 0.13), 0.38)
GOLD = material("gold", (1.0, 0.56, 0.13), 0.24)
LETTER = material("letter", (0.72, 0.76, 0.82), 0.36, 0.85, 0.22)
LIT = material("lit", (1.0, 0.60, 0.20), 0.4, 0.0, 1.6) # small text, readable without reflections
HOT = material("hot", (1.0, 0.33, 0.05), 0.5, 0.0, 9.0)

def add(name, verts, faces, mat, bevel=0.0, parent=None):
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts, [], faces)
    me.materials.append(mat)
    o = bpy.data.objects.new(name, me)
    scene.collection.objects.link(o)
    o.parent = parent
    if bevel:
        b = o.modifiers.new("bevel", "BEVEL")
        b.width, b.segments = bevel, 3
    return o

def prism(name, outline, depth, mat, bevel=0.03, parent=None):
    """A flat shape in x, z facing the camera."""
    n = len(outline)
    v = [(x, -depth, z) for x, z in outline] + [(x, depth, z) for x, z in outline]
    f = [tuple(range(n)), tuple(range(2 * n - 1, n - 1, -1))] + [(i, i + n, (i + 1) % n + n, (i + 1) % n) for i in range(n)]
    o = add(name, v, f, mat, bevel, parent)
    o.data.validate()
    bpy.context.view_layer.objects.active = o
    o.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.normals_make_consistent()
    bpy.ops.object.mode_set(mode="OBJECT")
    o.select_set(False)
    return o

def torus(r, thick, mat, parent, at=(0, 0, 0), turn=(0, 0, 0)):
    bpy.ops.mesh.primitive_torus_add(major_radius=r, minor_radius=thick, major_segments=128, minor_segments=16, location=at, rotation=turn)
    o = bpy.context.object
    o.data.materials.append(mat)
    o.parent = parent
    bpy.ops.object.shade_smooth()
    return o

def text(body, size, depth, mats, z, spacing=1.0):
    c = bpy.data.curves.new(body, "FONT")
    c.body, c.size, c.extrude, c.bevel_depth, c.bevel_resolution = body, size, depth, size * 0.022, 2
    c.space_character, c.align_x, c.align_y = spacing, "CENTER", "CENTER"
    c.font = bpy.data.fonts.load(FONT, check_existing=True)
    o = bpy.data.objects.new(body, c)
    scene.collection.objects.link(o)
    bpy.context.view_layer.update()
    me = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    bpy.data.objects.remove(o)
    o = bpy.data.objects.new(body, me)
    scene.collection.objects.link(o)
    me.materials.clear()
    for m in mats:
        me.materials.append(m)
    for p in me.polygons: # steel fronts with golden edges
        p.material_index = 0 if p.normal.z > 0.95 else len(mats) - 1
    o.rotation_euler.x = math.pi / 2
    o.location.z = z
    bpy.context.view_layer.update()
    return o

def key(o, path, *frames, ease="LINEAR"):
    """frames: (frame, value) pairs"""
    for f, v in frames:
        setattr(o, path, v)
        o.keyframe_insert(path, frame=f)
    act = o.animation_data.action
    for layer in act.layers:
        for strip in layer.strips:
            for bag in strip.channelbags:
                for c in bag.fcurves:
                    if c.data_path == path:
                        for k in c.keyframe_points:
                            k.interpolation = ease

def show(o, first, last=None):
    key(o, "hide_render", (-1, True), (first, False), ease="CONSTANT")
    if last is not None:
        key(o, "hide_render", (last, True), ease="CONSTANT")

# The emblem: a globe whose middle meridian is a blade, between steel wings.
MID = 0.9
R = 1.22
emblem = bpy.data.objects.new("emblem", None)
scene.collection.objects.link(emblem)
emblem.location.z = MID
FACE = (math.pi / 2, 0, 0)
torus(R, 0.13, STEEL, emblem, turn=FACE)
torus(R - 0.15, 0.035, GOLD, emblem, (0, -0.05, 0), FACE)
globe = bpy.data.objects.new("globe", None)
scene.collection.objects.link(globe)
globe.parent = emblem
bpy.ops.mesh.primitive_uv_sphere_add(segments=64, ring_count=32, radius=R - 0.26)
ball = bpy.context.object
ball.data.materials.append(DARK)
ball.parent = globe
bpy.ops.object.shade_smooth()
for i in range(6):
    torus(R - 0.25, 0.022, STEEL, globe, turn=(math.pi / 2, 0, i * math.pi / 6))
for a in (-50, -25, 0, 25, 50):
    a = math.radians(a)
    torus((R - 0.25) * math.cos(a), 0.022, STEEL, globe, (0, 0, (R - 0.25) * math.sin(a)))
blade = bpy.data.objects.new("blade", None)
scene.collection.objects.link(blade)
blade.parent = emblem
H = 1.68
edge = [(0, H), (0.17, H - 0.5), (0.12, 0), (0.17, -H + 0.5), (0, -H), (-0.17, -H + 0.5), (-0.12, 0), (-0.17, H - 0.5)]
ridge = [(x, -1.12, z) for x, z in edge] + [(0, -1.34, H - 0.5), (0, -1.34, -H + 0.5)]
faces = [(0, 1, 8), (1, 2, 3, 9, 8), (3, 4, 9), (4, 5, 9), (5, 6, 7, 8, 9), (7, 0, 8)]
add("edge", ridge, faces, GOLD, 0, blade)
wings = []
for side in (-1, 1):
    w = bpy.data.objects.new("wing", None)
    scene.collection.objects.link(w)
    w.parent = emblem
    for i, (reach, z) in enumerate(((3.5, 0.52), (2.9, 0.12), (2.3, -0.28))):
        x0 = 1.5 - 0.02 * i
        s = [(x0, z), (reach, z), (reach - 0.32, z - 0.28), (x0, z - 0.28)]
        prism("slat", [(side * x, y) for x, y in s], 0.1, GOLD if i == 1 else STEEL, 0.035, w)
    wings.append((side, w))

iron = text("IRON", 1.42, 0.16, [LETTER, GOLD], -1.32, 1.06)
meridian = text("MERIDIAN", 1.42, 0.16, [LETTER, GOLD], -1.32, 1.06)
gap = 0.42
wide = iron.dimensions.x + gap + meridian.dimensions.x
iron.location.x = -wide / 2 + iron.dimensions.x / 2
meridian.location.x = wide / 2 - meridian.dimensions.x / 2
under = text("A GAME BY EDIB HAMZA ARSLAN", 0.36, 0.03, [LIT], -2.28, 1.25)

# Lights and what the metal reflects.
world = bpy.data.worlds.new("world")
scene.world = world
world.use_nodes = True
n, l = world.node_tree.nodes, world.node_tree.links
co, sep, ramp = n.new("ShaderNodeTexCoord"), n.new("ShaderNodeSeparateXYZ"), n.new("ShaderNodeValToRGB")
half = n.new("ShaderNodeMapRange")
half.inputs["From Min"].default_value = -1
l.new(co.outputs["Generated"], sep.inputs[0])
l.new(sep.outputs["Z"], half.inputs["Value"])
l.new(half.outputs["Result"], ramp.inputs[0])
e = ramp.color_ramp.elements
e[0].position, e[0].color = 0.0, (0.35, 0.10, 0.02, 1)
e[1].position, e[1].color = 1.0, (0.75, 0.88, 1.0, 1)
for at, c in ((0.42, (0.05, 0.03, 0.03, 1)), (0.52, (0.03, 0.04, 0.06, 1)), (0.62, (0.55, 0.65, 0.8, 1))):
    e.new(at).color = c
l.new(ramp.outputs[0], n["Background"].inputs[0])
n["Background"].inputs[1].default_value = 0.9

def lamp(name, at, power, size, color):
    d = bpy.data.lights.new(name, "AREA")
    d.energy, d.size, d.color = power, size, color
    o = bpy.data.objects.new(name, d)
    scene.collection.objects.link(o)
    o.location = at
    o.rotation_euler = (Vector((0, 0, 0)) - Vector(at)).to_track_quat("-Z", "Y").to_euler()
    return o

lamp("key", (-5, -8, 6), 900, 4, (1, 0.95, 0.88))
lamp("rim", (6, 3, 3), 900, 3, (1, 0.45, 0.15))
sweep = lamp("sweep", (0, -6, 1), 260, 1.2, (1, 1, 1))

cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
scene.collection.objects.link(cam)
scene.camera = cam
cam.data.lens = 50
cam.rotation_euler = FACE
cam.location = (0, -15.6, 0)

r = scene.render
r.engine = "BLENDER_EEVEE"
r.resolution_x, r.resolution_y, r.fps = 1280, 720, 30
r.image_settings.file_format = "PNG"
scene.view_settings.view_transform = "AgX"
scene.view_settings.look = "AgX - High Contrast"
scene.eevee.use_raytracing = True
scene.eevee.taa_render_samples = 32

if still:
    under.hide_render = True
    r.film_transparent = True
    r.resolution_x, r.resolution_y = 1920, 1080
    scene.eevee.taa_render_samples = 128
    if icon:
        for o in [iron, meridian] + [s for _, w in wings for s in w.children]:
            o.hide_render = True
        r.resolution_x = r.resolution_y = 512
        cam.data.type = "ORTHO"
        cam.data.ortho_scale = 2 * H + 0.1
        cam.location.z = MID
    r.filepath = args[0]
    bpy.ops.render.render(write_still=True)
    sys.exit()

# A dark red glow behind everything, and embers.
bpy.ops.mesh.primitive_plane_add(size=40, location=(0, 7, 0), rotation=FACE)
wall = bpy.context.object
m = bpy.data.materials.new("wall")
m.use_nodes = True
n, l = m.node_tree.nodes, m.node_tree.links
n.clear()
out, em, rp, gr, mp, co = (n.new("ShaderNode" + k) for k in ("OutputMaterial", "Emission", "ValToRGB", "TexGradient", "Mapping", "TexCoord"))
gr.gradient_type = "SPHERICAL"
mp.inputs["Scale"].default_value = (0.09, 0.14, 1)
l.new(co.outputs["Object"], mp.inputs[0]); l.new(mp.outputs[0], gr.inputs[0]); l.new(gr.outputs["Fac"], rp.inputs[0])
l.new(rp.outputs[0], em.inputs[0]); l.new(em.outputs[0], out.inputs[0])
rp.color_ramp.elements[0].color = (0.002, 0.002, 0.004, 1)
rp.color_ramp.elements[1].color = (0.085, 0.017, 0.006, 1)
wall.data.materials.append(m)
bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=0.022)
ember = bpy.context.object.data
ember.materials.append(HOT)
bpy.data.objects.remove(bpy.context.object)
for i in range(170):
    o = bpy.data.objects.new("ember", ember)
    scene.collection.objects.link(o)
    x, y, z, up = random.uniform(-7, 7), random.uniform(-3, 5), random.uniform(-16, 4), random.uniform(0.04, 0.09)
    o.scale = (1, 1, random.uniform(1, 3))
    key(o, "location", (0, (x, y, z)), (END, (x + random.uniform(-2, 2), y, z + up * END)))

SLAM = 48 # the music hits here; a beat is 12 frames
name = text("EDIB HAMZA ARSLAN", 0.95, 0.1, [LETTER, GOLD], 0.25, 1.1)
presents = text("PRESENTS", 0.4, 0.03, [LIT], -0.65, 1.7)
for o in (name, presents):
    show(o, 0, SLAM - 4)
    key(o, "location", (0, (0, 2.5, o.location.z)), (38, (0, 0, o.location.z)), (SLAM - 3, (0, -15, o.location.z * 0.3)))
show(presents, 12, SLAM - 4)

for o in [emblem] + emblem.children_recursive:
    if o.type == "MESH":
        show(o, SLAM - 6)
key(emblem, "location", (SLAM - 6, (0, -13, MID)), (SLAM, (0, 0, MID)))
key(globe, "rotation_euler", (SLAM - 6, (0.25, 0, -9)), (SLAM + 40, (0.25, 0, 0)), (END, (0.25, 0, 1.6)))
key(blade, "location", (SLAM + 6, (0, 0, 7)), (SLAM + 12, (0, 0, 0)))
for side, w in wings:
    key(w, "scale", (SLAM + 24, (0.01, 1, 1)), (SLAM + 30, (1.06, 1, 1)), (SLAM + 34, (1, 1, 1)))
    for o in w.children:
        show(o, SLAM + 24)
for o, x in ((iron, -14), (meridian, 14)):
    at = o.location.copy()
    show(o, SLAM + 17)
    key(o, "location", (SLAM + 17, (x, -2, at.z)), (SLAM + 24, at))
key(under, "scale", (SLAM + 48, (0.01, 0.01, 0.01)), (SLAM + 54, (1.08, 1.08, 1.08)), (SLAM + 58, (1, 1, 1)))
show(under, SLAM + 48)
key(sweep, "location", (SLAM + 40, (-9, -5, 0)), (SLAM + 80, (9, -5, 0)), (150, (-9, -5, 0)), (215, (9, -5, 0)))
flash = lamp("flash", (0, -9, 0), 0, 5, (1, 0.8, 0.55))
key(flash.data, "energy", (SLAM - 1, 0), (SLAM, 6000), (SLAM + 9, 0), (SLAM + 11, 0), (SLAM + 12, 2500), (SLAM + 18, 0), (SLAM + 23, 0), (SLAM + 24, 5000), (SLAM + 33, 0))
for f in range(0, END):
    near = 15.6 - 0.7 * ((f - SLAM) / 96 if f < 144 else (f - 144) / 84) if f >= SLAM else 15.6
    jolt = max([0.22 * 0.78 ** (f - h) for h in (SLAM, SLAM + 12, SLAM + 24) if f >= h] + [0])
    cam.location = (random.uniform(-1, 1) * jolt, -near, random.uniform(-1, 1) * jolt)
    cam.keyframe_insert("location", frame=f)

r.use_motion_blur = True
for f in range(int(args[1]), int(args[-1]) + 1):
    scene.frame_set(f)
    r.filepath = "%s/%04d.png" % (args[0], f)
    bpy.ops.render.render(write_still=True)
