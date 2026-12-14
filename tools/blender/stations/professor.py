# The Professor: the game's painted meerkat (creature_meerkat_forge) in a lab coat, glasses and a bow tie.
# blender -b --factory-startup -P tools/blender/stations/professor.py -- <repo> raw.png [yaw], then professor_outline.py
import bpy, bmesh, math, sys
from mathutils import Vector
from mathutils.bvhtree import BVHTree

repo, out = sys.argv[sys.argv.index('--') + 1:][:2]
yaw = float((sys.argv[sys.argv.index('--') + 3:] or ['18'])[0])
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=f'{repo}/assets/stations/creature_meerkat_forge.fbx')
body = next(o for o in bpy.context.scene.objects if o.type == 'MESH')
bpy.context.view_layer.objects.active = body
body.select_set(True)
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)


def material(name, rgb, rough=0.7, alpha=1.0, emit=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = next(n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED')
    lin = [(c / 255) ** 2.2 for c in rgb]
    b.inputs['Base Color'].default_value = (*lin, 1)
    b.inputs['Roughness'].default_value = rough
    if alpha < 1:
        b.inputs['Alpha'].default_value = alpha
        m.surface_render_method = 'BLENDED'
    if emit:
        b.inputs['Emission Color'].default_value = (*lin, 1)
        b.inputs['Emission Strength'].default_value = emit
    return m


fur = bpy.data.materials.new('fur')
fur.use_nodes = True
bsdf = next(n for n in fur.node_tree.nodes if n.type == 'BSDF_PRINCIPLED')
bsdf.inputs['Roughness'].default_value = 0.8
tex = fur.node_tree.nodes.new('ShaderNodeTexImage')
tex.image = bpy.data.images.load(f'{repo}/assets/stations/creature_meerkat_forge.png')
fur.node_tree.links.new(tex.outputs['Color'], bsdf.inputs['Base Color'])
body.data.materials.clear()
body.data.materials.append(fur)

WHITE = material('coat', (232, 236, 246), 0.75)
SHADE = material('lapel', (204, 212, 234), 0.7)
INK = material('ink', (38, 30, 46), 0.5)
GOLD = material('gold', (255, 196, 58), 0.3)
RED = material('red', (214, 52, 62), 0.55)
BLUE = material('pen', (46, 120, 230), 0.4)
HAIR = material('hair', (244, 242, 236), 0.9)
LENS = material('lens', (170, 220, 255), 0.05, 0.16)
GLINT = material('glint', (255, 255, 255), 0.2, 1.0, 1.5)

surface = BVHTree.FromObject(body, bpy.context.evaluated_depsgraph_get())


def front(x, z, gap=0.0):
    """The point on his front at (x, z), `gap` studs before it (he faces -Y)."""
    hit = surface.ray_cast(Vector((x, -6, z)), Vector((0, 1, 0)))[0]
    return Vector((x, (hit.y if hit else -1.0) - gap, z))


def obj(name, bm, mat, flat=True):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    me.materials.append(mat)
    if not flat:
        for p in me.polygons:
            p.use_smooth = True
    return o


def poly(pts, mat, thick=0.03):
    bm = bmesh.new()
    face = bm.faces.new([bm.verts.new(p) for p in pts])
    bm.normal_update()
    if face.normal.y > 0:
        face.normal_flip()
    o = obj('poly', bm, mat)
    s = o.modifiers.new('s', 'SOLIDIFY')
    s.thickness, s.offset = thick, 0
    return o


def rod(a, b, r, mat, sides=8):
    a, b = Vector(a), Vector(b)
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=sides, radius1=r, radius2=r, depth=(b - a).length)
    o = obj('rod', bm, mat, False)
    o.location = (a + b) / 2
    o.rotation_euler = (b - a).to_track_quat('Z', 'Y').to_euler()
    return o


def ball(at, scale, mat, sub=2, tilt=0.0):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=1)
    o = obj('ball', bm, mat)
    o.location, o.scale, o.rotation_euler = Vector(at), scale, (0, tilt, 0)
    return o


# The coat: a copy of his own skin from hip to neck, cut open in a V down the front, pushed out a little.
NECK, HEM = 3.62, 1.12


def half_open(z):
    return 0.10 + (z - HEM) * 0.135


coat = body.copy()
coat.data = body.data.copy()
bpy.context.scene.collection.objects.link(coat)
bm = bmesh.new()
bm.from_mesh(coat.data)


def cut(co, no):
    geom = bm.verts[:] + bm.edges[:] + bm.faces[:]
    bmesh.ops.bisect_plane(bm, geom=geom, plane_co=co, plane_no=no)


cut((0, 0, NECK), (0, 0, 1))
cut((0, 0, HEM), (0, 0, 1))
slope = (half_open(NECK) - half_open(HEM)) / (NECK - HEM)
for side in (1, -1):
    cut((side * half_open(HEM), 0, HEM), Vector((side, 0, -slope)).normalized())
bm.faces.ensure_lookup_table()
drop = []
for f in bm.faces:
    c = f.calc_center_median()
    tail = c.y > -0.05 and c.z < 2.3
    paw = c.z < 2.45 and c.y < front(0, c.z).y + 0.02 and abs(c.x) > 0.12 and c.z > 1.7
    opening = abs(c.x) < half_open(c.z) and c.y < front(0, c.z).y + 0.3
    if c.z > NECK or c.z < HEM or tail or paw or opening:
        drop.append(f)
bmesh.ops.delete(bm, geom=drop, context='FACES')
bm.normal_update()
for v in bm.verts:
    v.co += v.normal * 0.085
bm.to_mesh(coat.data)
bm.free()
coat.data.materials.clear()
coat.data.materials.append(WHITE)
for p in coat.data.polygons:
    p.use_smooth = False
