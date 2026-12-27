"""Meridian cutscene v8 hero assets, built and baked headless in Blender 4.2.x.

Run:
    tools/blender/blender-4.2.9-windows-x64/blender.exe -b -P blender/v8_assets.py

Output: exports/cutscene/v8/<Name>.glb, each with baked base colour, normal,
roughness and AO maps embedded (albedo = base colour times AO). Import each GLB
in Studio through Home > Import, then commit the rbxmx next to GiantHead.rbxmx.

Units are studs. Blender Z is up, the asset faces -Y. Origin is the base centre
so the mesh drops onto the existing pivot of each cutscene set piece.
"""

import math
import os
import sys

import bpy
import bmesh
from mathutils import Vector

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "exports", "cutscene", "v8")
os.makedirs(OUT, exist_ok=True)


# ---------------------------------------------------------------- helpers


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 12
    scene.cycles.use_denoising = False
    scene.render.bake.margin = 6
    scene.render.bake.use_clear = True
    return scene


def apply_mods(obj):
    bpy.context.view_layer.objects.active = obj
    for m in list(obj.modifiers):
        bpy.ops.object.modifier_apply(modifier=m.name)


def add_cube(name, loc, size, rot=(0, 0, 0), bevel=0.0, seg=2):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc, rotation=rot)
    o = bpy.context.active_object
    o.name = name
    o.scale = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if bevel > 0:
        m = o.modifiers.new("bev", "BEVEL")
        m.width = bevel
        m.segments = seg
        m.limit_method = "ANGLE"
        m.angle_limit = math.radians(35)
        apply_mods(o)
    return o


def add_sphere(name, loc, size, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=20, ring_count=12, radius=0.5, location=loc, rotation=rot)
    o = bpy.context.active_object
    o.name = name
    o.scale = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    return o


def add_between(name, p0, p1, r0, r1, sides=10):
    """Cone or cylinder from p0 to p1."""
    a, b = Vector(p0), Vector(p1)
    d = b - a
    length = d.length
    mid = (a + b) * 0.5
    bpy.ops.mesh.primitive_cone_add(vertices=sides, radius1=r0, radius2=r1, depth=length, location=mid)
    o = bpy.context.active_object
    o.name = name
    o.rotation_mode = "QUATERNION"
    o.rotation_quaternion = Vector((0, 0, 1)).rotation_difference(d.normalized())
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    return o


def add_tube(name, points, radius, sides=8):
    """A chain of tapered segments along points (hanging cables)."""
    parts = []
    for i in range(len(points) - 1):
        parts.append(add_between(f"{name}_{i}", points[i], points[i + 1], radius, radius * 0.92, sides))
    return parts


def join(objs, name):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    obj = bpy.context.active_object
    obj.name = name
    obj.data.name = name
    return obj


# ---------------------------------------------------------------- assets


