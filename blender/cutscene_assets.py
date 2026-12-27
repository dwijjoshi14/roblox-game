"""Meridian cutscene detail meshes, built headless in Blender 4.x.

Run:  blender -b -P blender/cutscene_assets.py
Out:  exports/cutscene/*.glb  (v2: Mrd_SeatBench, Mrd_HangingStrap,
      Mrd_WindowFrame, Mrd_HandRail, Mrd_FarSkyline, Mrd_PageShardA/B;
      v3: Mrd_TrainShell, Mrd_CanopyTruss, Mrd_ClockTower, Mrd_HarbourBridge,
      Mrd_GiantSilhouette, Mrd_SharkFin, Mrd_CrackSeam, Mrd_RoadSlab)

One material per mesh, one shared UV layout (the atlas from
blender/make_cutscene_atlas.py), low poly, flat shaded except cylinders.
Face rules follow docs/design/visual-upgrade-plan.md section 4:
no bevel over 1 segment, join each module into one mesh, GLB with stud units.

After export, import each GLB in Studio and paste the MeshId into
CutsceneData.AssetIds (SeatBench, HangingStrap, WindowFrame, HandRail).
No asset IDs are written by this script.
"""

import math
import os
import sys

try:
    import bpy
    import bmesh
    from mathutils import Vector
except ImportError:  # allow linting outside Blender
    bpy = None

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "exports", "cutscene")

# Atlas regions (fractions of one 1024 atlas). Keep in step with
# make_cutscene_atlas.py and assets/cutscene/cutscene_atlas_layout.json.
UV = {
    # (u0, v0 from bottom, width, height) matching assets/cutscene/cutscene_atlas_layout.json
    "seat": (0.0, 0.625, 0.125, 0.125),       # SeatFabric, x0 y256 128 px
    "metal": (0.125, 0.625, 0.125, 0.125),    # Metal, x128 y256 128 px
    "frame": (0.0, 0.5, 0.125, 0.125),        # Frame, x0 y384 128 px
    "strap": (0.125, 0.5, 0.125, 0.125),      # Strap, x128 y384 128 px
    "page": (0.0, 0.375, 0.125, 0.125),       # Page, x0 y512 128 px
    "gold": (0.125, 0.4375, 0.0625, 0.0625),  # Gold, x128 y512 64 px
    "skyline": (0.0, 0.125, 0.25, 0.25),      # Skyline, x0 y640 256 px
    "shell": (0.25, 0.75, 0.5, 0.25),         # TrainShell, x256 y0 512x256 px
    "windows": (0.75, 0.75, 0.25, 0.25),      # TowerWindows, x768 y0 256x256 px
    "crack": (0.1875, 0.375, 0.0625, 0.0625), # CrackGlow, x192 y576 64 px
    "hide": (0.1875, 0.125, 0.0625, 0.125),   # GiantHide, x192 y640 64x128 px
}


def uv_for(region, face_u, face_v):
    u0, v0, w, h = UV[region]
    return (u0 + face_u * w, v0 + face_v * h)


