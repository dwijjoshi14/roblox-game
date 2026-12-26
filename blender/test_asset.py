"""Headless test for the Blender pipeline.

    scripts/blender.sh -b --factory-startup --python blender/test_asset.py

Builds a small probe mesh from primitives, exports GLB + OBJ + FBX to
exports/blender_test/, and renders one frame with Cycles (CPU).
"""

from __future__ import annotations

import os
import sys

import bpy

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import export_for_roblox as rx  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "exports", "blender_test")


def mat(name: str, color: tuple[float, float, float], metallic: float = 0.0, emission: float = 0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Metallic"].default_value = metallic
    if emission > 0:
        bsdf.inputs["Emission Color"].default_value = (*color, 1.0)
        bsdf.inputs["Emission Strength"].default_value = emission
    return m


def build_probe():
    # Roblox guide: Unit System None means 1 Blender unit = 1 stud.
    bpy.context.scene.unit_settings.system = "NONE"

    red = mat("SignalRed", (0.70, 0.03, 0.05), metallic=0.2)
    paper = mat("PaperWhite", (0.92, 0.88, 0.82))
    blue = mat("HoloBlue", (0.05, 0.25, 0.55), metallic=0.3)
    cyan = mat("HoloCyan", (0.02, 0.55, 0.90), emission=2.5, metallic=0.0)

    # Body: a 4 x 6 x 4 stud box with a bevel.
    bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 0, 3))
    body = bpy.context.active_object
    body.name = "Probe_Body"
    body.scale = (4, 4, 6)
    bpy.ops.object.transform_apply(scale=True)
    bevel = body.modifiers.new("Bevel", "BEVEL")
    bevel.width = 0.25
    bevel.segments = 3
    body.data.materials.append(paper)

    # Red visor band.
    bpy.ops.mesh.primitive_cube_add(size=1, location=(0, -2.05, 4))
    visor = bpy.context.active_object
    visor.name = "Probe_Visor"
    visor.scale = (3.2, 0.3, 1.2)
    bpy.ops.object.transform_apply(scale=True)
    visor.data.materials.append(red)

    # Antenna with cyan emitter.
    bpy.ops.mesh.primitive_cylinder_add(vertices=16, radius=0.18, depth=2, location=(0, 0, 7.5))
    mast = bpy.context.active_object
    mast.name = "Probe_Antenna"
    mast.data.materials.append(blue)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=12, radius=0.55, location=(0, 0, 8.7))
    bulb = bpy.context.active_object
    bulb.name = "Probe_Bulb"
    bulb.data.materials.append(cyan)

    bpy.ops.object.select_all(action="DESELECT")
    for obj in (body, visor, mast, bulb):
        obj.select_set(True)
    bpy.context.view_layer.objects.active = body
    return [body, visor, mast, bulb], [red, paper, blue, cyan]


def setup_stage():
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 24
    scene.render.resolution_x = 512
    scene.render.resolution_y = 512
    scene.render.film_transparent = False

    world = bpy.data.worlds.new("World")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.05, 0.08, 0.16, 1.0)
    world.node_tree.nodes["Background"].inputs[1].default_value = 0.6
    scene.world = world

    bpy.ops.mesh.primitive_plane_add(size=40, location=(0, 0, 0))
    floor = bpy.context.active_object
    floor.name = "Stage_Floor"
    floor.data.materials.append(mat("StageBlue", (0.03, 0.06, 0.14)))

    bpy.ops.object.light_add(type="AREA", location=(6, -7, 10))
    key = bpy.context.active_object
    key.data.energy = 1500
    key.data.size = 6
    key.rotation_euler = (0.9, 0.0, 0.6)

    bpy.ops.object.light_add(type="POINT", location=(-5, -4, 4))
    rim = bpy.context.active_object
    rim.data.energy = 400
    rim.data.color = (0.2, 0.6, 1.0)

    bpy.ops.object.camera_add(location=(11, -12, 8))
    cam = bpy.context.active_object
    cam.data.lens = 50
    scene.camera = cam
    # Aim the camera at the probe.
    from mathutils import Vector

    direction = Vector((0, 0, 4.0)) - cam.location
    cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()


def main():
    os.makedirs(OUT, exist_ok=True)
    objs, _ = build_probe()
    written = rx.export_selected(OUT, "probe", formats=("glb", "obj", "fbx"), selected_only=True)
    for fmt, path in written.items():
        print(f"[test_asset] wrote {fmt}: {path} ({os.path.getsize(path)} bytes)")

    setup_stage()
    scene = bpy.context.scene
    scene.render.filepath = os.path.join(OUT, "probe_render.png")
    bpy.ops.render.render(write_still=True)
    print(f"[test_asset] render: {scene.render.filepath} ({os.path.getsize(scene.render.filepath)} bytes)")
    print("[test_asset] OK")


if __name__ == "__main__":
    main()