def build_giant_body():
    objs = []
    # Hips and hunched torso.
    objs.append(add_cube("hips", (0, 0, 9), (46, 30, 26), bevel=3.5))
    objs.append(add_cube("torso", (0, 2, 40), (52, 34, 46), rot=(math.radians(-10), 0, 0), bevel=6))
    objs.append(add_cube("chest", (0, -10, 58), (40, 20, 30), rot=(math.radians(-14), 0, 0), bevel=6))
    objs.append(add_between("neck", (0, 4, 74), (0, 0, 96), 12, 9, 14))
    # Hunched shoulders: big rounded humps and pauldron plates.
    for s in (-1, 1):
        objs.append(add_sphere("shoulder", (s * 31, 2, 68), (32, 36, 34)))
        objs.append(add_cube("pauldron", (s * 34, 4, 84), (26, 26, 8), rot=(0, math.radians(-s * 26), 0), bevel=3))
        # Long arms: shoulder -> elbow (down and out) -> wrist (up and out) -> claws.
        sh = Vector((s * 36, 4, 64))
        el = Vector((s * 62, 8, 42))
        wr = Vector((s * 74, -2, 84))
        objs.append(add_between("upper_arm", sh, el, 11, 8, 12))
        objs.append(add_sphere("elbow", el, (17, 17, 17)))
        objs.append(add_between("forearm", el, wr, 8, 5.5, 12))
        objs.append(add_sphere("wrist", wr, (12, 12, 12)))
        for k in range(4):
            spread = (k - 1.5) * 0.22
            tip = wr + Vector((s * (6 + k * 1.2), spread * 18, 20 + (2 - abs(k - 1.5)) * 5))
            objs.append(add_between("claw", wr + Vector((0, spread * 5, 2)), tip, 2.6, 0.2, 8))
            objs.append(add_between("claw2", wr + Vector((0, spread * 5, 2)), wr + Vector((-s * 4, spread * 12, 10)), 1.6, 0.2, 6))
        # Shoulder spike blades.
        for k, (dx, dz, h) in enumerate(((-8, 6, 26), (2, 10, 32), (10, 4, 20))):
            base = Vector((s * (26 + dx), 10, 78 + dz))
            tip = base + Vector((s * (6 + k * 3), 14, h))
            objs.append(add_between("sh_spike", base, tip, 3.2, 0.25, 8))
        # Hanging cables from the shoulder and the rib ends.
        objs.extend(add_tube("cable_a", [(s * 30, -6, 70), (s * 34, -10, 54), (s * 31, -12, 36), (s * 27, -12, 22)], 0.9))
        objs.extend(add_tube("cable_b", [(s * 38, 2, 58), (s * 43, -2, 44), (s * 40, -6, 30), (s * 36, -6, 18)], 0.7))
        objs.extend(add_tube("cable_c", [(s * 24, -14, 46), (s * 22, -18, 34), (s * 16, -18, 24)], 0.6))
    # Ribcage: five rib pairs across the chest plus a sternum keel.
    for r in range(5):
        z = 30 + r * 8
        half = 24 - r * 1.6
        for s in (-1, 1):
            a = Vector((s * (half + 2), -10 - r * 0.6, z + 3.5))
            b = Vector((s * half * 0.45, -20 - r * 0.8, z - 1.0))
            c = Vector((0, -21 - r * 0.8, z - 3.0))
            objs.append(add_between("rib", a, b, 2.8, 2.4, 8))
            objs.append(add_between("rib", b, c, 2.4, 2.0, 8))
    objs.append(add_cube("sternum", (0, -20, 46), (6, 5, 40), rot=(math.radians(-8), 0, 0), bevel=1.6))
    # Spine ridge fins and back plates.
    for i in range(6):
        z = 34 + i * 9
        y = 16 + i * 1.2
        h = 24 - i * 2.4
        objs.append(add_between("back_fin", (0, y, z), (0, y + 16, z + h), 3.2, 0.3, 8))
    for s in (-1, 1):
        objs.append(add_cube("back_plate", (s * 16, 15, 50), (22, 6, 30), rot=(math.radians(8), 0, math.radians(-s * 14)), bevel=2))
    # Crown of thin spikes behind the neck, fanned like a broken halo.
    for i in range(11):
        a = math.radians(-78 + i * 15.6)
        base = Vector((math.sin(a) * 24, 8 + abs(math.sin(a)) * 4, 84 - abs(math.cos(a)) * 6))
        dirv = Vector((math.sin(a) * 0.55, 0.42, math.cos(a) * 0.5 + 0.5)).normalized()
        length = 20 + (5 - abs(i - 5)) * 3.4
        objs.append(add_between("crown", base, base + dirv * length, 2.2, 0.15, 7))
    return join(objs, "Mrd_GiantBody")


