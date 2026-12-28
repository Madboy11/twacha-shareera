"""Build traditional boiling-milk vessel with layered cream sheets (kshira_santana.glb).

Matches Scene 2 embryological metaphor from PDF (scene02_kshira_comparison.png):
  Kadhai_Vessel    : ~0.56 m outer rim diameter forged dark iron/copper kadhai
  Kadhai_Handles   : two forged side ear-loop handles
  Milk_Surface     : creamy off-white boiling milk surface with simmering ripples
  Santana_Layer_01 : lowest thin rippled cream sheet on the milk
  Santana_Layer_02 : middle layered rippled cream sheet slightly lifted on one side
  Santana_Layer_03 : top hero cream skin ribbon gracefully pulled/tented upward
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
    add_tube_along_points,
    ensure_collection,
    export_glb,
    fbm2d,
    finalize_mesh,
    height_to_normal,
    lerp_color,
    make_pbr_material,
    reset_scene,
    save_blend,
    voronoi_cells,
)


def create_kshira_materials():
    # Hammered dark iron-bronze kadhai
    h, w = 256, 256
    dimple = voronoi_cells(h, w, 140, seed=61)
    patina = fbm2d(h, w, 6, 6, 4, seed=62)
    alb_metal = lerp_color((0.15, 0.12, 0.10), (0.38, 0.24, 0.15), patina * 0.65 + dimple * 0.35)
    r_metal = np.clip(0.32 + 0.28 * (1.0 - patina) + 0.08 * dimple, 0.24, 0.68)
    mat_vessel = make_pbr_material(
        "MAT_Kadhai_Metal",
        albedo_rgb=alb_metal,
        roughness_map=r_metal,
        normal_map=height_to_normal(dimple * 0.72 + patina * 0.28, 3.0),
        normal_strength=0.82,
        metallic=0.84,
        tex_prefix="kshira_kadhai_metal",
    )

    # Creamy simmering milk surface
    m_n = fbm2d(h, w, 8, 8, 4, seed=63)
    bubbles = (voronoi_cells(h, w, 240, seed=64) > 0.72).astype(np.float32)
    alb_milk = lerp_color((0.92, 0.87, 0.76), (0.99, 0.96, 0.90), m_n * 0.65 + bubbles * 0.35)
    r_milk = np.clip(0.14 + 0.16 * bubbles + 0.08 * (1.0 - m_n), 0.10, 0.42)
    mat_milk = make_pbr_material(
        "MAT_Milk_Surface",
        albedo_rgb=alb_milk,
        roughness_map=r_milk,
        normal_map=height_to_normal(m_n * 0.6 + bubbles * 0.4, 1.4),
        normal_strength=0.45,
        coat_weight=0.35,
        coat_roughness=0.14,
        tex_prefix="kshira_milk",
    )

    # Rippled cream skin (santanika / malai)
    c_n = fbm2d(h, w, 10, 6, 4, seed=65)
    wrinkle = fbm2d(h, w, 18, 5, 3, seed=66)
    alb_cream = lerp_color((0.89, 0.80, 0.63), (0.98, 0.93, 0.80), c_n * 0.55 + wrinkle * 0.45)
    r_cream = np.clip(0.32 + 0.20 * (1.0 - wrinkle), 0.24, 0.58)
    mat_cream = make_pbr_material(
        "MAT_Santana_Cream",
        albedo_rgb=alb_cream,
        roughness_map=r_cream,
        normal_map=height_to_normal(wrinkle * 0.75 + c_n * 0.25, 4.2),
        normal_strength=1.15,
        coat_weight=0.14,
        coat_roughness=0.34,
        tex_prefix="kshira_santana_cream",
    )
    return mat_vessel, mat_milk, mat_cream


def build_kadhai_vessel(col: bpy.types.Collection, mat: bpy.types.Material) -> bpy.types.Object:
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")

    # Closed lathe profile (outer bottom -> outer wall -> flared rim lip -> inner wall -> inner bottom)
    profile = [
        (0.000, 0.000),
        (0.105, 0.000),
        (0.155, 0.012),
        (0.205, 0.040),
        (0.242, 0.082),
        (0.264, 0.132),
        (0.274, 0.172),
        (0.285, 0.184),  # flared rim outer
        (0.286, 0.194),
        (0.272, 0.197),  # rim crest
        (0.261, 0.186),  # inner lip
        (0.252, 0.136),
        (0.230, 0.088),
        (0.193, 0.049),
        (0.145, 0.023),
        (0.095, 0.012),
        (0.000, 0.011),
    ]
    n_seg = 40
    rings = []
    for ri, (rad, z) in enumerate(profile):
        if rad <= 1e-5:
            rings.append([bm.verts.new((0.0, 0.0, z))])
        else:
            row = []
            for si in range(n_seg):
                ang = 2.0 * math.pi * si / n_seg
                row.append(bm.verts.new((rad * math.cos(ang), rad * math.sin(ang), z)))
            rings.append(row)

    for ri in range(len(rings) - 1):
        r0 = rings[ri]
        r1 = rings[ri + 1]
        v0 = ri / (len(rings) - 1)
        v1 = (ri + 1) / (len(rings) - 1)
        if len(r0) == 1:
            for si in range(n_seg):
                sn = (si + 1) % n_seg
                f = bm.faces.new([r0[0], r1[sn], r1[si]])
                f.smooth = True
                for loop, uv_c in zip(f.loops, [(si / n_seg, v0), ((si + 1) / n_seg, v1), (si / n_seg, v1)]):
                    loop[uv].uv = uv_c
        elif len(r1) == 1:
            for si in range(n_seg):
                sn = (si + 1) % n_seg
                f = bm.faces.new([r0[si], r0[sn], r1[0]])
                f.smooth = True
                for loop, uv_c in zip(f.loops, [(si / n_seg, v0), ((si + 1) / n_seg, v0), (si / n_seg, v1)]):
                    loop[uv].uv = uv_c
        else:
            for si in range(n_seg):
                sn = (si + 1) % n_seg
                f = bm.faces.new([r0[si], r0[sn], r1[sn], r1[si]])
                f.smooth = True
                for loop, uv_c in zip(f.loops, [(si / n_seg, v0), ((si + 1) / n_seg, v0), ((si + 1) / n_seg, v1), (si / n_seg, v1)]):
                    loop[uv].uv = uv_c

    return finalize_mesh(bm, "Kadhai_Vessel", col, mat=mat, smooth=True)


def build_handles(col: bpy.types.Collection, mat: bpy.types.Material) -> bpy.types.Object:
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")

    for side in (-1.0, 1.0):
        pts = []
        rads = []
        for k in range(15):
            t = k / 14.0
            ang = math.pi * (t - 0.5)  # -pi/2 .. +pi/2
            x = side * (0.264 + 0.088 * math.cos(ang))
            y = 0.068 * math.sin(ang)
            z = 0.168 + 0.048 * (math.cos(ang) ** 1.35)
            pts.append(Vector((x, y, z)))
            rads.append(0.011 + 0.002 * math.cos(ang))
        add_tube_along_points(bm, pts, rads, sides=8, cap_ends=True, uv_layer=uv)

    return finalize_mesh(bm, "Kadhai_Handles", col, mat=mat, smooth=True)


def build_milk_surface(col: bpy.types.Collection, mat: bpy.types.Material) -> bpy.types.Object:
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")

    max_r = 0.256
    z_base = 0.149
    n_rings = 10
    n_seg = 32
    center_v = bm.verts.new((0.0, 0.0, z_base + 0.0025))
    rings = []
    for ri in range(1, n_rings + 1):
        rr = max_r * (ri / n_rings)
        row = []
        for si in range(n_seg):
            ang = 2.0 * math.pi * si / n_seg
            x = rr * math.cos(ang)
            y = rr * math.sin(ang)
            ripple = 0.0028 * math.sin(rr * 58.0) * math.cos(ang * 3.0) + 0.0020 * math.sin((x + y) * 32.0)
            row.append(bm.verts.new((x, y, z_base + ripple)))
        rings.append(row)

    for si in range(n_seg):
        sn = (si + 1) % n_seg
        f = bm.faces.new([center_v, rings[0][si], rings[0][sn]])
        f.smooth = True
        for loop in f.loops:
            p = loop.vert.co
            loop[uv].uv = (p.x / (2 * max_r) + 0.5, p.y / (2 * max_r) + 0.5)

    for ri in range(len(rings) - 1):
        r0 = rings[ri]
        r1 = rings[ri + 1]
        for si in range(n_seg):
            sn = (si + 1) % n_seg
            f = bm.faces.new([r0[si], r1[si], r1[sn], r0[sn]])
            f.smooth = True
            for loop in f.loops:
                p = loop.vert.co
                loop[uv].uv = (p.x / (2 * max_r) + 0.5, p.y / (2 * max_r) + 0.5)

    return finalize_mesh(bm, "Milk_Surface", col, mat=mat, smooth=True)


def build_santana_sheet(
    name: str,
    col: bpy.types.Collection,
    mat: bpy.types.Material,
    radius: float,
    z_base: float,
    thickness: float,
    lift_peak: float,
    lift_center: tuple,
    seed_phase: float,
    n_grid: int = 16,
) -> bpy.types.Object:
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")

    # Build disc grid (top & bottom skin sheet with solid rim thickness)
    top_verts = {}
    bot_verts = {}
    lx, ly = lift_center

    def height_fn(x: float, y: float) -> float:
        r = math.hypot(x, y)
        dx = x - lx
        dy = y - ly
        d_lift = math.hypot(dx, dy)
        ang = math.atan2(dy, dx)
        # Flat-topped draped sheet lift (avoids pointy meringue cone)
        lift_raw = math.exp(-((d_lift / (radius * 0.62)) ** 2.4))
        drape_ribs = 1.0 + 0.16 * math.sin(ang * 5.0 + seed_phase) + 0.10 * math.cos(ang * 9.0 - seed_phase)
        lift = lift_peak * lift_raw * (0.86 + 0.14 * drape_ribs)
        # Organic boiling-milk malai skin folds radiating from lift zone
        wrinkle = 0.0082 * math.sin(d_lift * 64.0 + seed_phase + 0.8 * math.sin(ang * 4.0)) * math.exp(-d_lift * 2.2)
        fold = 0.0052 * math.sin(x * 34.0 - y * 21.0 + seed_phase * 1.7) + 0.0028 * math.cos(x * 19.0 + y * 42.0)
        edge_curl = 0.0045 * ((r / radius) ** 3)
        return z_base + lift + wrinkle + fold + edge_curl

    # Higher concentric resolution so malai folds read crisply
    n_rad = 12
    n_ang = 32
    def radial_r(ang: float, frac: float) -> float:
        wobble = 1.0 + 0.045 * math.sin(ang * 3.0 + seed_phase) + 0.025 * math.cos(ang * 5.0 - seed_phase)
        return radius * frac * wobble

    ct = bm.verts.new((0.0, 0.0, height_fn(0.0, 0.0) + thickness * 0.5))
    cb = bm.verts.new((0.0, 0.0, height_fn(0.0, 0.0) - thickness * 0.5))
    top_rings = []
    bot_rings = []
    for ri in range(1, n_rad + 1):
        frac = ri / n_rad
        tr, br = [], []
        for si in range(n_ang):
            ang = 2.0 * math.pi * si / n_ang
            rr = radial_r(ang, frac)
            x = rr * math.cos(ang)
            y = rr * math.sin(ang)
            zh = height_fn(x, y)
            tr.append(bm.verts.new((x, y, zh + thickness * 0.5)))
            br.append(bm.verts.new((x, y, zh - thickness * 0.5)))
        top_rings.append(tr)
        bot_rings.append(br)

    def assign_uv(f):
        f.smooth = True
        for loop in f.loops:
            p = loop.vert.co
            loop[uv].uv = (p.x / (2 * radius) + 0.5, p.y / (2 * radius) + 0.5)

    for si in range(n_ang):
        sn = (si + 1) % n_ang
        assign_uv(bm.faces.new([ct, top_rings[0][si], top_rings[0][sn]]))
        assign_uv(bm.faces.new([cb, bot_rings[0][sn], bot_rings[0][si]]))

    for ri in range(n_rad - 1):
        for si in range(n_ang):
            sn = (si + 1) % n_ang
            assign_uv(bm.faces.new([top_rings[ri][si], top_rings[ri + 1][si], top_rings[ri + 1][sn], top_rings[ri][sn]]))
            assign_uv(bm.faces.new([bot_rings[ri][si], bot_rings[ri][sn], bot_rings[ri + 1][sn], bot_rings[ri + 1][si]]))

    # Outer rim strip closing top <-> bottom
    t_out = top_rings[-1]
    b_out = bot_rings[-1]
    for si in range(n_ang):
        sn = (si + 1) % n_ang
        assign_uv(bm.faces.new([b_out[si], b_out[sn], t_out[sn], t_out[si]]))

    return finalize_mesh(bm, name, col, mat=mat, smooth=True)


def build_kshira_santana(save_files: bool = True) -> List[bpy.types.Object]:
    reset_scene()
    col = ensure_collection("COL_KshiraSantana")
    mat_vessel, mat_milk, mat_cream = create_kshira_materials()

    objs = [
        build_kadhai_vessel(col, mat_vessel),
        build_handles(col, mat_vessel),
        build_milk_surface(col, mat_milk),
        build_santana_sheet("Santana_Layer_01", col, mat_cream, radius=0.232, z_base=0.155, thickness=0.0040, lift_peak=0.015, lift_center=(-0.06, 0.04), seed_phase=0.4),
        build_santana_sheet("Santana_Layer_02", col, mat_cream, radius=0.198, z_base=0.164, thickness=0.0042, lift_peak=0.036, lift_center=(0.07, -0.05), seed_phase=1.8),
        build_santana_sheet("Santana_Layer_03", col, mat_cream, radius=0.152, z_base=0.173, thickness=0.0045, lift_peak=0.058, lift_center=(0.03, -0.02), seed_phase=3.2),
    ]

    if save_files:
        blend_path = save_blend("kshira_santana.blend")
        glb_path = export_glb("kshira_santana.glb", objs)
        print(f"SAVED: {blend_path}")
        print(f"EXPORTED: {glb_path}")
    return objs


if __name__ == "__main__":
    build_kshira_santana(save_files=True)
