"""MERIDIAN Round 127: The Conductor mesh part set.

Run (from the repo root):
    tools/blender/blender-4.2.9-windows-x64/blender.exe -b -P blender/conductor_assets.py

Builds 14 compact-rig mesh parts in studs (feet at Z=0, facing -Y in Blender),
writes exports/conductor/Mrd_Conductor.glb, a Cycles preview render and
exports/conductor/conductor_meta.json. The rig joints live in BossData.luau;
this file only models the body pieces at their rest-pose world positions.

Palette: enamel #0F384C coat, deep navy hat, ivory shirt, pale still face,
white gloves, charcoal trousers, gold #FFC857 only on the baton and watch
chain. Cold blue rim comes from one client Highlight plus the baton light.
"""

import json
import math
import os

import bpy
from mathutils import Vector

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "exports", "conductor")
os.makedirs(OUT, exist_ok=True)


def srgb(hex_value):
    value = hex_value.lstrip("#")
    r, g, b = (int(value[i : i + 2], 16) for i in (0, 2, 4))
    return (r / 255.0, g / 255.0, b / 255.0, 1.0)


PALETTE = {
    "Coat": ("#0F384C", 0.02, 0.38, 0.0),
    "Hat": ("#0A1522", 0.02, 0.46, 0.0),
    "Shirt": ("#E2D8C8", 0.0, 0.62, 0.0),
    "Skin": ("#E2D4BE", 0.0, 0.58, 0.0),
    "Glove": ("#EEF1F5", 0.0, 0.55, 0.0),
    "Trouser": ("#12161E", 0.0, 0.7, 0.0),
    "Gold": ("#FFC857", 0.85, 0.25, 0.0),
}


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.unit_settings.system = "NONE"
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 24
    scene.cycles.use_denoising = False
    scene.render.film_transparent = False
    return scene


def material(key):
    name = f"Conductor_{key}"
    mat = bpy.data.materials.get(name)
    if mat is not None:
        return mat
    hex_value, metallic, rough, emission = PALETTE[key]
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = srgb(hex_value)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = rough
    if emission > 0:
        bsdf.inputs["Emission Color"].default_value = srgb(hex_value)
        bsdf.inputs["Emission Strength"].default_value = emission
    return mat


def finish(obj, key):
    obj.data.materials.clear()
    obj.data.materials.append(material(key))
    return obj


def box(name, center, size, key, rot=(0.0, 0.0, 0.0), bevel=0.04, segments=2):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=center, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if bevel > 0:
        mod = obj.modifiers.new("bevel", "BEVEL")
        mod.width = min(bevel, min(size) * 0.45)
        mod.segments = segments
        mod.limit_method = "ANGLE"
        mod.angle_limit = math.radians(40)
        bpy.context.view_layer.objects.active = obj
        bpy.ops.object.modifier_apply(modifier=mod.name)
    return finish(obj, key)


def cone(name, p0, p1, r0, r1, key, sides=10, flat_y=1.0):
    a, b = Vector(p0), Vector(p1)
    d = b - a
    length = d.length
    mid = (a + b) * 0.5
    bpy.ops.mesh.primitive_cone_add(
        vertices=sides, radius1=r0, radius2=r1, depth=length, location=mid
    )
    obj = bpy.context.active_object
    obj.name = name
    obj.rotation_mode = "QUATERNION"
    obj.rotation_quaternion = Vector((0, 0, 1)).rotation_difference(d.normalized())
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    if flat_y != 1.0:
        obj.scale = (1.0, flat_y, 1.0)
        bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    return finish(obj, key)


def ball(name, center, size, key, segments=12, rings=8):
    bpy.ops.mesh.primitive_uv_sphere_add(
        segments=segments, ring_count=rings, radius=0.5, location=center
    )
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    return finish(obj, key)


def torus(name, center, major, minor, key, rot=(0.0, 0.0, 0.0), major_seg=10, minor_seg=6):
    bpy.ops.mesh.primitive_torus_add(
        major_radius=major,
        minor_radius=minor,
        major_segments=major_seg,
        minor_segments=minor_seg,
        location=center,
        rotation=rot,
    )
    obj = bpy.context.active_object
    obj.name = name
    return finish(obj, key)