def build_fin():
    objs = []
    # Profile in (z, y): leading edge rises from the waterline, swept tip, concave back.
    prof = [
        (-9.0, -0.6), (-8.4, 2.0), (-6.6, 6.5), (-4.6, 10.6), (-2.6, 14.2),
        (-0.8, 16.4), (0.6, 15.0), (1.6, 11.8), (3.4, 8.2), (5.8, 4.6),
        (8.6, 1.6), (10.2, -0.6),
    ]
    bm = bmesh.new()
    half = 1.6
    top = {}
    for x in (-half, half):
        ring = [bm.verts.new((x, z, y)) for (z, y) in prof]
        top[x] = ring
    left, right = top[-half], top[half]
    for i in range(len(prof)):
        j = (i + 1) % len(prof)
        bm.faces.new((left[i], left[j], right[j], right[i]))
    bm.faces.new(left[::-1])
    bm.faces.new(right)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for v in bm.verts:
        t = max(0.0, min(1.0, v.co.z / 16.4))
        v.co.x *= (1.0 - 0.82 * t ** 0.8)
    mesh = bpy.data.meshes.new("fin_blade")
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new("fin_blade", mesh)
    bpy.context.collection.objects.link(obj)
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    m = obj.modifiers.new("bev", "BEVEL")
    m.width = 0.28
    m.segments = 2
    m.limit_method = "ANGLE"
    m.angle_limit = math.radians(30)
    apply_mods(obj)
    objs.append(obj)
    # Base collar where the fin breaks the surface, and two trailing notches.
    objs.append(add_cube("collar", (0, 0.2, -0.4), (3.6, 19.6, 1.4), bevel=0.4))
    for k, (z, y) in enumerate(((2.6, 5.6), (5.0, 2.6))):
        objs.append(add_between("notch", (0, z, y), (0, z + 1.6, y + 2.2), 1.1, 0.2, 6))
    objs.append(add_between("ridge", (0, -6.0, 1.0), (0, -1.2, 13.6), 0.5, 0.18, 6))
    return join(objs, "Mrd_MonsterFin")


def build_platform_lamp():
    objs = []
    objs.append(add_cube("base", (0, 0, 0.6), (2.6, 2.6, 1.2), bevel=0.4))
    objs.append(add_between("post", (0, 0, 1.0), (0, 0, 6.6), 0.42, 0.32, 10))
    objs.append(add_sphere("knuckle", (0, 0, 6.7), (1.1, 1.1, 1.1)))
    # Gooseneck arm toward -Y.
    pts = [(0, 0, 6.8), (0, -0.9, 8.0), (0, -2.4, 8.5), (0, -4.0, 8.3)]
    for i in range(len(pts) - 1):
        objs.append(add_between("arm", pts[i], pts[i + 1], 0.3, 0.26, 8))
    # Lantern: flared cap, glass cage with bars, finial.
    objs.append(add_cube("cap", (0, -4.1, 8.25), (1.5, 2.0, 0.5), bevel=0.25))
    objs.append(add_between("cap_top", (0, -4.1, 8.4), (0, -4.1, 9.2), 0.9, 0.15, 8))
    objs.append(add_cube("lantern", (0, -4.1, 7.55), (1.3, 1.7, 1.2), bevel=0.18))
    for sx in (-1, 1):
        for sy in (-1, 1):
            objs.append(add_between("bar", (sx * 0.62, -4.1 + sy * 0.82, 6.95), (sx * 0.62, -4.1 + sy * 0.82, 8.15), 0.09, 0.09, 6))
    objs.append(add_cube("lantern_base", (0, -4.1, 6.9), (1.45, 1.85, 0.25), bevel=0.1))
    objs.append(add_between("finial", (0, -4.1, 9.1), (0, -4.1, 9.7), 0.22, 0.04, 6))
    return join(objs, "Mrd_PlatformLamp")