s = coat.modifiers.new('s', 'SOLIDIFY')
s.thickness, s.offset = 0.035, 0

# lapels, buttons, a breast pocket with two pens
for side in (1, -1):
    def at(z, out, gap=0.17):
        return front(side * (half_open(z) + out), z, gap)

    poly([at(3.56, -0.01), at(3.34, 0.27), at(3.12, 0.17), at(3.02, 0.26), at(2.45, -0.02)], SHADE, 0.05)
for z in (2.18, 1.78):
    ball(front(-(half_open(z) + 0.11), z, 0.13), (0.055, 0.04, 0.055), INK)
px, pz = 0.47, 2.66
poly([front(px - 0.15, pz + 0.04, 0.16), front(px + 0.15, pz + 0.04, 0.16), front(px + 0.13, pz - 0.27, 0.16),
      front(px - 0.13, pz - 0.27, 0.16)], SHADE, 0.04)
for dx, mat in ((-0.06, BLUE), (0.05, RED)):
    base = front(px + dx, pz, 0.2)
    rod(base + Vector((0, 0, -0.06)), base + Vector((0.01, 0, 0.2)), 0.03, mat)
    ball(base + Vector((0.01, 0, 0.22)), (0.038, 0.038, 0.038), INK, 1)

# bow tie
knot = front(0, 3.54, 0.2)
for side in (1, -1):
    tip = knot + Vector((side * 0.34, 0.03, 0))
    poly([knot, tip + Vector((0, 0, 0.17)), tip + Vector((side * 0.02, 0, 0)), tip + Vector((0, 0, -0.17))], RED, 0.09)
ball(knot + Vector((0, -0.03, 0)), (0.09, 0.07, 0.09), RED)

# round glasses over his eyes
EYE_X, EYE_Z, R = 0.262, 4.362, 0.212
lens_y = min(front(EYE_X, EYE_Z).y, front(-EYE_X, EYE_Z).y) - 0.13
for side in (1, -1):
    c = Vector((side * EYE_X, lens_y, EYE_Z))
    bpy.ops.mesh.primitive_torus_add(major_radius=R, minor_radius=0.03, major_segments=28, minor_segments=8,
                                     location=c, rotation=(math.radians(90), 0, 0))
    bpy.context.object.data.materials.append(GOLD)
    rod(c + Vector((-0.145, -0.02, 0.07)), c + Vector((-0.08, -0.02, 0.14)), 0.011, GLINT, 6)
    edge = c + Vector((side * R, 0, 0.02))
    rod(edge, Vector((side * 0.62, lens_y + 0.62, 4.46)), 0.022, GOLD, 6)
rod((-EYE_X + R - 0.01, lens_y - 0.01, EYE_Z + 0.04), (EYE_X - R + 0.01, lens_y - 0.01, EYE_Z + 0.04), 0.024, GOLD, 6)

# bushy white brows and a tuft of professor's hair
for side in (1, -1):
    for k, (dx, dz, r) in enumerate(((0.13, 0.235, 0.075), (0.25, 0.265, 0.092), (0.37, 0.265, 0.08), (0.46, 0.232, 0.055))):
        p = front(side * dx, EYE_Z + dz, 0.05)
        p.y = min(p.y, lens_y + 0.1)
        ball(p, (r * 1.15, r * 0.7, r * 0.65), HAIR, 1, -side * 0.25)
top = max((body.matrix_world @ v.co for v in body.data.vertices if abs(v.co.x) < 0.12), key=lambda v: v.z)
for dx, dy, dz, r in ((0.0, 0.0, 0.05, 0.15), (-0.14, 0.03, 0.01, 0.11), (0.14, 0.02, 0.02, 0.12),
                      (-0.06, -0.06, 0.13, 0.09), (0.09, 0.03, 0.15, 0.085), (-0.23, 0.08, -0.04, 0.07),
                      (0.23, 0.07, -0.03, 0.075)):
    ball(top + Vector((dx, dy, dz)), (r, r * 0.85, r * 0.8), HAIR, 1, dx)

# the picture: a bust, a little from the side, on nothing
sc = bpy.context.scene
cam = bpy.data.objects.new('c', bpy.data.cameras.new('c'))
sc.collection.objects.link(cam)
sc.camera = cam
cam.data.lens = 120
a = math.radians(yaw)
d = Vector((math.sin(a), -math.cos(a), 0.02)).normalized()
aim = Vector((0, -0.55, 3.62))
cam.location = aim + d * 11.6
cam.rotation_euler = (-d).to_track_quat('-Z', 'Y').to_euler()
for name, energy, rx, rz, col in (('key', 2.1, 50, 38, (1, 0.94, 0.86)), ('fill', 0.45, 72, -60, (0.78, 0.84, 1)),
                                  ('rim', 2.0, 62, 165, (0.7, 0.82, 1))):
    light = bpy.data.lights.new(name, 'SUN')
    light.energy, light.color, light.angle = energy, col, math.radians(20)
    o = bpy.data.objects.new(name, light)
    o.rotation_euler = (math.radians(rx), 0, math.radians(rz))
    sc.collection.objects.link(o)
sc.world = bpy.data.worlds.new('w')
sc.world.use_nodes = True
bg = next(n for n in sc.world.node_tree.nodes if n.type == 'BACKGROUND')
bg.inputs['Color'].default_value = (0.55, 0.56, 0.62, 1)
bg.inputs['Strength'].default_value = 0.42
sc.render.film_transparent = True
sc.view_settings.view_transform = 'Standard'
sc.render.resolution_x = sc.render.resolution_y = 600
sc.render.image_settings.file_format = 'PNG'
sc.render.image_settings.color_mode = 'RGBA'
sc.render.filepath = out
bpy.ops.render.render(write_still=True)
print('rendered', out)