def join(parts, name):
    bpy.ops.object.select_all(action="DESELECT")
    for obj in parts:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()
    obj = bpy.context.active_object
    obj.name = name
    obj.data.name = name
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.normals_make_consistent(inside=False)
    bpy.ops.object.mode_set(mode="OBJECT")
    bpy.ops.object.shade_smooth()
    try:
        bpy.ops.object.shade_auto_smooth(angle=math.radians(34))
    except Exception:
        pass
    return obj


# ------------------------------------------------------------------ body parts


def build_head():
    p = []
    # Neck and tall thin head with sculpted brow, nose, cheek and jaw planes.
    p.append(cone("neck", (0, 0.03, 4.36), (0, 0.0, 4.66), 0.15, 0.135, "Skin", 10, 0.92))
    p.append(ball("skull", (0, 0.0, 4.95), (0.54, 0.60, 0.76), "Skin", 16, 10))
    p.append(box("jaw", (0, -0.04, 4.66), (0.42, 0.46, 0.34), "Skin", bevel=0.11, segments=3))
    p.append(box("chin", (0, -0.19, 4.53), (0.22, 0.20, 0.16), "Skin", bevel=0.06))
    # High cheek planes and hollow temples.
    for s in (-1, 1):
        p.append(box(f"cheek{s}", (s * 0.17, -0.235, 4.77), (0.17, 0.15, 0.34), "Skin", rot=(0.0, 0.0, s * 0.16), bevel=0.06))
        p.append(box(f"temple{s}", (s * 0.245, -0.12, 5.02), (0.09, 0.24, 0.30), "Skin", bevel=0.045))
        p.append(ball(f"ear{s}", (s * 0.285, 0.0, 4.89), (0.08, 0.14, 0.22), "Skin", 8, 6))
        # Closed, still eyelids in the same pale skin: slim ridges, no glow.
        p.append(box(f"brow{s}", (s * 0.125, -0.292, 5.035), (0.20, 0.075, 0.055), "Skin", rot=(0.0, 0.0, s * -0.10), bevel=0.02))
        p.append(box(f"eye{s}", (s * 0.125, -0.282, 4.975), (0.15, 0.05, 0.035), "Skin", bevel=0.016))
    # Long straight nose and thin closed mouth.
    p.append(box("nose_bridge", (0, -0.315, 4.975), (0.085, 0.13, 0.34), "Skin", rot=(0.10, 0.0, 0.0), bevel=0.032))
    p.append(box("nose_tip", (0, -0.365, 4.80), (0.105, 0.13, 0.09), "Skin", bevel=0.032))
    p.append(box("mouth", (0, -0.288, 4.625), (0.22, 0.05, 0.026), "Skin", bevel=0.012))
    p.append(box("lower_lip", (0, -0.276, 4.592), (0.17, 0.045, 0.035), "Skin", bevel=0.015))
    # Strong brow line keeps the face still and readable from a phone.
    p.append(box("brow_ridge", (0, -0.275, 5.085), (0.45, 0.10, 0.075), "Skin", bevel=0.028))
    return join(p, "Cond_Head")


def build_hat():
    p = []
    # Tall conductor cap: flared crown, band, flat top and a long peak.
    p.append(cone("cap_band", (0, 0.02, 5.17), (0, 0.02, 5.35), 0.37, 0.385, "Hat", 16, 1.0))
    p.append(cone("cap_crown", (0, 0.02, 5.33), (0, 0.04, 5.68), 0.39, 0.47, "Hat", 16, 0.94))
    p.append(box("cap_top", (0, 0.04, 5.695), (0.86, 0.80, 0.10), "Hat", bevel=0.10, segments=3))
    # Piping ridges around the band and crown.
    p.append(torus("cap_seam", (0, 0.02, 5.33), 0.395, 0.028, "Hat", (0, 0, 0)))
    p.append(torus("cap_ridge", (0, 0.04, 5.60), 0.455, 0.028, "Hat", (0, 0, 0)))
    # Peak / visor, long and slightly down to shade the eyes.
    p.append(box("cap_peak", (0, -0.47, 5.19), (0.68, 0.58, 0.075), "Hat", rot=(math.radians(8), 0, 0), bevel=0.09, segments=3))
    p.append(box("cap_peak_edge", (0, -0.72, 5.145), (0.52, 0.15, 0.055), "Hat", rot=(math.radians(12), 0, 0), bevel=0.04))
    # A plain dark band knot, no gold anywhere on the hat.
    p.append(box("cap_knot", (0, -0.385, 5.25), (0.24, 0.06, 0.14), "Hat", bevel=0.025))
    return join(p, "Cond_Hat")


