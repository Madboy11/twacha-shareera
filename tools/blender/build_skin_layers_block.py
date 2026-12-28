"""Build Twacha-Shareera 7-layer anatomical skin block (skin_layers_block.glb).

Layers (superficial -> deep, monotonically increasing thickness):
  Layer_01_Avabhasini : 0.510 .. 0.544 (0.034 m) pale translucent epidermis
  Layer_02_Lohita     : 0.466 .. 0.510 (0.044 m) reddish vascular papillary dermis
  Layer_03_Shweta     : 0.412 .. 0.466 (0.054 m) pale ivory-cream collagen matrix
  Layer_04_Tamra      : 0.352 .. 0.412 (0.060 m) coppery reddish-brown lamina
  Layer_05_Vedini     : 0.272 .. 0.352 (0.080 m) nerve-rich salmon-rose dermis
  Layer_06_Rohini     : 0.158 .. 0.272 (0.114 m) vascular healing deeper dermis
  Layer_07_Mamsadhara : 0.000 .. 0.158 (0.158 m) fibrous fat + muscle-anchored base

Details:
  Detail_HairFollicle, Detail_SweatGland, Detail_SebaceousGland,
  Detail_Vessels (artery+vein slots), Detail_Nerves, Detail_Adipose, Detail_MuscleBase
"""

from __future__ import annotations

import math
import random
import sys
from pathlib import Path
from typing import Dict, List, Tuple

import bmesh
import bpy
import numpy as np
from mathutils import Euler, Matrix, Vector

SCRIPT_DIR = Path(__file__).resolve().parent
if str(SCRIPT_DIR) not in sys.path:
    sys.path.insert(0, str(SCRIPT_DIR))