def build_clock_tower_top():
    objs = []
    objs.append(add_cube("crown", (0, 0, 3.0), (14, 14, 6), bevel=0.6))
    objs.append(add_cube("cornice", (0, 0, 6.3), (16, 16, 0.9), bevel=0.35))
    for k in range(4):
        a = k * math.pi * 0.5
        nx, ny = math.sin(a), -math.cos(a)
        # Clock casing and face on each side.
        objs.append(add_between("clock_case", (nx * 6.8, ny * 6.8, 3.4), (nx * 7.9, ny * 7.9, 3.4), 3.4, 3.2, 20))
        objs.append(add_between("clock_ring", (nx * 7.9, ny * 7.9, 3.4), (nx * 8.3, ny * 8.3, 3.4), 2.9, 2.6, 20))
    # Stepped roof, lantern and finial.
    objs.append(add_between("roof", (0, 0, 6.7), (0, 0, 13.2), 10.6, 1.2, 4))
    objs.append(add_cube("lantern", (0, 0, 13.6), (2.4, 2.4, 1.8), rot=(0, 0, math.radians(45)), bevel=0.2))
    objs.append(add_between("spire", (0, 0, 14.4), (0, 0, 22.5), 1.0, 0.1, 8))
    objs.append(add_sphere("orb", (0, 0, 17.2), (1.6, 1.6, 1.6)))
    objs.append(add_between("vane_rod", (0, 0, 20.4), (0, 0, 21.4), 0.16, 0.16, 6))
    objs.append(add_between("vane_arm", (-2.4, 0, 20.9), (2.4, 0, 20.9), 0.14, 0.14, 6))
    objs.append(add_cube("vane_fletch", (-1.9, 0, 20.9), (1.1, 0.12, 1.0), bevel=0.05))
    return join(objs, "Mrd_ClockTowerTop")


def build_train_carriage():
    # Car body: 54 long (x), 11.8 wide (y), 9.6 tall (z, origin at the car floor).
    body = add_cube("shell", (0, 0, 4.8), (54, 11.8, 9.6), bevel=0.5)
    cutters = []
    for side in (-1, 1):
        for off in (-18, -6, 6, 18):
            cutters.append(add_cube("cut", (off, side * 5.9, 4.4), (8.4, 2.0, 4.4)))
    for c in cutters:
        m = body.modifiers.new("cut", "BOOLEAN")
        m.operation = "DIFFERENCE"
        m.object = c
    apply_mods(body)
    for c in cutters:
        bpy.data.objects.remove(c, do_unlink=True)
    objs = [body]
    # Raised window frames, roof curve, skirts and the end door frame.
    for side in (-1, 1):
        for off in (-18, -6, 6, 18):
            for dz in (-2.5, 2.5):
                objs.append(add_cube("frame_h", (off, side * 5.78, 4.4 + dz), (9.0, 0.5, 0.6), bevel=0.15))
            for dx in (-4.5, 4.5):
                objs.append(add_cube("frame_v", (off + dx, side * 5.78, 4.4), (0.6, 0.5, 5.6), bevel=0.15))
        objs.append(add_cube("stripe", (0, side * 5.92, 1.2), (54, 0.25, 1.1), bevel=0.1))
        objs.append(add_cube("skirt", (0, side * 5.9, 0.15), (54, 0.3, 0.9), bevel=0.1))
    objs.append(add_cube("roof", (0, 0, 9.95), (53, 11.0, 0.7), bevel=0.3))
    for vy in (-3.2, 0, 3.2):
        objs.append(add_cube("roof_vent", (0, vy, 10.45), (4.4, 1.4, 0.5), bevel=0.15))
    # Door frame at the +X end, proud of the end wall.
    for dy in (-2.3, 2.3):
        objs.append(add_cube("door_post", (27.25, dy, 4.3), (0.9, 0.8, 8.2), bevel=0.2))
    objs.append(add_cube("door_lintel", (27.25, 0, 8.5), (1.1, 5.6, 0.9), bevel=0.2))
    objs.append(add_cube("door_sill", (27.25, 0, 0.4), (1.3, 5.6, 0.5), bevel=0.15))
    objs.append(add_cube("door_step", (28.6, 0, -0.6), (2.2, 5.0, 0.4), bevel=0.12))
    return join(objs, "Mrd_TrainCarriage")


# ---------------------------------------------------------------- bake + export