def build_torso():
    p = []
    # Inner shirt / waistcoat and hips: what remains when the coat comes off.
    p.append(box("waist", (0, 0, 2.86), (1.06, 0.66, 0.72), "Shirt", bevel=0.12, segments=3))
    p.append(box("chest", (0, 0, 3.58), (1.40, 0.76, 1.24), "Shirt", bevel=0.16, segments=3))
    p.append(box("upper_chest", (0, 0.01, 4.16), (1.46, 0.70, 0.34), "Shirt", bevel=0.11, segments=3))
    p.append(cone("waist_taper", (0, 0, 3.08), (0, 0, 3.30), 0.54, 0.64, "Shirt", 12, 0.66))
    # Shirt placket, collar wings and five buttons.
    p.append(box("placket", (0, -0.392, 3.62), (0.10, 0.04, 1.06), "Shirt", bevel=0.018))
    for i in range(5):
        z = 3.18 + i * 0.22
        p.append(ball(f"button{i}", (0, -0.425, z), (0.075, 0.045, 0.075), "Shirt", 8, 5))
    for s in (-1, 1):
        p.append(box(f"collar{s}", (s * 0.20, -0.16, 4.36), (0.28, 0.24, 0.14), "Shirt", rot=(0.0, s * 0.10, s * 0.35), bevel=0.045))
    # Waistcoat V seam ridges.
    for s in (-1, 1):
        p.append(box(f"vest_seam{s}", (s * 0.25, -0.394, 3.45), (0.07, 0.035, 0.86), "Shirt", rot=(0.0, s * 0.12, 0.0), bevel=0.02))
    return join(p, "Cond_Torso")


def build_coat():
    p = []
    # Back and side shell.
    p.append(box("coat_back", (0, 0.30, 3.62), (1.52, 0.28, 1.62), "Coat", bevel=0.11, segments=3))
    p.append(box("coat_back_top", (0, 0.22, 4.26), (1.70, 0.36, 0.30), "Coat", bevel=0.10, segments=3))
    for s in (-1, 1):
        p.append(box(f"coat_side{s}", (s * 0.76, 0.06, 3.62), (0.28, 0.76, 1.56), "Coat", bevel=0.09, segments=3))
        p.append(box(f"coat_front{s}", (s * 0.52, -0.33, 3.68), (0.42, 0.22, 1.40), "Coat", rot=(0.0, 0.0, s * -0.06), bevel=0.07, segments=3))
        # Shoulder cap and turned-back lapel.
        p.append(box(f"shoulder{s}", (s * 0.82, -0.02, 4.26), (0.50, 0.74, 0.24), "Coat", rot=(0.0, s * 0.10, 0.0), bevel=0.10, segments=3))
        p.append(box(f"lapel{s}", (s * 0.235, -0.455, 3.96), (0.22, 0.075, 0.82), "Coat", rot=(0.0, s * 0.22, s * 0.10), bevel=0.035))
    # High stand collar, open at the throat.
    p.append(box("collar_back", (0, 0.24, 4.53), (0.80, 0.12, 0.36), "Coat", bevel=0.045))
    for s in (-1, 1):
        p.append(box(f"collar_side{s}", (s * 0.36, 0.03, 4.51), (0.12, 0.52, 0.32), "Coat", rot=(0.0, 0.0, s * -0.18), bevel=0.04))
        p.append(box(f"collar_wing{s}", (s * 0.22, -0.30, 4.44), (0.20, 0.09, 0.30), "Coat", rot=(0.10, s * 0.20, s * 0.25), bevel=0.035))
    # Waist, flared skirt and long swallow tails.
    p.append(box("coat_waist", (0, 0.0, 2.86), (1.30, 0.76, 0.44), "Coat", bevel=0.10, segments=3))
    for s in (-1, 1):
        p.append(box(f"skirt_front{s}", (s * 0.46, -0.22, 2.02), (0.66, 0.34, 1.56), "Coat", rot=(0.0, s * -0.10, 0.0), bevel=0.09, segments=3))
        p.append(box(f"skirt_side{s}", (s * 0.80, 0.10, 1.98), (0.26, 0.70, 1.54), "Coat", rot=(0.0, s * -0.13, 0.0), bevel=0.075, segments=3))
        p.append(box(f"tail{s}", (s * 0.40, 0.50, 1.58), (0.64, 0.25, 1.80), "Coat", rot=(math.radians(-5), s * -0.06, 0.0), bevel=0.08, segments=3))
        # Two dark buttons on each front skirt.
        for j in range(2):
            p.append(ball(f"coat_button{s}_{j}", (s * 0.40, -0.405, 2.86 - j * 0.38), (0.09, 0.045, 0.09), "Coat", 8, 5))
    p.append(box("coat_hem_back", (0, 0.42, 1.20), (1.42, 0.26, 0.20), "Coat", bevel=0.07, segments=3))
    return join(p, "Cond_Coat")


