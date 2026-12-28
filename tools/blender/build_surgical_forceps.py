"""Build sleek anatomical surgical forceps (surgical_forceps.glb).

Length: ~0.34 m along +Y (tip pinch point sits cleanly at origin (0, 0, 0)
so Godot aligns the forceps tip directly onto a skin layer edge).
"""

from __future__ import annotations

import math
import sys
from pathlib import Path
from typing import List

import bmesh
import bpy
import numpy as np
from mathutils import Vector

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


def create_stainless_material() -> bpy.types.Material:
    h, w = 256, 256
    # Directional fine brushed steel grain along tool axis
    brush = fbm2d(h, w, 4, 48, 3, seed=41)
    micro = fbm2d(h, w, 16, 16, 2, seed=42)
    alb = lerp_color((0.76, 0.78, 0.81), (0.89, 0.91, 0.94), brush * 0.7 + micro * 0.3)
    rough = np.clip(0.18 + 0.16 * (1.0 - brush) + 0.04 * micro, 0.14, 0.38)
    nrm = height_to_normal(brush * 0.75 + micro * 0.25, 1.3)
    return make_pbr_material(
        "MAT_Stainless_Steel",
        albedo_rgb=alb,
        roughness_map=rough,
        normal_map=nrm,
        normal_strength=0.45,
        metallic=0.96,
        tex_prefix="surgical_forceps_steel",
    )


def _blade_profile(side: float) -> List[tuple]:
    """Returns list of (y, center_x, half_thick_x, half_height_z) from tip y=0 to bridge y=0.34."""
    pts = [
        (0.000, side * 0.0038, 0.0014, 0.0022),
        (0.025, side * 0.0062, 0.0019, 0.0040),
        (0.065, side * 0.0102, 0.0024, 0.0062),
        (0.115, side * 0.0138, 0.0027, 0.0076),
        (0.165, side * 0.0156, 0.0029, 0.0086),  # grip center
        (0.215, side * 0.0148, 0.0028, 0.0084),
        (0.265, side * 0.0112, 0.0026, 0.0072),
        (0.305, side * 0.0058, 0.0024, 0.0060),
        (0.332, side * 0.0020, 0.0024, 0.0055),
        (0.340, side * 0.0000, 0.0024, 0.0053),
    ]
    # Add fine ergonomic thumb-grip ribs between y=0.130..0.205
    detailed = []
    for i in range(len(pts) - 1):
        p0, p1 = pts[i], pts[i + 1]
        detailed.append(p0)
        steps = 4 if 0.11 <= p0[0] <= 0.21 else 2
        if p0[0] < 0.03:
            steps = 3  # jaw serration zone
        for s in range(1, steps):
            t = s / steps
            y = p0[0] + (p1[0] - p0[0]) * t
            cx = p0[1] + (p1[1] - p0[1]) * t
            hx = p0[2] + (p1[2] - p0[2]) * t
            hz = p0[3] + (p1[3] - p0[3]) * t
            if 0.130 <= y <= 0.215 and s % 2 == 1:
                hx += 0.00145
            detailed.append((y, cx, hx, hz))
    detailed.append(pts[-1])
    return detailed


def build_blade(name: str, side: float, col: bpy.types.Collection, mat: bpy.types.Material) -> bpy.types.Object:
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    profile = _blade_profile(side)

    # Rounded-chamfer octagonal cross-section for sleek surgical sheen
    cross_template = [
        (-1.0, -0.72),
        (-0.72, -1.0),
        (0.72, -1.0),
        (1.0, -0.72),
        (1.0, 0.72),
        (0.72, 1.0),
        (-0.72, 1.0),
        (-1.0, 0.72),
    ]
    rings = []
    for y, cx, hx, hz in profile:
        ring = []
        # Subtle inner jaw serration tooth ripple near tip
        serr = 0.00055 * math.sin(y * 920.0) if y < 0.042 else 0.0
        for ux, uz in cross_template:
            x = cx + ux * hx
            if (side > 0 and ux < -0.5) or (side < 0 and ux > 0.5):
                x -= side * serr
            z = uz * hz
            ring.append(bm.verts.new((x, y, z)))
        rings.append(ring)

    n = len(cross_template)
    for ri in range(len(rings) - 1):
        r0 = rings[ri]
        r1 = rings[ri + 1]
        v0 = profile[ri][0] / 0.34
        v1 = profile[ri + 1][0] / 0.34
        for s in range(n):
            sn = (s + 1) % n
            f = bm.faces.new([r0[s], r0[sn], r1[sn], r1[s]])
            f.smooth = True
            for loop, uv_c in zip(f.loops, [(s / n, v0), ((s + 1) / n, v0), ((s + 1) / n, v1), (s / n, v1)]):
                loop[uv].uv = uv_c

    f_tip = bm.faces.new(list(reversed(rings[0])))
    f_tip.smooth = False
    for loop in f_tip.loops:
        loop[uv].uv = (0.5, 0.0)
    f_end = bm.faces.new(rings[-1])
    f_end.smooth = False
    for loop in f_end.loops:
        loop[uv].uv = (0.5, 1.0)

    return finalize_mesh(bm, name, col, mat=mat, smooth=True)


def build_surgical_forceps(save_files: bool = True) -> List[bpy.types.Object]:
    reset_scene()
    col = ensure_collection("COL_SurgicalForceps")
    mat = create_stainless_material()
    left = build_blade("Forceps_LeftBlade", -1.0, col, mat)
    right = build_blade("Forceps_RightBlade", 1.0, col, mat)
    objs = [left, right]

    if save_files:
        blend_path = save_blend("surgical_forceps.blend")
        glb_path = export_glb("surgical_forceps.glb", objs)
        print(f"SAVED: {blend_path}")
        print(f"EXPORTED: {glb_path}")
    return objs


if __name__ == "__main__":
    build_surgical_forceps(save_files=True)