from common_utils import (
    add_ellipsoid,
    add_tube_along_points,
    draw_branching_veins,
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

BLOCK_W = 0.72  # X: -0.36 .. +0.36
BLOCK_D = 0.72  # Y: -0.36 .. +0.36 (front face is -Y in Blender => +Z in Godot)
HALF_W = BLOCK_W * 0.5
HALF_D = BLOCK_D * 0.5

# (object_name, mat_name, z_bottom, z_top, wave_amp, wave_phase)
LAYER_SPECS: List[Tuple[str, str, float, float, float, float]] = [
    ("Layer_01_Avabhasini", "MAT_Layer_01_Avabhasini", 0.510, 0.544, 0.0085, 0.0),
    ("Layer_02_Lohita", "MAT_Layer_02_Lohita", 0.466, 0.510, 0.0095, 0.7),
    ("Layer_03_Shweta", "MAT_Layer_03_Shweta", 0.412, 0.466, 0.0080, 1.5),
    ("Layer_04_Tamra", "MAT_Layer_04_Tamra", 0.352, 0.412, 0.0070, 2.2),
    ("Layer_05_Vedini", "MAT_Layer_05_Vedini", 0.272, 0.352, 0.0100, 3.0),
    ("Layer_06_Rohini", "MAT_Layer_06_Rohini", 0.158, 0.272, 0.0110, 3.9),
    ("Layer_07_Mamsadhara", "MAT_Layer_07_Mamsadhara", 0.000, 0.158, 0.0070, 4.7),
]


def interface_z(x: float, y: float, z_base: float, amp: float, phase: float) -> float:
    """Shared deterministic height wave so adjacent layers lock cleanly."""
    if z_base <= 0.001:
        return 0.0
    nx = x / HALF_W
    ny = y / HALF_D
    w1 = math.sin(nx * 2.1 + phase) * math.cos(ny * 1.9 - phase * 0.6)
    w2 = 0.45 * math.sin((nx + ny) * 3.8 + phase * 1.4)
    w3 = 0.22 * math.cos((nx - ny) * 5.2 - phase * 0.8)
    return z_base + amp * (w1 + w2 + w3) * 0.65


def _build_split_texture(
    top_rgb: np.ndarray,
    side_rgb: np.ndarray,
    top_h: np.ndarray,
    side_h: np.ndarray,
    top_r: np.ndarray,
    side_r: np.ndarray,
) -> Tuple[np.ndarray, np.ndarray, np.ndarray]:
    """Combines top surface (upper half v=0.5..1) and cutaway side (lower half v=0..0.5)."""
    # In image row order: row 0 = v=1.0 (top half), row H-1 = v=0.0 (bottom half)
    albedo = np.concatenate([top_rgb, side_rgb], axis=0)
    height = np.concatenate([top_h, side_h], axis=0)
    rough = np.concatenate([top_r, side_r], axis=0)
    return albedo, height, rough


def create_layer_materials() -> Dict[str, bpy.types.Material]:
    sz_w, sz_h = 512, 256  # combined 512x512 texture per layer
    mats: Dict[str, bpy.types.Material] = {}

    # 1. Avabhasini — pale translucent peach epidermis with subtle skin furrows/pores
    n1 = fbm2d(sz_h, sz_w, 6, 6, 4, seed=101)
    cell = voronoi_cells(sz_h, sz_w, 120, seed=102)
    pores = (voronoi_cells(sz_h, sz_w, 260, seed=103) < 0.08).astype(np.float32)
    top_rgb = lerp_color((0.91, 0.77, 0.69), (0.97, 0.88, 0.82), n1 * 0.65 + cell * 0.35)
    top_rgb -= pores[..., None] * 0.06
    side_n = fbm2d(sz_h, sz_w, 10, 6, 4, seed=104)
    side_rgb = lerp_color((0.86, 0.70, 0.62), (0.96, 0.85, 0.78), side_n * 0.7 + cell * 0.3)
    top_h = 0.55 * n1 + 0.45 * cell - 0.15 * pores
    side_h = side_n * 0.65 + cell * 0.35
    top_r = np.clip(0.24 + 0.14 * (1.0 - n1), 0.18, 0.45)
    side_r = np.clip(0.32 + 0.16 * side_n, 0.25, 0.55)
    a, h, r = _build_split_texture(top_rgb, side_rgb, top_h, side_h, top_r, side_r)
    mats["MAT_Layer_01_Avabhasini"] = make_pbr_material(
        "MAT_Layer_01_Avabhasini",
        albedo_rgb=a,
        roughness_map=r,
        normal_map=height_to_normal(h, 2.6),
        normal_strength=0.72,
        alpha=0.78,
        coat_weight=0.30,
        coat_roughness=0.22,
        tex_prefix="skin_01_avabhasini",
    )

    # 2. Lohita — reddish coral vascular dermis with fine branching capillary tracery
    n2 = fbm2d(sz_h, sz_w, 7, 7, 4, seed=201)
    cap_top = draw_branching_veins(sz_h, sz_w, 10, seed=202, thickness=1.5)
    cap_side = draw_branching_veins(sz_h, sz_w, 10, seed=203, thickness=1.6, horizontal_bias=0.7)
    spongy = voronoi_cells(sz_h, sz_w, 170, seed=204)
    top_rgb = lerp_color((0.76, 0.31, 0.29), (0.91, 0.54, 0.48), n2 * 0.6 + spongy * 0.4)
    top_rgb = top_rgb * (1.0 - 0.35 * cap_top[..., None]) + np.array([0.62, 0.11, 0.12], dtype=np.float32) * (0.35 * cap_top[..., None])
    side_rgb = lerp_color((0.71, 0.26, 0.25), (0.90, 0.51, 0.46), spongy * 0.55 + n2 * 0.45)
    side_rgb = side_rgb * (1.0 - 0.42 * cap_side[..., None]) + np.array([0.58, 0.09, 0.11], dtype=np.float32) * (0.42 * cap_side[..., None])
    top_h = 0.5 * n2 + 0.35 * spongy + 0.25 * cap_top
    side_h = 0.45 * spongy + 0.4 * n2 + 0.2 * cap_side
    top_r = np.clip(0.36 + 0.18 * (1.0 - spongy), 0.28, 0.62)
    side_r = np.clip(0.42 + 0.18 * n2, 0.32, 0.66)
    a, h, r = _build_split_texture(top_rgb, side_rgb, top_h, side_h, top_r, side_r)
    mats["MAT_Layer_02_Lohita"] = make_pbr_material(
        "MAT_Layer_02_Lohita",
        albedo_rgb=a,
        roughness_map=r,
        normal_map=height_to_normal(h, 3.0),
        normal_strength=0.85,
        coat_weight=0.14,
        coat_roughness=0.35,
        tex_prefix="skin_02_lohita",
    )

    # 3. Shweta — pale ivory-cream woven fibrous collagen sheet
    n3 = fbm2d(sz_h, sz_w, 8, 8, 4, seed=301)
    fiber_top = fbm2d(sz_h, sz_w, 4, 24, 3, seed=302)
    fiber_side = fbm2d(sz_h, sz_w, 16, 6, 4, seed=303)
    cell3 = voronoi_cells(sz_h, sz_w, 140, seed=304)
    top_rgb = lerp_color((0.87, 0.82, 0.72), (0.97, 0.94, 0.88), n3 * 0.45 + fiber_top * 0.55)
    side_rgb = lerp_color((0.83, 0.77, 0.66), (0.96, 0.92, 0.85), fiber_side * 0.6 + cell3 * 0.4)
    top_h = 0.55 * fiber_top + 0.45 * n3
    side_h = 0.6 * fiber_side + 0.4 * cell3
    top_r = np.clip(0.50 + 0.20 * (1.0 - n3), 0.40, 0.76)
    side_r = np.clip(0.56 + 0.18 * fiber_side, 0.45, 0.80)
    a, h, r = _build_split_texture(top_rgb, side_rgb, top_h, side_h, top_r, side_r)
    mats["MAT_Layer_03_Shweta"] = make_pbr_material(
        "MAT_Layer_03_Shweta",
        albedo_rgb=a,
        roughness_map=r,
        normal_map=height_to_normal(h, 2.8),
        normal_strength=0.80,
        tex_prefix="skin_03_shweta",
    )

    # 4. Tamra — burnished coppery reddish-brown translucent organic membrane
    n4 = fbm2d(sz_h, sz_w, 5, 5, 4, seed=401)
    streak4 = fbm2d(sz_h, sz_w, 12, 4, 3, seed=402)
    top_rgb = lerp_color((0.55, 0.23, 0.13), (0.80, 0.44, 0.26), n4 * 0.7 + streak4 * 0.3)
    side_rgb = lerp_color((0.46, 0.18, 0.09), (0.74, 0.36, 0.20), streak4 * 0.6 + n4 * 0.4)
    top_h = 0.65 * n4 + 0.35 * streak4
    side_h = 0.6 * streak4 + 0.4 * n4
    top_r = np.clip(0.28 + 0.14 * (1.0 - n4), 0.22, 0.48)
    side_r = np.clip(0.32 + 0.16 * streak4, 0.25, 0.52)
    a, h, r = _build_split_texture(top_rgb, side_rgb, top_h, side_h, top_r, side_r)
    mats["MAT_Layer_04_Tamra"] = make_pbr_material(
        "MAT_Layer_04_Tamra",
        albedo_rgb=a,
        roughness_map=r,
        normal_map=height_to_normal(h, 2.2),
        normal_strength=0.65,
        metallic=0.14,
        coat_weight=0.25,
        coat_roughness=0.26,
        tex_prefix="skin_04_tamra",
    )

    # 5. Vedini — nerve-rich salmon-rose fibrous layer with embedded golden nerve filaments
    n5 = fbm2d(sz_h, sz_w, 6, 6, 4, seed=501)
    fib5 = fbm2d(sz_h, sz_w, 14, 5, 4, seed=502)
    nerve_top = draw_branching_veins(sz_h, sz_w, 12, seed=503, thickness=1.5)
    nerve_side = draw_branching_veins(sz_h, sz_w, 14, seed=504, thickness=1.6, horizontal_bias=0.8)
    top_rgb = lerp_color((0.77, 0.46, 0.40), (0.91, 0.66, 0.58), n5 * 0.6 + fib5 * 0.4)
    side_rgb = lerp_color((0.72, 0.40, 0.35), (0.89, 0.62, 0.54), fib5 * 0.6 + n5 * 0.4)
    gold = np.array([0.95, 0.80, 0.28], dtype=np.float32)
    top_rgb = top_rgb * (1.0 - 0.82 * nerve_top[..., None]) + gold * (0.82 * nerve_top[..., None])
    side_rgb = side_rgb * (1.0 - 0.88 * nerve_side[..., None]) + gold * (0.88 * nerve_side[..., None])
    top_h = 0.45 * n5 + 0.3 * fib5 + 0.4 * nerve_top
    side_h = 0.45 * fib5 + 0.25 * n5 + 0.45 * nerve_side
    top_r = np.clip(0.44 + 0.16 * (1.0 - n5) - 0.10 * nerve_top, 0.26, 0.66)
    side_r = np.clip(0.46 + 0.16 * fib5 - 0.10 * nerve_side, 0.28, 0.68)
    a, h, r = _build_split_texture(top_rgb, side_rgb, top_h, side_h, top_r, side_r)
    mats["MAT_Layer_05_Vedini"] = make_pbr_material(
        "MAT_Layer_05_Vedini",
        albedo_rgb=a,
        roughness_map=r,
        normal_map=height_to_normal(h, 3.2),
        normal_strength=0.90,
        tex_prefix="skin_05_vedini",
    )

    # 6. Rohini — deeper pink-rose cellular healing dermis with rich capillary tracery
    n6 = fbm2d(sz_h, sz_w, 6, 6, 4, seed=601)
    cell6 = voronoi_cells(sz_h, sz_w, 160, seed=602)
    art6 = draw_branching_veins(sz_h, sz_w, 9, seed=603, thickness=1.8, horizontal_bias=0.6)
    vein6 = draw_branching_veins(sz_h, sz_w, 7, seed=604, thickness=1.5, horizontal_bias=0.6)
    top_rgb = lerp_color((0.76, 0.40, 0.42), (0.91, 0.63, 0.63), cell6 * 0.55 + n6 * 0.45)
    side_rgb = lerp_color((0.72, 0.35, 0.38), (0.90, 0.60, 0.60), cell6 * 0.5 + n6 * 0.5)
    art_col = np.array([0.78, 0.11, 0.14], dtype=np.float32)
    vein_col = np.array([0.14, 0.28, 0.65], dtype=np.float32)
    side_rgb = side_rgb * (1.0 - 0.68 * art6[..., None]) + art_col * (0.68 * art6[..., None])
    side_rgb = side_rgb * (1.0 - 0.58 * vein6[..., None]) + vein_col * (0.58 * vein6[..., None])
    top_h = 0.55 * cell6 + 0.45 * n6
    side_h = 0.45 * cell6 + 0.3 * n6 + 0.3 * art6 + 0.2 * vein6
    top_r = np.clip(0.38 + 0.18 * (1.0 - cell6), 0.28, 0.62)
    side_r = np.clip(0.40 + 0.18 * n6, 0.30, 0.64)
    a, h, r = _build_split_texture(top_rgb, side_rgb, top_h, side_h, top_r, side_r)
    mats["MAT_Layer_06_Rohini"] = make_pbr_material(
        "MAT_Layer_06_Rohini",
        albedo_rgb=a,
        roughness_map=r,
        normal_map=height_to_normal(h, 3.3),
        normal_strength=0.92,
        coat_weight=0.12,
        coat_roughness=0.38,
        tex_prefix="skin_06_rohini",
    )

    # 7. Mamsadhara — fibrous connective cushion transitioning to striated deep red fascia/muscle
    n7 = fbm2d(sz_h, sz_w, 6, 6, 4, seed=701)
    striation = fbm2d(sz_h, sz_w, 24, 4, 4, seed=702)
    grad_y = np.linspace(0.0, 1.0, sz_h, dtype=np.float32)[:, None]  # 0 top (fatty fascia), 1 bottom (deep muscle)
    top_rgb = lerp_color((0.86, 0.69, 0.34), (0.94, 0.80, 0.44), n7 * 0.6 + voronoi_cells(sz_h, sz_w, 120, 703) * 0.4)
    side_fat = lerp_color((0.84, 0.67, 0.30), (0.95, 0.82, 0.45), n7)
    side_mus = lerp_color((0.46, 0.13, 0.13), (0.72, 0.26, 0.25), striation * 0.72 + n7 * 0.28)
    fascia_line = np.exp(-((grad_y - 0.36) / 0.05) ** 2)
    blend = np.clip((grad_y - 0.34) / 0.10, 0.0, 1.0)[..., None]
    side_rgb = side_fat * (1.0 - blend) + side_mus * blend
    side_rgb = side_rgb * (1.0 - 0.45 * fascia_line[..., None]) + np.array([0.92, 0.84, 0.79], dtype=np.float32) * (0.45 * fascia_line[..., None])
    top_h = 0.5 * n7 + 0.5 * voronoi_cells(sz_h, sz_w, 120, 703)
    side_h = 0.65 * striation + 0.35 * n7
    top_r = np.clip(0.42 + 0.16 * (1.0 - n7), 0.32, 0.62)
    side_r = np.clip(0.40 + 0.20 * striation, 0.30, 0.66)
    a, h, r = _build_split_texture(top_rgb, side_rgb, top_h, side_h, top_r, side_r)
    mats["MAT_Layer_07_Mamsadhara"] = make_pbr_material(
        "MAT_Layer_07_Mamsadhara",
        albedo_rgb=a,
        roughness_map=r,
        normal_map=height_to_normal(h, 3.4),
        normal_strength=0.95,
        tex_prefix="skin_07_mamsadhara",
    )

    # --- Detail materials ---
    mats["MAT_Hair"] = make_pbr_material(
        "MAT_Hair",
        base_color=(0.11, 0.07, 0.05, 1.0),
        roughness=0.38,
        specular_ior=0.6,
    )
    mats["MAT_SweatGland"] = make_pbr_material(
        "MAT_SweatGland",
        base_color=(0.86, 0.67, 0.74, 1.0),
        roughness=0.34,
        coat_weight=0.28,
    )
    mats["MAT_Sebaceous"] = make_pbr_material(
        "MAT_Sebaceous",
        base_color=(0.93, 0.82, 0.58, 1.0),
        roughness=0.40,
        coat_weight=0.18,
    )
    mats["MAT_Artery"] = make_pbr_material(
        "MAT_Artery",
        base_color=(0.79, 0.11, 0.14, 1.0),
        roughness=0.28,
        coat_weight=0.35,
    )
    mats["MAT_Vein"] = make_pbr_material(
        "MAT_Vein",
        base_color=(0.12, 0.27, 0.66, 1.0),
        roughness=0.30,
        coat_weight=0.32,
    )
    mats["MAT_Nerves"] = make_pbr_material(
        "MAT_Nerves",
        base_color=(0.95, 0.79, 0.24, 1.0),
        roughness=0.32,
        coat_weight=0.18,
        emission_color=(0.95, 0.75, 0.20, 1.0),
        emission_strength=0.12,
    )
    ad_n = fbm2d(256, 256, 8, 8, 3, seed=801)
    ad_c = voronoi_cells(256, 256, 80, seed=802)
    ad_rgb = lerp_color((0.88, 0.68, 0.18), (0.98, 0.86, 0.38), ad_n * 0.5 + ad_c * 0.5)
    mats["MAT_Adipose"] = make_pbr_material(
        "MAT_Adipose",
        albedo_rgb=ad_rgb,
        roughness_map=np.clip(0.30 + 0.18 * (1.0 - ad_n), 0.22, 0.54),
        normal_map=height_to_normal(ad_c * 0.7 + ad_n * 0.3, 2.2),
        normal_strength=0.65,
        coat_weight=0.24,
        tex_prefix="skin_detail_adipose",
    )
    ms_s = fbm2d(256, 256, 28, 4, 4, seed=901)
    ms_n = fbm2d(256, 256, 6, 6, 3, seed=902)
    ms_rgb = lerp_color((0.48, 0.12, 0.12), (0.78, 0.28, 0.26), ms_s * 0.78 + ms_n * 0.22)
    mats["MAT_MuscleBase"] = make_pbr_material(
        "MAT_MuscleBase",
        albedo_rgb=ms_rgb,
        roughness_map=np.clip(0.36 + 0.22 * (1.0 - ms_s), 0.26, 0.62),
        normal_map=height_to_normal(ms_s * 0.8 + ms_n * 0.2, 3.6),
        normal_strength=0.95,
        tex_prefix="skin_detail_muscle",
    )
    return mats


def build_layer_slab(
    name: str,
    mat: bpy.types.Material,
    z_bot: float,
    z_top: float,
    amp_bot: float,
    phase_bot: float,
    amp_top: float,
    phase_top: float,
    col: bpy.types.Collection,
    nx: int = 12,
    ny: int = 12,
) -> bpy.types.Object:
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")

    # Tiny seam inset so horizontal strata read sharply even without AO
    inset = 0.0012
    xs = [-HALF_W + inset + (BLOCK_W - 2 * inset) * i / nx for i in range(nx + 1)]
    ys = [-HALF_D + inset + (BLOCK_D - 2 * inset) * j / ny for j in range(ny + 1)]

    top_grid: List[List[bmesh.types.BMVert]] = []
    bot_grid: List[List[bmesh.types.BMVert]] = []
    gap_pad = 0.00025 if z_bot > 0.001 else 0.0  # avoid z-fighting on contact seams

    for j, y in enumerate(ys):
        t_row = []
        b_row = []
        for i, x in enumerate(xs):
            zt = interface_z(x, y, z_top, amp_top, phase_top) - gap_pad
            zb = interface_z(x, y, z_bot, amp_bot, phase_bot) + gap_pad
            t_row.append(bm.verts.new((x, y, zt)))
            b_row.append(bm.verts.new((x, y, zb)))
        top_grid.append(t_row)
        bot_grid.append(b_row)

    # Top faces (UV mapped to upper half v: 0.52..0.98)
    for j in range(ny):
        v0 = 0.52 + 0.46 * (j / ny)
        v1 = 0.52 + 0.46 * ((j + 1) / ny)
        for i in range(nx):
            u0 = 0.02 + 0.96 * (i / nx)
            u1 = 0.02 + 0.96 * ((i + 1) / nx)
            f = bm.faces.new([top_grid[j][i], top_grid[j][i + 1], top_grid[j + 1][i + 1], top_grid[j + 1][i]])
            f.smooth = True
            for loop, uv in zip(f.loops, [(u0, v0), (u1, v0), (u1, v1), (u0, v1)]):
                loop[uv_layer].uv = uv

    # Bottom faces (reversed winding, mapped to upper half too)
    for j in range(ny):
        v0 = 0.52 + 0.46 * (j / ny)
        v1 = 0.52 + 0.46 * ((j + 1) / ny)
        for i in range(nx):
            u0 = 0.02 + 0.96 * (i / nx)
            u1 = 0.02 + 0.96 * ((i + 1) / nx)
            f = bm.faces.new([bot_grid[j][i], bot_grid[j + 1][i], bot_grid[j + 1][i + 1], bot_grid[j][i + 1]])
            f.smooth = True
            for loop, uv in zip(f.loops, [(u0, v0), (u0, v1), (u1, v1), (u1, v0)]):
                loop[uv_layer].uv = uv

    def make_side_quad(v_b0, v_b1, v_t1, v_t0, u0: float, u1: float) -> None:
        # Side faces map to lower half v: 0.02..0.48
        f = bm.faces.new([v_b0, v_b1, v_t1, v_t0])
        f.smooth = False
        for loop, uv in zip(f.loops, [(u0, 0.02), (u1, 0.02), (u1, 0.48), (u0, 0.48)]):
            loop[uv_layer].uv = uv

    # Front (-Y, j=0) facing outward (-Y)
    for i in range(nx):
        make_side_quad(bot_grid[0][i], bot_grid[0][i + 1], top_grid[0][i + 1], top_grid[0][i], i / nx, (i + 1) / nx)
    # Back (+Y, j=ny)
    for i in range(nx):
        make_side_quad(bot_grid[ny][i + 1], bot_grid[ny][i], top_grid[ny][i], top_grid[ny][i + 1], i / nx, (i + 1) / nx)
    # Left (-X, i=0)
    for j in range(ny):
        make_side_quad(bot_grid[j + 1][0], bot_grid[j][0], top_grid[j][0], top_grid[j + 1][0], j / ny, (j + 1) / ny)
    # Right (+X, i=nx)
    for j in range(ny):
        make_side_quad(bot_grid[j][nx], bot_grid[j + 1][nx], top_grid[j + 1][nx], top_grid[j][nx], j / ny, (j + 1) / ny)

    # Subtle bevel along outer slab corners? Split edge crispness works better with flat sides + smooth top
    obj = finalize_mesh(bm, name, col, mat=mat, smooth=False, recalc_normals=True)
    # Preserve smooth top/bottom while keeping sharp cutaway rim edges
    for poly in obj.data.polygons:
        poly.use_smooth = abs(poly.normal.z) > 0.55
    obj.data.update()
    return obj


def build_hair_follicles(col: bpy.types.Collection, mat_hair: bpy.types.Material) -> bpy.types.Object:
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    rng = random.Random(42)

    # Surface protruding fine hairs across top of Avabhasini
    surface_roots = [
        (-0.22, -0.18), (-0.08, -0.05), (0.14, -0.16), (0.24, -0.02),
        (-0.18, 0.14), (0.04, 0.18), (0.22, 0.22), (-0.04, -0.24),
        (0.11, 0.04), (-0.26, 0.02),
    ]
    for rx, ry in surface_roots:
        z0 = interface_z(rx, ry, 0.544, 0.0085, 0.0) - 0.005
        lean_x = rng.uniform(-0.042, 0.048)
        lean_y = rng.uniform(-0.025, 0.032)
        height = rng.uniform(0.068, 0.115)
        pts = [
            Vector((rx, ry, z0)),
            Vector((rx + lean_x * 0.22, ry + lean_y * 0.22, z0 + height * 0.35)),
            Vector((rx + lean_x * 0.62, ry + lean_y * 0.62, z0 + height * 0.74)),
            Vector((rx + lean_x, ry + lean_y, z0 + height)),
        ]
        rads = [0.0028, 0.0020, 0.0012, 0.0004]
        add_tube_along_points(bm, pts, rads, sides=5, cap_ends=True, uv_layer=uv)

    # Cutaway follicles exposed on front (-Y) and right (+X) walls — tucked above vessel trunk
    cutaway_specs = [
        (Vector((-0.20, -HALF_D - 0.0035, 0.226)), Vector((0.0, -1.0, 0.0)), 0.052),
        (Vector((0.08, -HALF_D - 0.0035, 0.220)), Vector((0.0, -1.0, 0.0)), -0.046),
        (Vector((0.26, -HALF_D - 0.0035, 0.232)), Vector((0.0, -1.0, 0.0)), -0.034),
        (Vector((HALF_W + 0.0035, -0.14, 0.224)), Vector((1.0, 0.0, 0.0)), 0.048),
        (Vector((HALF_W + 0.0035, 0.16, 0.230)), Vector((1.0, 0.0, 0.0)), -0.042),
    ]
    for base, out_n, drift in cutaway_specs:
        is_front = abs(out_n.y) > 0.5
        # Teardrop root bulb tucked cleanly inside Rohini
        add_ellipsoid(bm, base, Vector((0.0115, 0.0085, 0.0185)) if is_front else Vector((0.0085, 0.0115, 0.0185)), segments=8, rings=5, uv_layer=uv)
        pts = []
        rads = []
        for k in range(10):
            t = k / 9.0
            z = base.z + 0.010 + t * 0.390
            curve = drift * (t ** 1.15) + 0.008 * math.sin(t * math.pi * 1.4)
            p = base.copy()
            p.z = z
            if is_front:
                p.x += curve
                if t > 0.80:
                    p.y += (t - 0.80) * 0.07
            else:
                p.y += curve
                if t > 0.80:
                    p.x -= (t - 0.80) * 0.07
            pts.append(p)
            if t < 0.80:
                rads.append(0.0052 * (1.0 - 0.52 * t))
            else:
                rads.append(max(0.0005, 0.0024 * (1.0 - (t - 0.80) * 4.2)))
        add_tube_along_points(bm, pts, rads, sides=6, cap_ends=True, uv_layer=uv)

    return finalize_mesh(bm, "Detail_HairFollicle", col, mat=mat_hair, smooth=True)


def build_sweat_glands(col: bpy.types.Collection, mat_gland: bpy.types.Material) -> bpy.types.Object:
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")

    anchors = [
        (Vector((-0.07, -HALF_D - 0.004, 0.228)), True),
        (Vector((0.18, -HALF_D - 0.004, 0.222)), True),
        (Vector((HALF_W + 0.004, 0.01, 0.225)), False),
    ]
    for center, is_front in anchors:
        pts: List[Vector] = []
        rads: List[float] = []
        # Dense 3D folded eccrine gland coil ball (fills center cleanly like reference diagram)
        for k in range(38):
            t = k / 37.0
            ang = t * 8.2 * math.pi
            rad = 0.019 * (0.18 + 0.82 * math.sin(t * math.pi * 0.92))
            off_along = math.cos(ang) * rad
            off_z = math.sin(ang) * rad * 0.92 + 0.006 * math.sin(ang * 2.3)
            off_out = math.sin(ang * 1.7 + 0.6) * 0.0055
            p = center.copy()
            if is_front:
                p.x += off_along
                p.y -= 0.003 + off_out
            else:
                p.y += off_along
                p.x += 0.003 + off_out
            p.z += off_z
            pts.append(p)
            rads.append(0.0048)
        # Ascending gently sinusoidal duct to Avabhasini surface
        last = pts[-1]
        for k in range(1, 16):
            t = k / 15.0
            p = last.copy()
            p.z = last.z + t * (0.541 - last.z)
            wave = math.sin(t * 5.2 * math.pi) * 0.009 + math.cos(t * 2.4 * math.pi) * 0.004
            if is_front:
                p.x += wave
                p.y = -HALF_D - 0.004
            else:
                p.y += wave
                p.x = HALF_W + 0.004
            pts.append(p)
            rads.append(0.0028 * (1.0 - 0.25 * t))
        add_tube_along_points(bm, pts, rads, sides=5, cap_ends=True, uv_layer=uv)

    return finalize_mesh(bm, "Detail_SweatGland", col, mat=mat_gland, smooth=True)


def build_sebaceous_glands(col: bpy.types.Collection, mat_seb: bpy.types.Material) -> bpy.types.Object:
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    rng = random.Random(77)

    clusters = [
        (Vector((-0.165, -HALF_D - 0.006, 0.390)), True),
        (Vector((0.052, -HALF_D - 0.006, 0.375)), True),
        (Vector((0.232, -HALF_D - 0.006, 0.395)), True),
        (Vector((HALF_W + 0.006, -0.112, 0.388)), False),
        (Vector((HALF_W + 0.006, 0.132, 0.392)), False),
    ]
    for base, is_front in clusters:
        for _ in range(7):
            ox = rng.uniform(-0.014, 0.014)
            oz = rng.uniform(-0.016, 0.016)
            oy = rng.uniform(-0.004, 0.004)
            p = base.copy()
            if is_front:
                p += Vector((ox, oy, oz))
            else:
                p += Vector((oy, ox, oz))
            rr = rng.uniform(0.0085, 0.0135)
            add_ellipsoid(bm, p, Vector((rr, rr * 0.85, rr * 1.1)), segments=7, rings=4, uv_layer=uv)

    return finalize_mesh(bm, "Detail_SebaceousGland", col, mat=mat_seb, smooth=True)


def build_vessels(
    col: bpy.types.Collection,
    mat_artery: bpy.types.Material,
    mat_vein: bpy.types.Material,
) -> bpy.types.Object:
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")

    def add_tree(points: List[Vector], r0: float, r1: float, mat_idx: int) -> None:
        rads = [r0 + (r1 - r0) * (i / max(len(points) - 1, 1)) for i in range(len(points))]
        add_tube_along_points(bm, points, rads, sides=5, cap_ends=True, mat_index=mat_idx, uv_layer=uv)

    # Front (-Y) Arterial trunk (mat 0) & Venous trunk (mat 1)
    y_f = -HALF_D - 0.0055
    art_f = [Vector((-0.34 + 0.68 * t, y_f, 0.184 + 0.012 * math.sin(t * 7.0))) for t in [i / 12 for i in range(13)]]
    vein_f = [Vector((-0.34 + 0.68 * t, y_f - 0.001, 0.172 + 0.010 * math.cos(t * 6.2))) for t in [i / 12 for i in range(13)]]
    add_tree(art_f, 0.0075, 0.0068, 0)
    add_tree(vein_f, 0.0072, 0.0065, 1)

    # Rising organically curved branching arterial/venous capillaries on front face
    def curved_capillary(start: Vector, h_top: float, sweep: float, is_front: bool, phase: float) -> List[Vector]:
        pts = []
        for k in range(8):
            t = k / 7.0
            z = start.z + (h_top - start.z) * t
            lat = sweep * (t ** 0.85) + 0.014 * math.sin(t * 4.8 + phase)
            if is_front:
                pts.append(Vector((start.x + lat, start.y, z)))
            else:
                pts.append(Vector((start.x, start.y + lat, z)))
        return pts

    for idx_b, (bx, h_top, lean) in enumerate([(-0.27, 0.305, 0.032), (-0.12, 0.398, -0.028), (0.01, 0.495, 0.038), (0.14, 0.345, -0.030), (0.29, 0.478, -0.028)]):
        pts = curved_capillary(Vector((bx, y_f, 0.186)), h_top, lean, True, idx_b * 1.3)
        add_tree(pts, 0.0040, 0.0012, 0)
        sb = curved_capillary(pts[2], pts[2].z + 0.072, -lean * 1.35 + 0.018, True, idx_b * 2.1 + 0.7)
        add_tree(sb, 0.0024, 0.0009, 0)

    for idx_b, (bx, h_top, lean) in enumerate([(-0.21, 0.295, -0.032), (-0.02, 0.372, -0.024), (0.10, 0.455, 0.030), (0.23, 0.312, 0.032)]):
        pts = curved_capillary(Vector((bx, y_f - 0.001, 0.174)), h_top, lean, True, idx_b * 1.7 + 0.5)
        add_tree(pts, 0.0038, 0.0012, 1)

    # Right (+X) Arterial & Venous trunks
    x_r = HALF_W + 0.005
    art_r = [Vector((x_r, -0.345 + 0.69 * t, 0.183 + 0.013 * math.sin(t * 7.2))) for t in [i / 14 for i in range(15)]]
    vein_r = [Vector((x_r + 0.001, -0.345 + 0.69 * t, 0.170 + 0.010 * math.cos(t * 6.4))) for t in [i / 14 for i in range(15)]]
    add_tree(art_r, 0.0064, 0.0058, 0)
    add_tree(vein_r, 0.0062, 0.0056, 1)

    for idx_b, (by, h_top, lean) in enumerate([(-0.22, 0.420, 0.032), (-0.04, 0.335, -0.028), (0.12, 0.482, -0.034), (0.27, 0.365, 0.022)]):
        pts = curved_capillary(Vector((x_r, by, 0.184)), h_top, lean, False, idx_b * 1.5)
        add_tree(pts, 0.0039, 0.0012, 0)
    for idx_b, (by, h_top, lean) in enumerate([(-0.15, 0.345, -0.026), (0.06, 0.398, 0.028), (0.22, 0.320, -0.022)]):
        pts = curved_capillary(Vector((x_r + 0.001, by, 0.172)), h_top, lean, False, idx_b * 1.9 + 0.4)
        add_tree(pts, 0.0037, 0.0011, 1)

    obj = finalize_mesh(bm, "Detail_Vessels", col, mat=None, smooth=True)
    obj.data.materials.append(mat_artery)
    obj.data.materials.append(mat_vein)
    return obj


def build_nerves(col: bpy.types.Collection, mat_nerves: bpy.types.Material) -> bpy.types.Object:
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    rng = random.Random(55)

    # Delicate organic sinusoidal nerve plexus across Vedini (z: 0.278..0.348)
    def place(face_idx: int, u: float, z: float, out_d: float = 0.005) -> Vector:
        if face_idx == 0:
            return Vector((u, -HALF_D - out_d, z))
        elif face_idx == 1:
            return Vector((HALF_W + out_d, u, z))
        return Vector((-HALF_W - out_d, u, z))

    for face_idx in range(3):  # front (-Y), right (+X), left (-X)
        for row in range(3):
            z0 = 0.285 + row * 0.024
            pts = []
            for k in range(18):
                u = -0.345 + 0.69 * (k / 17.0)
                z = z0 + math.sin(u * 17.0 + row * 2.4 + face_idx) * 0.013 + math.cos(u * 31.0 - row) * 0.004
                pts.append(place(face_idx, u, z))
            rads = [0.0024 + 0.0007 * math.sin(k * 1.4) for k in range(18)]
            add_tube_along_points(bm, pts, rads, sides=5, cap_ends=True, uv_layer=uv)

        # Curved ascending forked sensory nerve twigs into Tamra / Shweta
        for k in range(6):
            u0 = -0.27 + k * 0.108 + rng.uniform(-0.018, 0.018)
            z_top = rng.uniform(0.355, 0.432)
            du = rng.uniform(-0.048, 0.048)
            twig = []
            for s in range(7):
                t = s / 6.0
                uu = u0 + du * (t ** 0.9) + 0.012 * math.sin(t * 5.2 + k)
                zz = 0.285 + (z_top - 0.285) * t
                twig.append(place(face_idx, uu, zz))
            add_tube_along_points(bm, twig, [0.0022 * (1.0 - 0.58 * (s / 6.0)) for s in range(7)], sides=5, cap_ends=True, uv_layer=uv)
            # Fine secondary fork branch
            fork_base = twig[2]
            fork_pts = []
            f_du = -du * 0.85 + rng.uniform(-0.015, 0.015)
            for s in range(4):
                t = s / 3.0
                uu = (fork_base.x if face_idx == 0 else fork_base.y) + f_du * t
                zz = fork_base.z + 0.048 * t
                fork_pts.append(place(face_idx, uu, zz))
            add_tube_along_points(bm, fork_pts, [0.0014 * (1.0 - 0.5 * (s / 3.0)) for s in range(4)], sides=5, cap_ends=True, uv_layer=uv)

    return finalize_mesh(bm, "Detail_Nerves", col, mat=mat_nerves, smooth=True)


def build_adipose(col: bpy.types.Collection, mat_adipose: bpy.types.Material) -> bpy.types.Object:
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    rng = random.Random(303)

    # Dense plump golden lobules ringing upper half of Mamsadhara (3 tight rows edge-to-edge)
    per_side = 17
    for side in range(4):
        for row in range(3):
            for i in range(per_side):
                t = -0.345 + 0.69 * (i + 0.45 * (row % 2)) / per_side
                if t > 0.348 or t < -0.348:
                    continue
                z = 0.104 + row * 0.021 + rng.uniform(-0.004, 0.004)
                rx = rng.uniform(0.017, 0.023)
                ry = rng.uniform(0.010, 0.014)
                rz = rng.uniform(0.013, 0.018)
                if side == 0:
                    c = Vector((t, -HALF_D - 0.002, z))
                    rad = Vector((rx, ry, rz))
                elif side == 1:
                    c = Vector((HALF_W + 0.002, t, z))
                    rad = Vector((ry, rx, rz))
                elif side == 2:
                    c = Vector((t, HALF_D + 0.002, z))
                    rad = Vector((rx, ry, rz))
                else:
                    c = Vector((-HALF_W - 0.002, t, z))
                    rad = Vector((ry, rx, rz))
                rot = Euler((rng.uniform(-0.22, 0.22), rng.uniform(-0.22, 0.22), rng.uniform(-0.22, 0.22))).to_matrix()
                add_ellipsoid(bm, c, rad, segments=7, rings=4, rot_matrix=rot, uv_layer=uv)

    return finalize_mesh(bm, "Detail_Adipose", col, mat=mat_adipose, smooth=True)


def build_muscle_base(col: bpy.types.Collection, mat_muscle: bpy.types.Material) -> bpy.types.Object:
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")

    # Compact overlapping organic striated fascia-muscle block (avoids sausage-tube look)
    hw = HALF_W + 0.0025
    hd = HALF_D + 0.0025
    n_seg = 12
    z_rings = 7
    z_lo, z_hi = 0.000, 0.094

    def wall_pt(x: float, y: float, z: float, out_nx: float, out_ny: float) -> Vector:
        # Organic horizontal striated fiber relief
        tz = (z - z_lo) / (z_hi - z_lo)
        bulge = 0.0042 * math.sin(tz * math.pi * 6.0 + (x + y) * 5.0) + 0.0020 * math.cos(tz * math.pi * 11.0 - (x - y) * 8.0)
        wave_z = 0.0025 * math.sin((x + y) * 9.0) * math.sin(tz * math.pi)
        return Vector((x + out_nx * bulge, y + out_ny * bulge, z + wave_z))

    def build_wall(p0, p1, nx, ny):
        grid = []
        for zr in range(z_rings + 1):
            zt = zr / z_rings
            z = z_lo + (z_hi - z_lo) * zt
            row = []
            for s in range(n_seg + 1):
                st = s / n_seg
                px = p0[0] + (p1[0] - p0[0]) * st
                py = p0[1] + (p1[1] - p0[1]) * st
                row.append(bm.verts.new(wall_pt(px, py, z, nx, ny)))
            grid.append(row)
        for zr in range(z_rings):
            for s in range(n_seg):
                f = bm.faces.new([grid[zr][s], grid[zr][s + 1], grid[zr + 1][s + 1], grid[zr + 1][s]])
                f.smooth = True
                u0, u1 = s / n_seg, (s + 1) / n_seg
                v0, v1 = zr / z_rings, (zr + 1) / z_rings
                for loop, uv_c in zip(f.loops, [(u0, v0), (u1, v0), (u1, v1), (u0, v1)]):
                    loop[uv].uv = uv_c

    build_wall((-hw, -hd), (hw, -hd), 0.0, -1.0)
    build_wall((hw, -hd), (hw, hd), 1.0, 0.0)
    build_wall((hw, hd), (-hw, hd), 0.0, 1.0)
    build_wall((-hw, hd), (-hw, -hd), -1.0, 0.0)

    # Bottom cap plate closing muscle anchor
    b0 = bm.verts.new((-hw, -hd, 0.0))
    b1 = bm.verts.new((hw, -hd, 0.0))
    b2 = bm.verts.new((hw, hd, 0.0))
    b3 = bm.verts.new((-hw, hd, 0.0))
    fb = bm.faces.new([b0, b3, b2, b1])
    fb.smooth = False
    for loop, uv_c in zip(fb.loops, [(0, 0), (0, 1), (1, 1), (1, 0)]):
        loop[uv].uv = uv_c

    return finalize_mesh(bm, "Detail_MuscleBase", col, mat=mat_muscle, smooth=True)


def build_skin_layers_block(save_files: bool = True) -> List[bpy.types.Object]:
    reset_scene()
    col_layers = ensure_collection("COL_SkinLayers")
    col_details = ensure_collection("COL_AnatomicalDetails")
    mats = create_layer_materials()
    created: List[bpy.types.Object] = []

    for idx, (name, mat_name, zb, zt, amp, phase) in enumerate(LAYER_SPECS):
        # Bottom wave matches the layer below's top wave!
        if idx < len(LAYER_SPECS) - 1:
            _, _, _, _, amp_b, phase_b = LAYER_SPECS[idx + 1]
        else:
            amp_b, phase_b = 0.0, 0.0
        slab = build_layer_slab(name, mats[mat_name], zb, zt, amp_b, phase_b, amp, phase, col_layers, nx=12, ny=12)
        created.append(slab)

    created.append(build_hair_follicles(col_details, mats["MAT_Hair"]))
    created.append(build_sweat_glands(col_details, mats["MAT_SweatGland"]))
    created.append(build_sebaceous_glands(col_details, mats["MAT_Sebaceous"]))
    created.append(build_vessels(col_details, mats["MAT_Artery"], mats["MAT_Vein"]))
    created.append(build_nerves(col_details, mats["MAT_Nerves"]))
    created.append(build_adipose(col_details, mats["MAT_Adipose"]))
    created.append(build_muscle_base(col_details, mats["MAT_MuscleBase"]))

    if save_files:
        blend_path = save_blend("skin_layers_block.blend")
        glb_path = export_glb("skin_layers_block.glb", created)
        print(f"SAVED: {blend_path}")
        print(f"EXPORTED: {glb_path}")
    return created


if __name__ == "__main__":
    build_skin_layers_block(save_files=True)
