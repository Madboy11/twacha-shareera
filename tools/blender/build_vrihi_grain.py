"""Build tapered organic Vrihi (rice/barley) grain (vrihi_grain.glb).

Height: 0.55 m (z = 0.000 bottom tip -> z = 0.550 top tip).
UV.y in Blender is strictly normalized: v = z / 0.55 (0.0 bottom -> 1.0 top)
so Godot shaders slice exact equal horizontal segments (1/18, 1/16, 1/12, 1/8, 1/5, 1, 2).
"""

from __future__ import annotations

import math
import sys
from pathlib import Path
from typing import List

import bmesh
import bpy
import numpy as np

SCRIPT_DIR = Path(__file__).resolve().parent
if str(SCRIPT_DIR) not in sys.path:
    sys.path.insert(0, str(SCRIPT_DIR))

from common_utils import (
    ensure_collection,
    export_glb,
    fbm2d,
    finalize_mesh,
    height_to_normal,
    lerp_color,
    make_pbr_material,
    reset_scene,
    save_blend,
)

GRAIN_HEIGHT = 0.55


def create_vrihi_material() -> bpy.types.Material:
    h, w = 512, 512
    # Longitudinal fine husk striations along V (vertical image axis)
    ridges = fbm2d(h, w, 4, 36, 4, seed=71)
    mottle = fbm2d(h, w, 10, 10, 3, seed=72)
    v_grad = np.linspace(1.0, 0.0, h, dtype=np.float32)[:, None]  # row 0 = top tip (v=1), row H-1 = bottom tip (v=0)
    tip_darken = np.exp(-((v_grad - 0.0) / 0.09) ** 2) + 0.85 * np.exp(-((v_grad - 1.0) / 0.10) ** 2)

    alb = lerp_color((0.83, 0.72, 0.48), (0.95, 0.89, 0.72), ridges * 0.58 + mottle * 0.42)
    # Warm amber-tan tip accents (matching PDF scene04_vrihi_18_scale.png)
    tip_col = np.array([0.66, 0.49, 0.25], dtype=np.float32)
    alb = alb * (1.0 - 0.58 * np.clip(tip_darken, 0.0, 1.0)[..., None]) + tip_col * (0.58 * np.clip(tip_darken, 0.0, 1.0)[..., None])

    # Subtle dorsal crease highlight near u=0.5
    u_grad = np.linspace(0.0, 1.0, w, dtype=np.float32)[None, :]
    crease = np.exp(-((u_grad - 0.5) / 0.025) ** 2) + np.exp(-((u_grad - 0.0) / 0.025) ** 2) + np.exp(-((u_grad - 1.0) / 0.025) ** 2)
    alb -= np.clip(crease, 0.0, 1.0)[..., None] * 0.06

    rough = np.clip(0.46 + 0.20 * (1.0 - ridges) + 0.06 * mottle, 0.36, 0.74)
    nrm = height_to_normal(ridges * 0.78 + mottle * 0.22 - crease * 0.45, 3.8)
    return make_pbr_material(
        "MAT_Vrihi_Grain",
        albedo_rgb=alb,
        roughness_map=rough,
        normal_map=nrm,
        normal_strength=1.05,
        specular_ior=0.45,
        tex_prefix="vrihi_grain_husk",
    )


