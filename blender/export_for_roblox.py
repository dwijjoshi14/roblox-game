"""Blender -> Roblox export helper (free, headless, no add-ons).

Run inside Blender:
    blender -b --python blender/export_for_roblox.py -- --out exports/demo --name demo

Or import it from another Blender script:
    import export_for_roblox as rx
    rx.export_selected("exports/demo", "demo", formats=("glb", "obj", "fbx"))

Unit rules (Roblox docs, checked Dec 2026):
- Roblox Studio's 3D Importer reads mesh units as studs when Scale Unit = Stud.
- Roblox's Blender guide: set Unit System = None so 1 Blender unit = 1 stud.
- Since June 16, 2026 the importer's Meter conversion is 25:7 (1 m = 3.571 studs).
  A stud is about 28 cm in the real world.
This helper models in STUDS by default. Pass --source metres (or source_units="metres")
to scale a metric scene to studs before export.
"""

from __future__ import annotations

import argparse
import os
import sys
from typing import Iterable, Sequence

import bpy

# 25:7 studs per metre (Roblox importer ratio since 2026-06-16).
STUDS_PER_METRE = 25.0 / 7.0


def _parse_args(argv: Sequence[str]) -> argparse.Namespace:
    parser = argparse.ArgumentParser(prog="export_for_roblox")
    parser.add_argument("--out", default="exports", help="Output folder")
    parser.add_argument("--name", default="asset", help="File name without extension")
    parser.add_argument("--formats", default="glb,obj,fbx", help="Comma list of glb,obj,fbx")
    parser.add_argument("--source", choices=("studs", "metres"), default="studs")
    parser.add_argument("--selected-only", action="store_true")
    return parser.parse_args(argv)


def _mesh_objects(selected_only: bool) -> list[bpy.types.Object]:
    objs = bpy.context.selected_objects if selected_only else list(bpy.context.scene.objects)
    return [o for o in objs if o.type == "MESH"]


def _copy_for_export(objs: Iterable[bpy.types.Object], scale: float) -> tuple[list[bpy.types.Object], bpy.types.Collection]:
    """Duplicate objects into a temp collection, bake transforms and scale."""
    temp = bpy.data.collections.new("ROBLOX_EXPORT_TMP")
    bpy.context.scene.collection.children.link(temp)
    copies: list[bpy.types.Object] = []
    for src in objs:
        dup = src.copy()
        dup.data = src.data.copy()
        # Bake scale into mesh data so the exported file has clean transforms.
        dup.data.transform(dup.matrix_world)
        dup.matrix_world.identity()
        if scale != 1.0:
            dup.data.transform(_scale_matrix(scale))
            dup.data.update()
        temp.objects.link(dup)
        copies.append(dup)
    return copies, temp


def _scale_matrix(scale: float):
    from mathutils import Matrix

    return Matrix.Scale(scale, 4)


def _select(objs: Sequence[bpy.types.Object]) -> None:
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objs:
        obj.select_set(True)
    if objs:
        bpy.context.view_layer.objects.active = objs[0]


def export_selected(
    out_dir: str,
    name: str,
    formats: Sequence[str] = ("glb", "obj", "fbx"),
    selected_only: bool = True,
    source_units: str = "studs",
) -> dict[str, str]:
    """Export mesh objects to GLB, OBJ and FBX for Roblox Studio. Returns paths."""
    os.makedirs(out_dir, exist_ok=True)
    objs = _mesh_objects(selected_only)
    if not objs:
        raise RuntimeError("No mesh objects to export. Select a mesh or add one first.")

    # The active Blender unit system decides whether the scene is already in studs.
    metric_scene = bpy.context.scene.unit_settings.system == "METRIC"
    if source_units == "metres" or metric_scene:
        scale = STUDS_PER_METRE
    else:
        scale = 1.0

    copies, temp = _copy_for_export(objs, scale)
    _select(copies)
    written: dict[str, str] = {}
    try:
        for fmt in [f.strip().lower() for f in formats]:
            path = os.path.join(out_dir, f"{name}.{fmt}")
            if fmt == "glb":
                # glTF is the most reliable import. No FBX scaling games needed.
                bpy.ops.export_scene.gltf(
                    filepath=path,
                    export_format="GLB",
                    use_selection=True,
                    export_apply=True,
                    export_yup=True,
                )
            elif fmt == "gltf":
                path = os.path.join(out_dir, f"{name}.gltf")
                bpy.ops.export_scene.gltf(
                    filepath=path,
                    export_format="GLTF_SEPARATE",
                    use_selection=True,
                    export_apply=True,
                    export_yup=True,
                )
            elif fmt == "obj":
                bpy.ops.wm.obj_export(
                    filepath=path,
                    export_selected_objects=True,
                    apply_modifiers=True,
                    export_materials=True,
                    forward_axis="NEGATIVE_Z",
                    up_axis="Y",
                )
            elif fmt == "fbx":
                # Roblox export requirements: FBX Unit Scale, textures embedded.
                bpy.ops.export_scene.fbx(
                    filepath=path,
                    use_selection=True,
                    apply_scale_options="FBX_SCALE_UNITS",
                    axis_forward="-Z",
                    axis_up="Y",
                    bake_space_transform=True,
                    path_mode="COPY",
                    embed_textures=True,
                )
            else:
                raise ValueError(f"Unsupported format: {fmt}")
            written[fmt] = path
    finally:
        for obj in copies:
            mesh = obj.data
            bpy.data.objects.remove(obj, do_unlink=True)
            if mesh.users == 0:
                bpy.data.meshes.remove(mesh)
        bpy.data.collections.remove(temp)

    return written


def main() -> None:
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    args = _parse_args(argv)
    formats = tuple(f.strip().lower() for f in args.formats.split(",") if f.strip())
    written = export_selected(
        args.out,
        args.name,
        formats=formats,
        selected_only=args.selected_only,
        source_units=args.source,
    )
    for fmt, path in written.items():
        size = os.path.getsize(path)
        print(f"[export_for_roblox] {fmt}: {path} ({size} bytes)")


if __name__ == "__main__":
    main()