def add_box(bm, centre, size, region):
    cx, cy, cz = centre
    sx, sy, sz = (size[0] / 2, size[1] / 2, size[2] / 2)
    corners = [
        (cx - sx, cy - sy, cz - sz), (cx + sx, cy - sy, cz - sz),
        (cx + sx, cy + sy, cz - sz), (cx - sx, cy + sy, cz - sz),
        (cx - sx, cy - sy, cz + sz), (cx + sx, cy - sy, cz + sz),
        (cx + sx, cy + sy, cz + sz), (cx - sx, cy + sy, cz + sz),
    ]
    v = [bm.verts.new(c) for c in corners]
    faces = [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
    for f in faces:
        face = bm.faces.new([v[i] for i in f])
        face.smooth = False
        uvs = [(0, 0), (1, 0), (1, 1), (0, 1)]
        for loop, tc in zip(face.loops, uvs):
            loop[bm.loops.layers.uv.active].uv = uv_for(region, tc[0], tc[1])


def add_cylinder_x(bm, centre, radius, length, sides, region):
    """Smooth cylinder along the X axis (poles, strap rings)."""
    cx, cy, cz = centre
    ring_a, ring_b = [], []
    for i in range(sides):
        a = 2 * math.pi * i / sides
        y, z = cy + math.cos(a) * radius, cz + math.sin(a) * radius
        ring_a.append(bm.verts.new((cx - length / 2, y, z)))
        ring_b.append(bm.verts.new((cx + length / 2, y, z)))
    for i in range(sides):
        j = (i + 1) % sides
        face = bm.faces.new([ring_a[i], ring_a[j], ring_b[j], ring_b[i]])
        face.smooth = True
        for loop, tc in zip(face.loops, [(0, 0), (1, 0), (1, 1), (0, 1)]):
            loop[bm.loops.layers.uv.active].uv = uv_for(region, tc[0], tc[1])


def bevel_edges(bm, width, segments=1):
    """Bevel every edge once. One segment only, per the plan face budget."""
    if width <= 0:
        return
    geom = list(bm.edges)
    if not geom:
        return
    bmesh.ops.bevel(
        bm,
        geom=geom,
        offset=width,
        offset_type="OFFSET",
        segments=segments,
        profile=0.5,
        affect="EDGES",
        clamp_overlap=True,
    )


def finish(name, bm, bevel=0.0):
    if bevel > 0:
        bevel_edges(bm, bevel)
    mesh = bpy.data.meshes.new(name)
    bm.normal_update()
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def build():
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    # One shared material; texture is assigned in Studio from CutsceneData.AssetIds.CutsceneAtlas.
    mat = bpy.data.materials.new("Mrd_Atlas")
    mat.use_nodes = True
    built = []

    # Seat bench: cushion, angled backrest, two legs, edge trim. 1 stud = 0.28 m is
    # not needed: Studio imports with Scale Unit = Stud.
    bm = bmesh.new()
    bm.loops.layers.uv.new("UVMap")
    add_box(bm, (0, 0, 0.38), (3.6, 0.8, 2.6), "seat")
    add_box(bm, (-0.1, 0.82, 0.55), (0.5, 3.3, 2.6), "seat")
    add_box(bm, (1.65, 0.85, 0.12), (0.12, 0.16, 3.4), "metal")
    add_box(bm, (-0.2, -1.25, 0.2), (0.2, 0.3, 0.4), "metal")
    add_box(bm, (-0.2, 1.25, 0.2), (0.2, 0.3, 0.4), "metal")
    # v3: aisle armrest, headrest pad and rolled cushion front.
    add_box(bm, (0.9, -1.25, 1.02), (2.3, 0.18, 0.2), "metal")
    add_box(bm, (-0.28, 0.9, 3.05), (0.62, 1.4, 0.8), "seat")
    add_cylinder_x(bm, (1.72, 0.38, 0.82), 0.3, 2.5, 10, "seat")
    bm.faces.ensure_lookup_table()
    built.append(finish("Mrd_SeatBench", bm, bevel=0.1))

    # Hanging strap: webbing band plus a round handle. Two parts, 12 smooth sides.
    bm = bmesh.new()
    bm.loops.layers.uv.new("UVMap")
    add_box(bm, (0, 0.0, 0.48), (0.26, 0.1, 0.95), "strap")
    add_cylinder_x(bm, (0, 0.0, 0.0), 0.24, 0.1, 12, "strap")
    built.append(finish("Mrd_HangingStrap", bm))

    # Window frame: top and bottom sill, two jambs, mullion.
    bm = bmesh.new()
    bm.loops.layers.uv.new("UVMap")
    add_box(bm, (0, 2.22, 0), (8.6, 0.22, 0.4), "frame")
    add_box(bm, (0, -2.22, 0), (8.6, 0.22, 0.4), "frame")
    add_box(bm, (-4.19, 0, 0), (0.22, 4.6, 0.4), "frame")
    add_box(bm, (4.19, 0, 0), (0.22, 4.6, 0.4), "frame")
    add_box(bm, (0, 0, 0), (0.16, 4.2, 0.32), "frame")
    built.append(finish("Mrd_WindowFrame", bm, bevel=0.04))

    # Hand rail: one 52 stud rail with two end brackets.
    bm = bmesh.new()
    bm.loops.layers.uv.new("UVMap")
    add_cylinder_x(bm, (0, 0, 0), 0.1, 52, 8, "metal")
    add_box(bm, (-24, 0, 0.35), (0.3, 0.3, 0.7), "metal")
    add_box(bm, (24, 0, 0.35), (0.3, 0.3, 0.7), "metal")
    built.append(finish("Mrd_HandRail", bm))

    # Far skyline ring: 12 stepped slabs on one arc, 120 to 340 studs high.
    bm = bmesh.new()
    bm.loops.layers.uv.new("UVMap")
    heights = [120, 180, 150, 250, 210, 340, 190, 230, 160, 200, 140, 170]
    for i, h in enumerate(heights):
        x = (i - 5.5) * 70
        z = -470 - (i % 3) * 24
        add_box(bm, (x, h / 2 - 2, z), (44, h, 22), "skyline")
        if i % 2 == 0:
            add_box(bm, (x, h - 6, z), (16, 16, 16), "skyline")
    built.append(finish("Mrd_FarSkyline", bm, bevel=0.8))

    # Page shard: a bent 8 triangle plane, two variants (flat, folded).
    for name, fold in (("Mrd_PageShardA", 0.0), ("Mrd_PageShardB", 0.35)):
        bm = bmesh.new()
        bm.loops.layers.uv.new("UVMap")
        w, h = 0.9, 1.2
        grid = []
        for j in range(3):
            row = []
            for i in range(3):
                x = (i - 1) * w / 2
                y = (j - 1) * h / 2
                z = fold * abs(x) + 0.08 * math.sin(i * 1.7 + j)
                row.append(bm.verts.new((x, y, z)))
            grid.append(row)
        for j in range(2):
            for i in range(2):
                face = bm.faces.new([grid[j][i], grid[j][i + 1], grid[j + 1][i + 1], grid[j + 1][i]])
                face.smooth = False
                for loop, tc in zip(face.loops, [(0, 0), (1, 0), (1, 1), (0, 1)]):
                    loop[bm.loops.layers.uv.active].uv = uv_for("page", tc[0], tc[1])
        built.append(finish(name, bm))

    # ---- v3 meshes --------------------------------------------------------

    # Train shell: body with a five facet rounded roof, rust stripe, sill and roof
    # vents. Window panes stay as Neon parts in code; the shell wraps them.
    bm = bmesh.new()
    bm.loops.layers.uv.new("UVMap")
    add_box(bm, (0, 0, 5.6), (54, 11.2, 11.2), "shell")
    for i in range(5):
        a = math.radians(-48 + i * 24)
        y = 5.6 + math.cos(a) * 6.3
        z = math.sin(a) * 6.3
        add_box(bm, (0, y, z), (54, 0.42, 1.55), "shell")
    add_box(bm, (0, -0.85, 5.78), (54, 1.1, 0.34), "shell")
    add_box(bm, (0, -5.2, 5.72), (54, 0.8, 0.3), "shell")
    add_box(bm, (0, 6.2, 0.0), (54, 0.8, 5.6), "shell")
    for sx in (-20, -10, 0, 10, 20):
        add_box(bm, (sx, 6.9, 2.2), (2.2, 0.5, 1.4), "metal")
    built.append(finish("Mrd_TrainShell", bm, bevel=0.28))

    # Platform canopy truss: bottom and top chords, six posts, six diagonals,
    # and three hanging lamp housings.
    bm = bmesh.new()
    bm.loops.layers.uv.new("UVMap")
    add_box(bm, (0, 0.0, 4.0), (26, 0.5, 0.5), "metal")
    add_box(bm, (0, 6.4, 4.0), (26, 0.5, 0.5), "metal")
    for i in range(6):
        x = -11 + i * 4.4
        add_box(bm, (x, 3.2, 4.0), (0.45, 6.4, 0.45), "metal")
        if i < 5:
            ang = math.radians(28 if i % 2 == 0 else -28)
            add_box(bm, (x + 2.2, 3.2, 4.0), (5.2, 0.35, 0.35), "metal")
    for lx in (-7, 0, 7):
        add_cylinder_x(bm, (lx, -0.7, 4.0), 0.55, 0.9, 10, "gold")
    built.append(finish("Mrd_CanopyTruss", bm, bevel=0.04))

    # Clock tower: plinth, shaft, cornice, clock housing, dial ring with 12 roman
    # numeral marks (thin gold bars in a circle), and a four sided spire.
    bm = bmesh.new()
    bm.loops.layers.uv.new("UVMap")
    add_box(bm, (0, 0, 4.0), (9.0, 2.4, 8.0), "frame")
    add_box(bm, (0, 10.5, 3.4), (6.4, 19.0, 6.8), "shell")
    add_box(bm, (0, 20.6, 4.1), (8.2, 1.2, 8.2), "frame")
    add_box(bm, (0, 24.0, 4.1), (7.0, 5.6, 7.0), "frame")
    add_cylinder_x(bm, (0, 24.2, 4.1), 2.7, 7.3, 16, "gold")
    for h in range(12):
        a = math.radians(h * 30)
        add_box(bm, (0, 24.2 + math.cos(a) * 2.1, 4.1 + math.sin(a) * 2.1), (7.5, 0.34, 0.34), "frame")
    add_box(bm, (0, 26.4, 4.1), (8.4, 1.0, 8.4), "frame")
    add_box(bm, (0, 33.0, 4.1), (1.6, 12.0, 1.6), "shell")
    add_box(bm, (0, 39.3, 4.1), (0.3, 1.2, 0.3), "gold")
    built.append(finish("Mrd_ClockTower", bm, bevel=0.12))

    # Harbour bridge: deck, two truss frames, two pylon legs, cross beams, cables.
    bm = bmesh.new()
    bm.loops.layers.uv.new("UVMap")
    add_box(bm, (0, 0, 0), (112, 1.4, 16), "frame")
    for side in (-7, 7):
        add_box(bm, (0, 7.4, side), (112, 0.8, 0.8), "metal")
        for i in range(9):
            x = -56 + i * 14
            add_box(bm, (x, 4.0, side), (0.7, 6.8, 0.7), "metal")
        for i in range(8):
            add_box(bm, (-49 + i * 14, 4.0, side), (15.0, 0.45, 0.45), "metal")
    for pz in (-5.4, 5.4):
        add_box(bm, (0, 25, pz), (2.4, 40, 2.4), "frame")
    for py in (27, 35.5, 39):
        add_box(bm, (0, py, 0), (2.0, 1.3, 13), "frame")
    for reach in (10, 20, 30, 42):
        for d in (-1, 1):
            add_box(bm, (d * reach * 0.5, 26.5 - reach * 0.28, 5.4), (0.2, 0.2, math.hypot(reach, 24)), "metal")
    built.append(finish("Mrd_HarbourBridge", bm, bevel=0.06))

    # Giant silhouette: hip, torso, chest, shoulders, arm fins, neck, dorsal fin.
    # The many eyes and the head are parts in code; this is the dark mass.
    bm = bmesh.new()
    bm.loops.layers.uv.new("UVMap")
    add_box(bm, (0, 10, 2), (58, 24, 36), "hide")
    add_box(bm, (0, 34, 2), (46, 62, 30), "hide")
    add_box(bm, (0, 58, -2), (36, 22, 26), "hide")
    add_box(bm, (-27, 54, 2), (20, 26, 28), "hide")
    add_box(bm, (27, 54, 2), (20, 26, 28), "hide")
    add_box(bm, (-40, 28, 4), (9, 50, 14), "hide")
    add_box(bm, (40, 28, 4), (9, 50, 14), "hide")
    add_box(bm, (0, 70, 16), (10, 46, 12), "hide")
    add_box(bm, (0, 78, 6), (18, 40, 20), "hide")
    add_box(bm, (0, 104, 34), (5, 36, 16), "hide")
    built.append(finish("Mrd_GiantSilhouette", bm, bevel=1.4))

    # v4: giant head and shoulders. A real mesh with a rounded, stepped crown,
    # uneven spikes, brow, snout, jaw, cheek fins and a shoulder collar. Origin
    # at the neck pivot (head part of the Giant model in CutsceneSet).
    bm = bmesh.new()
    bm.loops.layers.uv.new("UVMap")
    add_box(bm, (0, -24, 0), (52, 14, 26), "hide")
    add_box(bm, (-25, -20, 1), (20, 16, 24), "hide")
    add_box(bm, (25, -20, 1), (20, 16, 24), "hide")
    add_box(bm, (-40, -24, 2), (10, 22, 16), "hide")
    add_box(bm, (40, -24, 2), (10, 22, 16), "hide")
    add_box(bm, (0, -10, 0), (16, 12, 18), "hide")
    add_box(bm, (0, 2, 0), (24, 18, 23), "hide")
    add_box(bm, (0, 12.5, 1), (19, 5, 19), "hide")
    add_box(bm, (0, 16, 1), (13, 4, 14), "hide")
    add_box(bm, (0, 18.6, 1), (7, 3, 9), "hide")
    add_box(bm, (-8, 20, 8), (4.5, 17, 8), "hide")
    add_box(bm, (9, 18, 8), (4, 12, 7), "hide")
    add_box(bm, (0, 23, 12), (5, 22, 9), "hide")
    add_box(bm, (0, 10.5, -6), (27, 4.5, 12), "hide")
    add_box(bm, (0, -1, -16), (13, 8, 15), "hide")
    add_box(bm, (0, -7, -14), (11, 4, 13), "hide")
    add_box(bm, (-14, 0, 3), (4.5, 20, 13), "hide")
    add_box(bm, (14, 0, 3), (4.5, 20, 13), "hide")
    built.append(finish("Mrd_GiantHead", bm, bevel=1.0))

    # Shark fin: a swept wedge cut from a tilted box pair.
    bm = bmesh.new()
    bm.loops.layers.uv.new("UVMap")
    add_box(bm, (0, 0, 0.6), (2.4, 7.0, 13.0), "hide")
    add_box(bm, (0, 2.4, -3.6), (1.8, 3.6, 6.0), "hide")
    built.append(finish("Mrd_SharkFin", bm, bevel=0.35))

    # Crack seam: a thin strip with a 45 degree zigzag, 12 triangles.
    bm = bmesh.new()
    bm.loops.layers.uv.new("UVMap")
    pts = [(-3.0, 0.0), (-1.6, 0.45), (-0.4, 0.1), (1.0, 0.6), (2.2, 0.2), (3.0, 0.5)]
    for i in range(len(pts) - 1):
        (x0, y0), (x1, y1) = pts[i], pts[i + 1]
        vs = [
            bm.verts.new((x0, y0 - 0.13, 0.0)),
            bm.verts.new((x1, y1 - 0.13, 0.0)),
            bm.verts.new((x1, y1 + 0.13, 0.0)),
            bm.verts.new((x0, y0 + 0.13, 0.0)),
        ]
        face = bm.faces.new(vs)
        face.smooth = False
        for loop, tc in zip(face.loops, [(0, 0), (1, 0), (1, 1), (0, 1)]):
            loop[bm.loops.layers.uv.active].uv = uv_for("crack", tc[0], tc[1])
    built.append(finish("Mrd_CrackSeam", bm))

    # Road slab: broken slab with one lifted corner and a chunk out of the edge.
    bm = bmesh.new()
    bm.loops.layers.uv.new("UVMap")
    add_box(bm, (0, 0.14, 0), (4.2, 0.3, 3.2), "frame")
    add_box(bm, (2.3, 0.3, 0.4), (1.0, 0.5, 1.6), "frame")
    built.append(finish("Mrd_RoadSlab", bm, bevel=0.14))

    for obj in built:
        obj.data.materials.append(mat)
    return built


def export(built):
    os.makedirs(OUT, exist_ok=True)
    for obj in built:
        bpy.ops.object.select_all(action="DESELECT")
        obj.select_set(True)
        bpy.context.view_layer.objects.active = obj
        path = os.path.join(OUT, obj.name + ".glb")
        bpy.ops.export_scene.gltf(
            filepath=path,
            export_format="GLB",
            use_selection=True,
            export_apply=True,
            export_yup=True,
        )
        tris = sum(len(p.vertices) - 2 for p in obj.data.polygons)
        print(f"wrote {path} faces={len(obj.data.polygons)} tris={tris}")


if __name__ == "__main__":
    if bpy is None:
        print("This script needs Blender: blender -b -P blender/cutscene_assets.py")
        sys.exit(1)
    export(build())