def bake_maps(obj, name, res, base_a, base_b, rust_a, rust_b, rough_lo, rough_hi):
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj

    # UVs.
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(62), island_margin=0.012)
    bpy.ops.object.mode_set(mode="OBJECT")

    # Source material: two-tone noise with rust patches and a bump for the normal bake.
    mat = bpy.data.materials.new("bake_src")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    tex = nt.nodes.new("ShaderNodeTexCoord")
    noise = nt.nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = 0.11
    noise.inputs["Detail"].default_value = 8.0
    noise.inputs["Roughness"].default_value = 0.62
    nt.links.new(tex.outputs["Object"], noise.inputs["Vector"])
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.38
    ramp.color_ramp.elements[0].color = (*base_a, 1)
    ramp.color_ramp.elements[1].position = 0.66
    ramp.color_ramp.elements[1].color = (*base_b, 1)
    nt.links.new(noise.outputs["Fac"], ramp.inputs["Fac"])
    rust_noise = nt.nodes.new("ShaderNodeTexNoise")
    rust_noise.inputs["Scale"].default_value = 0.34
    rust_noise.inputs["Detail"].default_value = 6.0
    nt.links.new(tex.outputs["Object"], rust_noise.inputs["Vector"])
    rust_ramp = nt.nodes.new("ShaderNodeValToRGB")
    rust_ramp.color_ramp.elements[0].position = 0.56
    rust_ramp.color_ramp.elements[0].color = (0, 0, 0, 1)
    rust_ramp.color_ramp.elements[1].position = 0.74
    rust_ramp.color_ramp.elements[1].color = (1, 1, 1, 1)
    nt.links.new(rust_noise.outputs["Fac"], rust_ramp.inputs["Fac"])
    mix = nt.nodes.new("ShaderNodeMixRGB")
    mix.inputs["Color2"].default_value = (*rust_a, 1)
    nt.links.new(rust_ramp.outputs["Color"], mix.inputs["Fac"])
    nt.links.new(ramp.outputs["Color"], mix.inputs["Color1"])
    nt.links.new(mix.outputs["Color"], bsdf.inputs["Base Color"])
    rmap = nt.nodes.new("ShaderNodeValToRGB")
    rmap.color_ramp.elements[0].position = 0.35
    rmap.color_ramp.elements[0].color = (rough_lo, rough_lo, rough_lo, 1)
    rmap.color_ramp.elements[1].position = 0.7
    rmap.color_ramp.elements[1].color = (rough_hi, rough_hi, rough_hi, 1)
    nt.links.new(noise.outputs["Fac"], rmap.inputs["Fac"])
    nt.links.new(rmap.outputs["Color"], bsdf.inputs["Roughness"])
    bump_noise = nt.nodes.new("ShaderNodeTexNoise")
    bump_noise.inputs["Scale"].default_value = 0.9
    bump_noise.inputs["Detail"].default_value = 5.0
    nt.links.new(tex.outputs["Object"], bump_noise.inputs["Vector"])
    bump = nt.nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.35
    bump.inputs["Distance"].default_value = 0.6
    nt.links.new(bump_noise.outputs["Fac"], bump.inputs["Height"])
    nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    obj.data.materials.clear()
    obj.data.materials.append(mat)

    # Bake into images.
    def new_img(label):
        img = bpy.data.images.new(f"{name}_{label}", res, res, alpha=False)
        img.colorspace_settings.name = "Non-Color" if label != "albedo" else "sRGB"
        node = nt.nodes.new("ShaderNodeTexImage")
        node.image = img
        nt.nodes.active = node
        for n in nt.nodes:
            n.select = False
        node.select = True
        return img

    scene = bpy.context.scene
    maps = {}
    for label, kind in (("ao", "AO"), ("normal", "NORMAL"), ("rough", "ROUGHNESS"), ("albedo", "DIFFUSE")):
        img = new_img(label)
        if kind == "DIFFUSE":
            scene.render.bake.use_pass_direct = False
            scene.render.bake.use_pass_indirect = False
            scene.render.bake.use_pass_color = True
        else:
            scene.render.bake.use_pass_direct = True
            scene.render.bake.use_pass_indirect = True
            scene.render.bake.use_pass_color = True
        bpy.ops.object.bake(type=kind, margin=6)
        img.pack()
        maps[label] = img
    return mat, maps