def build_upper_arm(side):
    s = -1 if side == "L" else 1
    p = []
    # Shoulder ball, tailored sleeve and cuff line.
    p.append(ball(f"shoulder_{side}", (s * 0.93, 0.0, 4.23), (0.44, 0.48, 0.44), "Coat", 12, 8))
    p.append(cone(f"sleeve_{side}", (s * 0.94, 0.0, 4.18), (s * 1.00, 0.0, 3.36), 0.215, 0.175, "Coat", 10, 0.94))
    p.append(torus(f"cuff_{side}", (s * 1.00, 0.0, 3.35), 0.175, 0.035, "Coat", (0, 0, 0), 10, 5))
    return join(p, f"Cond_Arm{side}Upper")


def build_lower_arm(side):
    s = -1 if side == "L" else 1
    p = []
    p.append(cone(f"forearm_{side}", (s * 1.00, 0.0, 3.34), (s * 1.00, -0.02, 2.52), 0.165, 0.135, "Coat", 10, 0.94))
    p.append(torus(f"wrist_cuff_{side}", (s * 1.00, -0.02, 2.51), 0.145, 0.035, "Coat", (0, 0, 0), 10, 5))
    return join(p, f"Cond_Arm{side}Lower")


def build_glove(side):
    s = -1 if side == "L" else 1
    p = []
    # White glove: palm, knuckles, thumb and four slim fingers.
    p.append(ball(f"palm_{side}", (s * 1.00, -0.03, 2.35), (0.26, 0.30, 0.34), "Glove", 10, 7))
    p.append(box(f"cuff_{side}", (s * 1.00, -0.02, 2.47), (0.24, 0.25, 0.12), "Glove", bevel=0.04))
    for i in range(4):
        x = s * 1.00 + (i - 1.5) * 0.052
        p.append(cone(f"finger_{side}{i}", (x, -0.045, 2.23), (x, -0.075, 2.08 + abs(i - 1.5) * 0.025), 0.036, 0.028, "Glove", 6))
    p.append(cone(f"thumb_{side}", (s * 1.00 - s * 0.09, -0.10, 2.35), (s * 1.00 - s * 0.17, -0.16, 2.22), 0.045, 0.032, "Glove", 6))
    return join(p, f"Cond_Glove{side}")


def build_baton():
    p = []
    # Held in the right glove: turned grip, tapered gold shaft, ferrule tip.
    p.append(cone("grip", (1.00, -0.06, 2.38), (1.00, -0.08, 2.10), 0.052, 0.046, "Gold", 10))
    p.append(torus("grip_collar", (1.00, -0.08, 2.10), 0.055, 0.022, "Gold"))
    p.append(cone("shaft", (1.00, -0.08, 2.10), (1.00, -0.10, 1.04), 0.040, 0.022, "Gold", 10))
    p.append(cone("tip", (1.00, -0.10, 1.04), (1.00, -0.105, 0.90), 0.026, 0.004, "Gold", 10))
    p.append(torus("shaft_ring", (1.00, -0.085, 1.72), 0.042, 0.016, "Gold"))
    return join(p, "Cond_Baton")


def build_watch_chain():
    p = []
    # Gold chain: split curve from the left button across the waistcoat to the
    # right pocket, plus a small hunter watch case and crown.
    points = [
        (-0.26, -0.425, 4.02),
        (-0.17, -0.445, 3.88),
        (-0.04, -0.455, 3.73),
        (0.10, -0.462, 3.63),
        (0.24, -0.452, 3.56),
        (0.38, -0.426, 3.50),
    ]
    for i in range(len(points) - 1):
        a, b = points[i], points[i + 1]
        mid = ((a[0] + b[0]) * 0.5, (a[1] + b[1]) * 0.5, (a[2] + b[2]) * 0.5)
        seg = Vector(b) - Vector(a)
        angle = math.atan2(seg.x, -seg.z)
        p.append(torus(f"link{i}", mid, 0.050, 0.017, "Gold", (math.radians(90), angle, 0), 8, 4))
    p.append(ball("watch_case", (0.43, -0.425, 3.42), (0.22, 0.075, 0.24), "Gold", 12, 8))
    p.append(torus("watch_bezel", (0.43, -0.462, 3.42), 0.088, 0.018, "Gold", (math.radians(90), 0, 0), 10, 4))
    p.append(ball("watch_crown", (0.43, -0.435, 3.56), (0.055, 0.06, 0.06), "Gold", 8, 5))
    return join(p, "Cond_WatchChain")