def build_vrihi_grain(save_files: bool = True) -> List[bpy.types.Object]:
    reset_scene()
    col = ensure_collection("COL_VrihiGrain")
    mat = create_vrihi_material()

    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")

    n_rings = 38
    n_seg = 24

    # Construct seam-split grid so u runs cleanly 0.0 -> 1.0 with zero wrapping distortion
    # And v is STRICTLY z / GRAIN_HEIGHT (0.0 bottom tip -> 1.0 top tip)
    rings = []
    for ri in range(n_rings + 1):
        t = ri / n_rings  # exactly linear in Z
        z = t * GRAIN_HEIGHT
        # Organic slender rice/paddy profile matching scene04_vrihi_18_scale.png
        if t <= 0.0 or t >= 1.0:
            rx = 0.0020
            ry = 0.0018
        else:
            env = math.sin(math.pi * (t ** 0.94)) ** 0.60
            rx = max(0.0022, 0.068 * env)  # max width ~0.136 m
            ry = max(0.0018, 0.049 * env)  # slightly flattened front-to-back

        # Very slight natural organic curve
        cx = 0.006 * math.sin(math.pi * t)
        cy = 0.002 * math.sin(2.0 * math.pi * t)

        row = []
        for si in range(n_seg + 1):
            u = si / n_seg
            ang = 2.0 * math.pi * u
            # Characteristic twin longitudinal crease groove on dorsal/ventral faces
            groove = 1.0 - 0.075 * (math.sin(ang) ** 8)
            # Fine longitudinal ribbing along husk
            rib = 1.0 + 0.015 * math.cos(ang * 6.0)
            x = cx + rx * math.cos(ang) * groove * rib
            y = cy + ry * math.sin(ang) * groove * rib
            row.append((bm.verts.new((x, y, z)), u, t))
        rings.append(row)

    for ri in range(n_rings):
        r0 = rings[ri]
        r1 = rings[ri + 1]
        for si in range(n_seg):
            v00, u00, tv00 = r0[si]
            v01, u01, tv01 = r0[si + 1]
            v11, u11, tv11 = r1[si + 1]
            v10, u10, tv10 = r1[si]
            f = bm.faces.new([v00, v01, v11, v10])
            f.smooth = True
            for loop, uv_c in zip(f.loops, [(u00, tv00), (u01, tv01), (u11, tv11), (u10, tv10)]):
                loop[uv].uv = uv_c

    # Cap tiny rounded tip poles exactly at z=0.0 and z=GRAIN_HEIGHT
    bot_pole = bm.verts.new((0.0, 0.0, 0.0))
    for si in range(n_seg):
        v0, u0, _ = rings[0][si]
        v1, u1, _ = rings[0][si + 1]
        f = bm.faces.new([bot_pole, v1, v0])
        f.smooth = True
        for loop, uv_c in zip(f.loops, [((u0 + u1) * 0.5, 0.0), (u1, 0.0), (u0, 0.0)]):
            loop[uv].uv = uv_c

    top_pole = bm.verts.new((0.0, 0.0, GRAIN_HEIGHT))
    for si in range(n_seg):
        v0, u0, _ = rings[-1][si]
        v1, u1, _ = rings[-1][si + 1]
        f = bm.faces.new([top_pole, v0, v1])
        f.smooth = True
        for loop, uv_c in zip(f.loops, [((u0 + u1) * 0.5, 1.0), (u0, 1.0), (u1, 1.0)]):
            loop[uv].uv = uv_c

    # Note: do NOT run remove_doubles across seam or we'd weld UV u=0 and u=1; recalc normals only
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("Vrihi_Grain")
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new("Vrihi_Grain", mesh)
    col.objects.link(obj)
    obj.data.materials.append(mat)
    vals = [True] * len(mesh.polygons)
    mesh.polygons.foreach_set("use_smooth", vals)
    mesh.update()

    # Verify exact Blender UV.y range [0.0, 1.0]
    uv_data = mesh.uv_layers.active.data
    vs = [d.uv.y for d in uv_data]
    print(f"VRIHI_UV_Y_RANGE: min={min(vs):.6f} max={max(vs):.6f}")

    objs = [obj]
    if save_files:
        blend_path = save_blend("vrihi_grain.blend")
        glb_path = export_glb("vrihi_grain.glb", objs)
        print(f"SAVED: {blend_path}")
        print(f"EXPORTED: {glb_path}")
    return objs


if __name__ == "__main__":
    build_vrihi_grain(save_files=True)