def final_material(obj, name, maps):
    mat = bpy.data.materials.new(f"{name}_final")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    # Albedo = base colour times AO.
    base = nt.nodes.new("ShaderNodeTexImage")
    base.image = maps["albedo"]
    ao = nt.nodes.new("ShaderNodeTexImage")
    ao.image = maps["ao"]
    mul = nt.nodes.new("ShaderNodeMixRGB")
    mul.blend_type = "MULTIPLY"
    mul.inputs["Fac"].default_value = 0.85
    nt.links.new(base.outputs["Color"], mul.inputs["Color1"])
    nt.links.new(ao.outputs["Color"], mul.inputs["Color2"])
    nt.links.new(mul.outputs["Color"], bsdf.inputs["Base Color"])
    rough = nt.nodes.new("ShaderNodeTexImage")
    rough.image = maps["rough"]
    nt.links.new(rough.outputs["Color"], bsdf.inputs["Roughness"])
    bsdf.inputs["Metallic"].default_value = 0.0
    nrm = nt.nodes.new("ShaderNodeTexImage")
    nrm.image = maps["normal"]
    nmap = nt.nodes.new("ShaderNodeNormalMap")
    nmap.inputs["Strength"].default_value = 1.0
    nt.links.new(nrm.outputs["Color"], nmap.inputs["Color"])
    nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])
    obj.data.materials.clear()
    obj.data.materials.append(mat)
    return mat


def smooth_and_export(obj, name):
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.shade_smooth()
    try:
        bpy.ops.object.shade_auto_smooth(angle=math.radians(38))
    except Exception as exc:  # pragma: no cover - operator name differs by build
        print("auto smooth skipped:", exc)
    path = os.path.join(OUT, f"{name}.glb")
    bpy.ops.export_scene.gltf(
        filepath=path,
        export_format="GLB",
        use_selection=True,
        export_apply=True,
        export_yup=True,
        export_materials="EXPORT",
        export_image_format="AUTO",
    )
    dims = obj.dimensions
    tris = sum(len(p.vertices) - 2 for p in obj.data.polygons)
    print(f"EXPORTED {name}: {dims.x:.1f} x {dims.y:.1f} x {dims.z:.1f} studs, {tris} tris -> {path}")
    return path


SPECS = {
    "Mrd_GiantBody": (build_giant_body, 512, (0.012, 0.02, 0.035), (0.055, 0.085, 0.13), (0.16, 0.09, 0.05), 0.28, 0.72),
    "Mrd_MonsterFin": (build_fin, 512, (0.01, 0.016, 0.03), (0.04, 0.07, 0.11), (0.12, 0.08, 0.05), 0.18, 0.55),
    "Mrd_PlatformLamp": (build_platform_lamp, 256, (0.045, 0.055, 0.075), (0.13, 0.15, 0.19), (0.30, 0.16, 0.07), 0.22, 0.66),
    "Mrd_ClockTowerTop": (build_clock_tower_top, 256, (0.06, 0.07, 0.09), (0.16, 0.18, 0.22), (0.32, 0.18, 0.08), 0.3, 0.7),
    "Mrd_TrainCarriage": (build_train_carriage, 512, (0.035, 0.04, 0.055), (0.10, 0.12, 0.16), (0.30, 0.15, 0.07), 0.2, 0.6),
}


def main():
    want = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    for name, (builder, res, base_a, base_b, rust, rlo, rhi) in SPECS.items():
        if want and name not in want:
            continue
        reset()
        obj = builder()
        _, maps = bake_maps(obj, name, res, base_a, base_b, rust, rust, rlo, rhi)
        final_material(obj, name, maps)
        smooth_and_export(obj, name)
    print("ALL DONE")


main()