def build_leg(side):
    s = -1 if side == "L" else 1
    p = []
    # Slim trousers with a crease and a pointed dress shoe.
    p.append(cone(f"thigh_{side}", (s * 0.36, 0.0, 2.72), (s * 0.37, -0.02, 1.62), 0.27, 0.20, "Trouser", 10, 0.86))
    p.append(cone(f"shin_{side}", (s * 0.37, -0.02, 1.62), (s * 0.38, 0.0, 0.34), 0.195, 0.135, "Trouser", 10, 0.86))
    p.append(torus(f"trouser_cuff_{side}", (s * 0.38, 0.0, 0.33), 0.145, 0.032, "Trouser", (0, 0, 0), 10, 5))
    p.append(box(f"shoe_{side}", (s * 0.38, -0.20, 0.16), (0.34, 0.72, 0.26), "Trouser", rot=(math.radians(-3), 0, 0), bevel=0.10, segments=3))
    p.append(box(f"toe_{side}", (s * 0.38, -0.56, 0.12), (0.26, 0.24, 0.17), "Trouser", bevel=0.07, segments=3))
    p.append(box(f"heel_{side}", (s * 0.38, 0.18, 0.07), (0.28, 0.18, 0.14), "Trouser", bevel=0.04))
    p.append(box(f"crease_{side}", (s * 0.38, -0.185, 1.52), (0.035, 0.04, 2.05), "Trouser", bevel=0.012))
    return join(p, f"Cond_Leg{side}")


# Rest-pose joint anchors in Blender world coordinates (feet on Z=0, facing -Y).
# The runtime rig in BossData.luau uses the same relative offsets.
JOINTS = {
    "Root": (0.0, 0.0, 0.0),
    "Torso": (0.0, 0.0, 2.80),
    "Head": (0.0, 0.0, 4.44),
    "Hat": (0.0, 0.0, 5.18),
    "ArmLUpper": (-0.93, 0.0, 4.23),
    "ArmLLower": (-1.00, 0.0, 3.34),
    "GloveL": (-1.00, -0.02, 2.47),
    "ArmRUpper": (0.93, 0.0, 4.23),
    "ArmRLower": (1.00, 0.0, 3.34),
    "GloveR": (1.00, -0.02, 2.47),
    "Baton": (1.00, -0.05, 2.42),
    "LegL": (-0.36, 0.0, 2.72),
    "LegR": (0.36, 0.0, 2.72),
    "Coat": (0.0, 0.0, 2.80),
    "WatchChain": (0.0, 0.0, 2.80),
}


def build_all():
    return [
        ("Cond_Head", "Head", build_head()),
        ("Cond_Hat", "Hat", build_hat()),
        ("Cond_Torso", "Torso", build_torso()),
        ("Cond_Coat", "Coat", build_coat()),
        ("Cond_ArmLUpper", "ArmLUpper", build_upper_arm("L")),
        ("Cond_ArmLLower", "ArmLLower", build_lower_arm("L")),
        ("Cond_GloveL", "GloveL", build_glove("L")),
        ("Cond_ArmRUpper", "ArmRUpper", build_upper_arm("R")),
        ("Cond_ArmRLower", "ArmRLower", build_lower_arm("R")),
        ("Cond_GloveR", "GloveR", build_glove("R")),
        ("Cond_Baton", "Baton", build_baton()),
        ("Cond_WatchChain", "WatchChain", build_watch_chain()),
        ("Cond_LegL", "LegL", build_leg("L")),
        ("Cond_LegR", "LegR", build_leg("R")),
    ]


def export_all(objs):
    bpy.ops.object.select_all(action="DESELECT")
    for obj, _, _ in objs:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objs[0][0]
    path = os.path.join(OUT, "Mrd_Conductor.glb")
    bpy.ops.export_scene.gltf(
        filepath=path,
        export_format="GLB",
        use_selection=True,
        export_apply=True,
        export_yup=True,
        export_materials="EXPORT",
        export_image_format="AUTO",
    )
    return path


def meta_for(objs):
    meta = {"units": "studs", "front": "-Y", "parts": [], "joints": JOINTS}
    total_tris = 0
    for obj, joint, _ in objs:
        corners = [obj.matrix_world @ Vector(c) for c in obj.bound_box]
        mn = Vector((min(c.x for c in corners), min(c.y for c in corners), min(c.z for c in corners)))
        mx = Vector((max(c.x for c in corners), max(c.y for c in corners), max(c.z for c in corners)))
        center = (mn + mx) * 0.5
        dims = mx - mn
        tris = sum(len(p.vertices) - 2 for p in obj.data.polygons)
        total_tris += tris
        j = Vector(JOINTS[joint])
        meta["parts"].append(
            {
                "name": obj.name,
                "joint": joint,
                "center": [round(center.x, 4), round(center.y, 4), round(center.z, 4)],
                "centerFromJoint": [round(center.x - j.x, 4), round(center.y - j.y, 4), round(center.z - j.z, 4)],
                "dims": [round(dims.x, 3), round(dims.y, 3), round(dims.z, 3)],
                "tris": tris,
                "material": obj.data.materials[0].name.replace("Conductor_", ""),
            }
        )
    meta["totalTris"] = total_tris
    with open(os.path.join(OUT, "conductor_meta.json"), "w", encoding="utf-8") as f:
        json.dump(meta, f, indent=2)
    return meta


def add_area(name, loc, energy, color, size=4.0):
    data = bpy.data.lights.new(name, "AREA")
    data.energy = energy
    data.color = color
    data.shape = "DISK"
    data.size = size
    obj = bpy.data.objects.new(name, data)
    obj.location = loc
    bpy.context.collection.objects.link(obj)
    direction = Vector((0, 0, 3.1)) - Vector(loc)
    obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    return obj


def render_preview(scene):
    # Dark cold stage, key from the front-right and a cold blue rim from behind.
    stage = box("PreviewFloor", (0, 0, -0.09), (18, 18, 0.18), "Hat", bevel=0.02)
    bpy.ops.mesh.primitive_plane_add(size=40, location=(0, 0, -0.19))
    floor = bpy.context.active_object
    mat = bpy.data.materials.new("PreviewBackdrop")
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = srgb("#05080F")
    bsdf.inputs["Roughness"].default_value = 0.7
    floor.data.materials.append(mat)
    stage.hide_render = True
    add_area("Key", (5.5, -6.5, 7.5), 520, (0.72, 0.82, 1.0), 5.0)
    add_area("RimCold", (-5.0, 4.5, 6.2), 880, (0.32, 0.62, 1.0), 4.0)
    add_area("RimCold2", (5.2, 4.0, 4.8), 500, (0.32, 0.62, 1.0), 3.5)
    add_area("Fill", (-3.5, -4.0, 2.8), 70, (0.55, 0.68, 0.85), 5.0)
    cam_data = bpy.data.cameras.new("PreviewCam")
    cam_data.lens = 62
    cam = bpy.data.objects.new("PreviewCam", cam_data)
    cam.location = (4.6, -9.8, 3.55)
    bpy.context.collection.objects.link(cam)
    target = Vector((0, 0, 2.95))
    cam.rotation_euler = (target - Vector(cam.location)).to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam
    world = bpy.data.worlds.new("PreviewWorld")
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = srgb("#05080F")
    bg.inputs["Strength"].default_value = 0.35
    scene.world = world
    scene.render.resolution_x = 720
    scene.render.resolution_y = 900
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.filepath = os.path.join(OUT, "conductor_render.png")
    bpy.ops.render.render(write_still=True)


def main():
    scene = reset()
    built = build_all()
    objs = [(obj, joint, name) for name, joint, obj in built]
    meta = meta_for(objs)
    for part in meta["parts"]:
        print(
            f"PART {part['name']}: {part['dims'][0]:.2f} x {part['dims'][1]:.2f} x {part['dims'][2]:.2f} "
            f"studs, {part['tris']} tris, {part['material']}"
        )
    print(f"TOTAL {len(meta['parts'])} parts, {meta['totalTris']} triangles")
    glb = export_all(objs)
    print("EXPORTED", glb)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "Mrd_Conductor.blend"))
    render_preview(scene)
    print("RENDERED", os.path.join(OUT, "conductor_render.png"))


main()
