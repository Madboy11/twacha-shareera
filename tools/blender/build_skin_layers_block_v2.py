"""Build Twacha-Shareera v2 realistic 7-layer anatomical skin block (skin_layers_block.glb).

Upgrades over v1.0.0:
  - Target ~38k-41k tris (budget <= 42,000; human.glb is hidden in Scenes 03-12).
  - Exact required mesh names preserved:
      Layer_01_Avabhasini .. Layer_07_Mamsadhara
      Detail_HairFollicle, Detail_SweatGland, Detail_SebaceousGland,
      Detail_Vessels, Detail_Nerves, Detail_Adipose, Detail_MuscleBase
  - Organic sinusoidal dermal papillae / rete-ridge interlocking waves (especially
    strong at Avabhasini <-> Lohita <-> Shweta) + rounded vertical cutaway corners
    + micro-beveled horizontal rims + recessed hair pore dimples on top surface.
  - 1024x1024 packed PBR maps per layer: Albedo (sRGB), Normal (Non-Color OpenGL),
    Roughness (Non-Color), and Occlusion/Cavity (Non-Color via glTF Material Output).
  - Upgraded anatomical sub-structures (multi-material where appropriate):
      * Curved surface hairs + pore dimples + cutaway bulbs + follicle sheaths + arrector pili
      * Multi-lobed grape-cluster sebaceous acini + neck ducts hugging follicles
      * Deeply knotted eccrine sweat glands + spiraling helical ducts + surface pore rims
      * Arterial/venous trunks + branched arterioles/venules + hairpin capillary loops
      * Myelinated nerve plexus (Nodes of Ranvier) + Meissner & Pacinian corpuscles
      * Multi-scale tightly packed adipose lobules + fibrous collagen septa
      * Sculpted parallel skeletal muscle fascicle bundles + thin epimysium fascia sheet
"""

from __future__ import annotations

import json
import math
import random
import sys
from pathlib import Path
from typing import Dict, List, Optional, Sequence, Tuple

import bmesh
import bpy
import numpy as np
from mathutils import Euler, Matrix, Vector

SCRIPT_DIR = Path(__file__).resolve().parent
if str(SCRIPT_DIR) not in sys.path:
    sys.path.insert(0, str(SCRIPT_DIR))

from common_utils import (
    BLEND_OUT_DIR,
    GLB_OUT_DIR,
    PREVIEW_DIR,
    REPO_ROOT,
    TEX_CACHE_DIR,
    add_ellipsoid,
    add_tube_along_points,
    count_object_tris,
    draw_branching_veins,
    ensure_collection,
    ensure_dirs,
    export_glb,
    fbm2d,
    finalize_mesh,
    get_principled_bsdf,
    height_to_normal,
    lerp_color,
    load_packed_image,
    reset_scene,
    save_blend,
    save_png,
    set_bsdf_input,
    voronoi_cells,
)

BLOCK_W = 0.72
BLOCK_D = 0.72
HALF_W = BLOCK_W * 0.5
HALF_D = BLOCK_D * 0.5
CORNER_R = 0.032

# Monotonically increasing thicknesses (Blender Z-up):
#   01: 0.040, 02: 0.048, 03: 0.056, 04: 0.062, 05: 0.082, 06: 0.112, 07: 0.146
# (object_name, mat_name, z_bottom, z_top, wave_amp, wave_phase, papilla_amp, grid_n)
# Monotonically increasing thicknesses (Blender Z-up):
#   01: 0.040, 02: 0.048, 03: 0.056, 04: 0.062, 05: 0.082, 06: 0.112, 07: 0.146
LAYER_SPECS: List[Tuple[str, str, float, float, float, float, float, int]] = [
    ("Layer_01_Avabhasini", "MAT_Layer_01_Avabhasini", 0.506, 0.546, 0.0065, 0.0, 0.0022, 22),
    ("Layer_02_Lohita", "MAT_Layer_02_Lohita", 0.458, 0.506, 0.0095, 0.7, 0.0145, 22),
    ("Layer_03_Shweta", "MAT_Layer_03_Shweta", 0.402, 0.458, 0.0085, 1.5, 0.0095, 20),
    ("Layer_04_Tamra", "MAT_Layer_04_Tamra", 0.340, 0.402, 0.0075, 2.2, 0.0044, 16),
    ("Layer_05_Vedini", "MAT_Layer_05_Vedini", 0.258, 0.340, 0.0095, 3.0, 0.0042, 16),
    ("Layer_06_Rohini", "MAT_Layer_06_Rohini", 0.146, 0.258, 0.0105, 3.9, 0.0048, 14),
    ("Layer_07_Mamsadhara", "MAT_Layer_07_Mamsadhara", 0.000, 0.146, 0.0068, 4.7, 0.0024, 14),
]

# Surface protruding hair roots (also carve pore dimples in Layer_01_Avabhasini top!)
SURFACE_HAIR_ROOTS: List[Tuple[float, float]] = [
    (-0.24, -0.20), (-0.11, -0.25), (0.04, -0.22), (0.19, -0.19), (0.27, -0.05),
    (-0.26, -0.04), (-0.12, -0.08), (0.01, -0.03), (0.13, -0.06), (0.23, 0.09),
    (-0.21, 0.11), (-0.07, 0.14), (0.08, 0.13), (0.20, 0.23), (-0.15, 0.24),
    (0.02, 0.26), (-0.02, 0.06), (0.15, -0.26),
]

# Cutaway follicles exposed on front (-Y), right (+X), left (-X) walls
# (wall, coord_along_wall, root_z, lean_drift)
CUTAWAY_FOLLICLES: List[Tuple[str, float, float, float]] = [
    ("front", -0.215, 0.212, 0.052),
    ("front", 0.045, 0.208, -0.046),
    ("front", 0.235, 0.216, -0.036),
    ("right", -0.165, 0.212, 0.050),
    ("right", 0.165, 0.214, -0.042),
    ("left", -0.035, 0.212, 0.044),
]


def _get_or_create_gltf_settings_group() -> bpy.types.NodeTree:
    name = "glTF Settings"
    if name in bpy.data.node_groups:
        ng = bpy.data.node_groups[name]
    else:
        ng = bpy.data.node_groups.new(name, "ShaderNodeTree")
    has_occ = any(
        getattr(item, "in_out", None) == "INPUT" and item.name == "Occlusion"
        for item in ng.interface.items_tree
    )
    if not has_occ:
        ng.interface.new_socket("Occlusion", in_out="INPUT", socket_type="NodeSocketFloat")
    return ng


def _attach_ao_texture(mat: bpy.types.Material, ao_map: np.ndarray, tex_prefix: str) -> None:
    nt = mat.node_tree
    p = save_png(ao_map, TEX_CACHE_DIR / f"{tex_prefix}_ao.png")
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = load_packed_image(p, "Non-Color")
    tex.location = (-420, -560)

    ng = _get_or_create_gltf_settings_group()
    out_node = nt.nodes.new("ShaderNodeGroup")
    out_node.name = "glTF Material Output"
    out_node.node_tree = ng
    out_node.location = (280, -320)
    nt.links.new(tex.outputs["Color"], out_node.inputs["Occlusion"])


def _make_pbr_material_v2(
    name: str,
    albedo_rgb: Optional[np.ndarray] = None,
    base_color: Tuple[float, float, float, float] = (0.8, 0.8, 0.8, 1.0),
    roughness_map: Optional[np.ndarray] = None,
    roughness: float = 0.5,
    normal_map: Optional[np.ndarray] = None,
    normal_strength: float = 1.0,
    ao_map: Optional[np.ndarray] = None,
    metallic: float = 0.0,
    alpha: float = 1.0,
    coat_weight: float = 0.0,
    coat_roughness: float = 0.25,
    specular_ior: float = 0.5,
    subsurface_weight: float = 0.0,
    subsurface_scale: float = 0.015,
    emission_color: Optional[Tuple[float, float, float, float]] = None,
    emission_strength: float = 0.0,
    tex_prefix: Optional[str] = None,
) -> bpy.types.Material:
    ensure_dirs()
    mat = bpy.data.materials.new(name=name)
    if mat.node_tree is None:
        mat.use_nodes = True
    nt = mat.node_tree
    bsdf = get_principled_bsdf(mat)
    prefix = tex_prefix or name

    set_bsdf_input(bsdf, "Base Color", base_color)
    set_bsdf_input(bsdf, "Metallic", metallic)
    set_bsdf_input(bsdf, "Roughness", roughness)
    set_bsdf_input(bsdf, "Alpha", alpha)
    set_bsdf_input(bsdf, "Coat Weight", coat_weight)
    set_bsdf_input(bsdf, "Coat Roughness", coat_roughness)
    set_bsdf_input(bsdf, "Specular IOR Level", specular_ior)
    set_bsdf_input(bsdf, "Subsurface Weight", subsurface_weight)
    set_bsdf_input(bsdf, "Subsurface Scale", subsurface_scale)
    if emission_color is not None and emission_strength > 0.0:
        set_bsdf_input(bsdf, "Emission Color", emission_color)
        set_bsdf_input(bsdf, "Emission Strength", emission_strength)

    if albedo_rgb is not None:
        p = save_png(albedo_rgb, TEX_CACHE_DIR / f"{prefix}_albedo.png")
        tex = nt.nodes.new("ShaderNodeTexImage")
        tex.image = load_packed_image(p, "sRGB")
        tex.location = (-460, 280)
        nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])

    if roughness_map is not None:
        p = save_png(roughness_map, TEX_CACHE_DIR / f"{prefix}_rough.png")
        tex = nt.nodes.new("ShaderNodeTexImage")
        tex.image = load_packed_image(p, "Non-Color")
        tex.location = (-460, -20)
        nt.links.new(tex.outputs["Color"], bsdf.inputs["Roughness"])

    if normal_map is not None:
        p = save_png(normal_map, TEX_CACHE_DIR / f"{prefix}_normal.png")
        tex = nt.nodes.new("ShaderNodeTexImage")
        tex.image = load_packed_image(p, "Non-Color")
        tex.location = (-680, -300)
        nrm = nt.nodes.new("ShaderNodeNormalMap")
        nrm.inputs["Strength"].default_value = normal_strength
        nrm.location = (-360, -300)
        nt.links.new(tex.outputs["Color"], nrm.inputs["Color"])
        nt.links.new(nrm.outputs["Normal"], bsdf.inputs["Normal"])

    if ao_map is not None:
        _attach_ao_texture(mat, ao_map, prefix)

    return mat


def _build_split_4(
    top_rgb: np.ndarray,
    side_rgb: np.ndarray,
    top_h: np.ndarray,
    side_h: np.ndarray,
    top_r: np.ndarray,
    side_r: np.ndarray,
    top_ao: np.ndarray,
    side_ao: np.ndarray,
) -> Tuple[np.ndarray, np.ndarray, np.ndarray, np.ndarray]:
    """Combines top (v=0.5..1.0) and side (v=0.0..0.5) into 1024x1024 maps."""
    albedo = np.concatenate([top_rgb, side_rgb], axis=0)
    height = np.concatenate([top_h, side_h], axis=0)
    rough = np.concatenate([top_r, side_r], axis=0)
    ao = np.concatenate([top_ao, side_ao], axis=0)
    return albedo, height, rough, ao


def _cavity_ao(height: np.ndarray, bias: float = 0.72, gain: float = 0.52) -> np.ndarray:
    """Analytical local crevice AO from multi-scale height curvature (0.42 .. 1.0)."""
    h_blur = (
        np.roll(height, 1, axis=0) + np.roll(height, -1, axis=0) +
        np.roll(height, 1, axis=1) + np.roll(height, -1, axis=1) +
        np.roll(np.roll(height, 2, axis=0), 2, axis=1) +
        np.roll(np.roll(height, -2, axis=0), -2, axis=1) +
        np.roll(np.roll(height, 2, axis=0), -2, axis=1) +
        np.roll(np.roll(height, -2, axis=0), 2, axis=1)
    ) * 0.125
    diff = height - h_blur
    ao = np.clip(bias + height * 0.28 + diff * gain * 2.2, 0.42, 1.0)
    return ao.astype(np.float32)


def _voronoi_smooth(h: int, w: int, count: int, seed: int) -> np.ndarray:
    """Fast tiled cellular distance using half-res upsample for crisp 1024x1024 speed."""
    sh, sw = max(h // 2, 64), max(w // 2, 64)
    small = voronoi_cells(sh, sw, count, seed=seed)
    # Bilinear upsample via PIL for clean anti-aliased ridges
    from PIL import Image
    im = Image.fromarray(np.clip(small * 255.0, 0, 255).astype(np.uint8), mode="L")
    im = im.resize((w, h), resample=Image.Resampling.BILINEAR)
    return np.asarray(im, dtype=np.float32) / 255.0


def _pore_pits(h: int, w: int, count: int, seed: int, radius: float = 0.011) -> np.ndarray:
    rng = np.random.default_rng(seed)
    mask = np.zeros((h, w), dtype=np.float32)
    yy, xx = np.meshgrid(
        np.linspace(0.0, 1.0, h, endpoint=False, dtype=np.float32),
        np.linspace(0.0, 1.0, w, endpoint=False, dtype=np.float32),
        indexing="ij",
    )
    r_px = radius
    for _ in range(count):
        py = float(rng.random())
        px = float(rng.random())
        dy = np.abs(yy - py)
        dx = np.abs(xx - px)
        dy = np.minimum(dy, 1.0 - dy)
        dx = np.minimum(dx, 1.0 - dx)
        d = np.sqrt(dy * dy + dx * dx)
        pit = np.clip(1.0 - d / (r_px * rng.uniform(0.75, 1.35)), 0.0, 1.0)
        mask = np.maximum(mask, pit * pit)
    return mask


def interface_z(
    x: float,
    y: float,
    z_base: float,
    wave_amp: float,
    phase: float,
    papilla_amp: float,
    apply_top_pores: bool = False,
) -> float:
    """Shared deterministic height function so adjacent layers interlock like real papillae."""
    if z_base <= 0.001:
        return 0.0
    nx = x / HALF_W
    ny = y / HALF_D
    # Macro tissue wave
    macro = (
        math.sin(nx * 2.3 + phase) * math.cos(ny * 2.0 - phase * 0.6)
        + 0.48 * math.sin((nx + ny) * 3.7 + phase * 1.4)
        + 0.24 * math.cos((nx - ny) * 4.9 - phase * 0.8)
    ) * 0.56
    # Dermal papillae / rete-ridge interlocking sinusoidal pegs
    pap = 0.0
    if papilla_amp > 0.0005:
        p1 = math.sin(nx * 10.5 + phase * 1.3) * math.cos(ny * 9.8 - phase * 0.9)
        p2 = 0.55 * math.sin(nx * 17.5 - ny * 8.2 + phase * 2.1)
        p3 = 0.40 * math.cos(nx * 6.8 + ny * 15.6 - phase * 1.6)
        # Skew peaks slightly rounded like true anatomical dermal papillae
        raw = (p1 + p2 + p3) * 0.52
        pap = math.copysign(abs(raw) ** 0.82, raw)
    z = z_base + wave_amp * macro + papilla_amp * pap

    # Sculpt subtle hair pore dimples on top epidermis
    if apply_top_pores:
        for hx, hy in SURFACE_HAIR_ROOTS:
            d = math.hypot(x - hx, y - hy)
            if d < 0.022:
                t = 1.0 - d / 0.022
                z -= 0.0052 * (t * t * (3.0 - 2.0 * t))
    return z


def round_square_xy(x: float, y: float, half_w: float, half_d: float, radius: float) -> Tuple[float, float]:
    """Maps a grid point on [-half_w..half_w] x [-half_d..half_d] smoothly into a rounded rect."""
    iw = half_w - radius
    id_ = half_d - radius
    ax = abs(x)
    ay = abs(y)
    if ax <= iw or ay <= id_:
        return x, y
    dx = ax - iw
    dy = ay - id_
    euclid = math.hypot(dx, dy)
    if euclid < 1e-6:
        return x, y
    cheb = max(dx, dy)
    scale = cheb / euclid
    return math.copysign(iw + dx * scale, x), math.copysign(id_ + dy * scale, y)


def create_layer_materials() -> Dict[str, bpy.types.Material]:
    sz_w, sz_h = 1024, 512  # Combined 1024x1024 packed PBR map per layer!
    mats: Dict[str, bpy.types.Material] = {}
    grad_y = np.linspace(0.0, 1.0, sz_h, dtype=np.float32)[:, None]

    # 1. Avabhasini — warm living translucent epidermis with micro-furrows, pores & stratum corneum band
    n1 = fbm2d(sz_h, sz_w, 6, 8, 5, seed=1101)
    fine1 = fbm2d(sz_h, sz_w, 22, 26, 3, seed=1102)
    furrows = _voronoi_smooth(sz_h, sz_w, 165, seed=1103)
    pores = _pore_pits(sz_h, sz_w, 110, seed=1104, radius=0.011)
    micro_pores = _pore_pits(sz_h, sz_w, 240, seed=1105, radius=0.0055)
    top_rgb = lerp_color((0.83, 0.63, 0.52), (0.95, 0.80, 0.70), n1 * 0.45 + furrows * 0.45 + fine1 * 0.10)
    # Subtle warm rose undertone variation
    blush = fbm2d(sz_h, sz_w, 4, 4, 3, seed=1106)
    top_rgb = top_rgb * (1.0 - 0.18 * blush[..., None]) + np.array([0.88, 0.54, 0.46], dtype=np.float32) * (0.18 * blush[..., None])
    # Slightly darken fine dermatoglyphic furrow valleys for authentic macro skin read
    top_rgb = top_rgb * (0.90 + 0.10 * furrows[..., None])
    top_rgb -= (pores * 0.20 + micro_pores * 0.07)[..., None]

    side_n = fbm2d(sz_h, sz_w, 12, 8, 4, seed=1107)
    side_cell = _voronoi_smooth(sz_h, sz_w, 220, seed=1108)
    corneum_band = np.clip(1.0 - grad_y / 0.24, 0.0, 1.0)
    basale_band = np.clip((grad_y - 0.76) / 0.24, 0.0, 1.0)
    side_rgb = lerp_color((0.82, 0.61, 0.50), (0.95, 0.79, 0.69), side_n * 0.58 + side_cell * 0.42)
    # Golden-ivory flaky stratum corneum at top rim, deeper rose-terracotta stratum basale at bottom
    side_rgb = side_rgb * (1.0 - 0.34 * corneum_band[..., None]) + np.array([0.96, 0.88, 0.76], dtype=np.float32) * (0.34 * corneum_band[..., None])
    side_rgb = side_rgb * (1.0 - 0.30 * basale_band[..., None]) + np.array([0.74, 0.44, 0.38], dtype=np.float32) * (0.30 * basale_band[..., None])

    top_h = 0.32 * n1 + 0.52 * furrows + 0.16 * fine1 - 0.52 * pores - 0.16 * micro_pores
    side_h = 0.45 * side_n + 0.35 * side_cell + 0.20 * corneum_band
    top_r = np.clip(0.32 + 0.22 * (1.0 - furrows) + 0.12 * pores - 0.06 * n1, 0.22, 0.62)
    side_r = np.clip(0.38 + 0.18 * (1.0 - side_cell) + 0.08 * corneum_band, 0.28, 0.66)
    top_ao = np.clip(_cavity_ao(top_h, 0.74, 0.62) - 0.32 * pores, 0.36, 1.0)
    side_ao = _cavity_ao(side_h, 0.76, 0.48)
    a, h, r, ao = _build_split_4(top_rgb, side_rgb, top_h, side_h, top_r, side_r, top_ao, side_ao)
    mats["MAT_Layer_01_Avabhasini"] = _make_pbr_material_v2(
        "MAT_Layer_01_Avabhasini",
        albedo_rgb=a, roughness_map=r, normal_map=height_to_normal(h, 4.4), ao_map=ao,
        normal_strength=1.08, coat_weight=0.22, coat_roughness=0.32,
        subsurface_weight=0.28, subsurface_scale=0.018,
        tex_prefix="skin_v2_01_avabhasini",
    )

    # 2. Lohita — vivid rosy-coral papillary dermis with fine branching capillary arcs
    n2 = fbm2d(sz_h, sz_w, 8, 9, 5, seed=1201)
    spongy2 = _voronoi_smooth(sz_h, sz_w, 180, seed=1202)
    cap_top = draw_branching_veins(sz_h, sz_w, 18, seed=1203, thickness=2.1)
    cap_side = draw_branching_veins(sz_h, sz_w, 22, seed=1204, thickness=2.2, horizontal_bias=0.35)
    cap_blue = draw_branching_veins(sz_h, sz_w, 10, seed=1205, thickness=1.5, horizontal_bias=0.45)

    top_rgb = lerp_color((0.76, 0.26, 0.24), (0.94, 0.52, 0.46), n2 * 0.52 + spongy2 * 0.48)
    top_rgb = top_rgb * (1.0 - 0.48 * cap_top[..., None]) + np.array([0.58, 0.08, 0.10], dtype=np.float32) * (0.48 * cap_top[..., None])
    side_rgb = lerp_color((0.72, 0.23, 0.22), (0.92, 0.48, 0.42), spongy2 * 0.50 + n2 * 0.50)
    side_rgb = side_rgb * (1.0 - 0.54 * cap_side[..., None]) + np.array([0.56, 0.07, 0.09], dtype=np.float32) * (0.54 * cap_side[..., None])
    side_rgb = side_rgb * (1.0 - 0.28 * cap_blue[..., None]) + np.array([0.22, 0.24, 0.58], dtype=np.float32) * (0.28 * cap_blue[..., None])

    top_h = 0.42 * n2 + 0.36 * spongy2 + 0.28 * cap_top
    side_h = 0.42 * spongy2 + 0.34 * n2 + 0.30 * cap_side
    top_r = np.clip(0.30 + 0.20 * (1.0 - spongy2) - 0.08 * cap_top, 0.20, 0.56)
    side_r = np.clip(0.34 + 0.18 * n2 - 0.08 * cap_side, 0.22, 0.58)
    a, h, r, ao = _build_split_4(
        top_rgb, side_rgb, top_h, side_h, top_r, side_r,
        _cavity_ao(top_h, 0.72, 0.56), _cavity_ao(side_h, 0.70, 0.58),
    )
    mats["MAT_Layer_02_Lohita"] = _make_pbr_material_v2(
        "MAT_Layer_02_Lohita",
        albedo_rgb=a, roughness_map=r, normal_map=height_to_normal(h, 4.0), ao_map=ao,
        normal_strength=1.05, coat_weight=0.22, coat_roughness=0.28,
        subsurface_weight=0.24, subsurface_scale=0.015,
        tex_prefix="skin_v2_02_lohita",
    )

    # 3. Shweta — warm ivory-cream woven dense collagen + elastin bundles
    n3 = fbm2d(sz_h, sz_w, 9, 9, 5, seed=1301)
    fib_a = fbm2d(sz_h, sz_w, 5, 34, 4, seed=1302)
    fib_b = fbm2d(sz_h, sz_w, 30, 6, 4, seed=1303)
    weave_top = np.maximum(fib_a, fib_b * 0.85)
    fib_side = fbm2d(sz_h, sz_w, 24, 7, 4, seed=1304)
    cell3 = _voronoi_smooth(sz_h, sz_w, 160, seed=1305)
    top_rgb = lerp_color((0.83, 0.77, 0.65), (0.98, 0.94, 0.86), n3 * 0.35 + weave_top * 0.65)
    side_rgb = lerp_color((0.80, 0.73, 0.60), (0.97, 0.92, 0.83), fib_side * 0.65 + cell3 * 0.35)
    top_h = 0.60 * weave_top + 0.40 * n3
    side_h = 0.62 * fib_side + 0.38 * cell3
    top_r = np.clip(0.46 + 0.22 * (1.0 - weave_top), 0.36, 0.74)
    side_r = np.clip(0.50 + 0.20 * (1.0 - fib_side), 0.40, 0.78)
    a, h, r, ao = _build_split_4(
        top_rgb, side_rgb, top_h, side_h, top_r, side_r,
        _cavity_ao(top_h, 0.76, 0.56), _cavity_ao(side_h, 0.74, 0.58),
    )
    mats["MAT_Layer_03_Shweta"] = _make_pbr_material_v2(
        "MAT_Layer_03_Shweta",
        albedo_rgb=a, roughness_map=r, normal_map=height_to_normal(h, 3.8), ao_map=ao,
        normal_strength=0.98, coat_weight=0.10, coat_roughness=0.40,
        subsurface_weight=0.18, subsurface_scale=0.012,
        tex_prefix="skin_v2_03_shweta",
    )

    # 4. Tamra — burnished coppery reddish-bronze lamina with organic lamina streaks
    n4 = fbm2d(sz_h, sz_w, 6, 7, 5, seed=1401)
    cell4 = _voronoi_smooth(sz_h, sz_w, 175, seed=1402)
    streak4 = fbm2d(sz_h, sz_w, 20, 6, 4, seed=1403)
    top_rgb = lerp_color((0.52, 0.21, 0.11), (0.85, 0.46, 0.24), n4 * 0.55 + cell4 * 0.25 + streak4 * 0.20)
    side_rgb = lerp_color((0.46, 0.17, 0.08), (0.80, 0.40, 0.19), streak4 * 0.55 + n4 * 0.45)
    top_h = 0.45 * n4 + 0.30 * cell4 + 0.25 * streak4
    side_h = 0.58 * streak4 + 0.27 * n4 + 0.15 * cell4
    top_r = np.clip(0.24 + 0.16 * (1.0 - n4), 0.18, 0.46)
    side_r = np.clip(0.28 + 0.18 * (1.0 - streak4), 0.20, 0.50)
    a, h, r, ao = _build_split_4(
        top_rgb, side_rgb, top_h, side_h, top_r, side_r,
        _cavity_ao(top_h, 0.74, 0.54), _cavity_ao(side_h, 0.72, 0.56),
    )
    mats["MAT_Layer_04_Tamra"] = _make_pbr_material_v2(
        "MAT_Layer_04_Tamra",
        albedo_rgb=a, roughness_map=r, normal_map=height_to_normal(h, 3.4), ao_map=ao,
        normal_strength=0.90, metallic=0.14, coat_weight=0.30, coat_roughness=0.24,
        subsurface_weight=0.14, subsurface_scale=0.010,
        tex_prefix="skin_v2_04_tamra",
    )

    # 5. Vedini — nerve-rich warm salmon-rose dermis with luminous golden nerve plexus tracery
    n5 = fbm2d(sz_h, sz_w, 7, 8, 5, seed=1501)
    fib5 = fbm2d(sz_h, sz_w, 22, 6, 4, seed=1502)
    nerve_top = draw_branching_veins(sz_h, sz_w, 16, seed=1503, thickness=1.9)
    nerve_side = draw_branching_veins(sz_h, sz_w, 20, seed=1504, thickness=2.1, horizontal_bias=0.75)
    top_rgb = lerp_color((0.76, 0.42, 0.36), (0.93, 0.65, 0.56), n5 * 0.55 + fib5 * 0.45)
    side_rgb = lerp_color((0.71, 0.37, 0.32), (0.91, 0.60, 0.51), fib5 * 0.58 + n5 * 0.42)
    gold = np.array([0.98, 0.82, 0.28], dtype=np.float32)
    top_rgb = top_rgb * (1.0 - 0.82 * nerve_top[..., None]) + gold * (0.82 * nerve_top[..., None])
    side_rgb = side_rgb * (1.0 - 0.88 * nerve_side[..., None]) + gold * (0.88 * nerve_side[..., None])
    top_h = 0.42 * n5 + 0.28 * fib5 + 0.42 * nerve_top
    side_h = 0.42 * fib5 + 0.22 * n5 + 0.48 * nerve_side
    top_r = np.clip(0.40 + 0.18 * (1.0 - n5) - 0.12 * nerve_top, 0.22, 0.62)
    side_r = np.clip(0.42 + 0.18 * (1.0 - fib5) - 0.12 * nerve_side, 0.24, 0.64)
    a, h, r, ao = _build_split_4(
        top_rgb, side_rgb, top_h, side_h, top_r, side_r,
        _cavity_ao(top_h, 0.72, 0.58), _cavity_ao(side_h, 0.70, 0.60),
    )
    mats["MAT_Layer_05_Vedini"] = _make_pbr_material_v2(
        "MAT_Layer_05_Vedini",
        albedo_rgb=a, roughness_map=r, normal_map=height_to_normal(h, 4.0), ao_map=ao,
        normal_strength=1.05, coat_weight=0.14, coat_roughness=0.34,
        subsurface_weight=0.22, subsurface_scale=0.015,
        tex_prefix="skin_v2_05_vedini",
    )

    # 6. Rohini — deep healing rose-berry reticular dermis with dual arterial/venous tracery
    n6 = fbm2d(sz_h, sz_w, 7, 7, 5, seed=1601)
    cell6 = _voronoi_smooth(sz_h, sz_w, 190, seed=1602)
    art6 = draw_branching_veins(sz_h, sz_w, 14, seed=1603, thickness=2.3, horizontal_bias=0.55)
    vein6 = draw_branching_veins(sz_h, sz_w, 11, seed=1604, thickness=2.0, horizontal_bias=0.55)
    top_rgb = lerp_color((0.73, 0.34, 0.38), (0.91, 0.58, 0.59), cell6 * 0.50 + n6 * 0.50)
    side_rgb = lerp_color((0.68, 0.30, 0.35), (0.89, 0.55, 0.56), cell6 * 0.48 + n6 * 0.52)
    art_col = np.array([0.82, 0.10, 0.13], dtype=np.float32)
    vein_col = np.array([0.13, 0.27, 0.68], dtype=np.float32)
    side_rgb = side_rgb * (1.0 - 0.72 * art6[..., None]) + art_col * (0.72 * art6[..., None])
    side_rgb = side_rgb * (1.0 - 0.62 * vein6[..., None]) + vein_col * (0.62 * vein6[..., None])
    top_rgb = top_rgb * (1.0 - 0.38 * art6[..., None]) + art_col * (0.38 * art6[..., None])
    top_h = 0.48 * cell6 + 0.34 * n6 + 0.24 * art6
    side_h = 0.40 * cell6 + 0.24 * n6 + 0.34 * art6 + 0.24 * vein6
    top_r = np.clip(0.32 + 0.18 * (1.0 - cell6) - 0.08 * art6, 0.22, 0.58)
    side_r = np.clip(0.34 + 0.18 * (1.0 - n6) - 0.08 * art6, 0.24, 0.60)
    a, h, r, ao = _build_split_4(
        top_rgb, side_rgb, top_h, side_h, top_r, side_r,
        _cavity_ao(top_h, 0.70, 0.60), _cavity_ao(side_h, 0.68, 0.62),
    )
    mats["MAT_Layer_06_Rohini"] = _make_pbr_material_v2(
        "MAT_Layer_06_Rohini",
        albedo_rgb=a, roughness_map=r, normal_map=height_to_normal(h, 4.2), ao_map=ao,
        normal_strength=1.08, coat_weight=0.22, coat_roughness=0.30,
        subsurface_weight=0.22, subsurface_scale=0.015,
        tex_prefix="skin_v2_06_rohini",
    )

    # 7. Mamsadhara — golden adipose cushion -> fibrous pearly fascia -> striated crimson muscle
    n7 = fbm2d(sz_h, sz_w, 7, 7, 5, seed=1701)
    ad_cell7 = _voronoi_smooth(sz_h, sz_w, 130, seed=1702)
    striation = fbm2d(sz_h, sz_w, 38, 6, 4, seed=1703)
    top_rgb = lerp_color((0.84, 0.65, 0.25), (0.96, 0.81, 0.39), n7 * 0.45 + ad_cell7 * 0.55)
    side_fat = lerp_color((0.84, 0.65, 0.24), (0.97, 0.84, 0.42), n7 * 0.45 + ad_cell7 * 0.55)
    side_mus = lerp_color((0.40, 0.09, 0.10), (0.74, 0.24, 0.22), striation * 0.74 + n7 * 0.26)
    fascia_line = np.exp(-((grad_y - 0.38) / 0.042) ** 2)
    blend = np.clip((grad_y - 0.36) / 0.08, 0.0, 1.0)[..., None]
    side_rgb = side_fat * (1.0 - blend) + side_mus * blend
    side_rgb = side_rgb * (1.0 - 0.60 * fascia_line[..., None]) + np.array([0.94, 0.87, 0.80], dtype=np.float32) * (0.60 * fascia_line[..., None])
    top_h = 0.42 * n7 + 0.58 * ad_cell7
    side_h = (0.55 * ad_cell7 + 0.45 * n7) * (1.0 - blend[..., 0]) + (0.72 * striation + 0.28 * n7) * blend[..., 0]
    top_r = np.clip(0.32 + 0.18 * (1.0 - ad_cell7), 0.22, 0.56)
    side_r = np.clip(0.34 + 0.22 * (1.0 - striation) * blend[..., 0] + 0.14 * (1.0 - ad_cell7) * (1.0 - blend[..., 0]), 0.24, 0.62)
    a, h, r, ao = _build_split_4(
        top_rgb, side_rgb, top_h, side_h, top_r, side_r,
        _cavity_ao(top_h, 0.72, 0.58), _cavity_ao(side_h, 0.68, 0.62),
    )
    mats["MAT_Layer_07_Mamsadhara"] = _make_pbr_material_v2(
        "MAT_Layer_07_Mamsadhara",
        albedo_rgb=a, roughness_map=r, normal_map=height_to_normal(h, 4.4), ao_map=ao,
        normal_strength=1.10, coat_weight=0.18, coat_roughness=0.34,
        subsurface_weight=0.16, subsurface_scale=0.014,
        tex_prefix="skin_v2_07_mamsadhara",
    )

    # --- Upgraded Detail Materials ---
    mats["MAT_Hair"] = _make_pbr_material_v2(
        "MAT_Hair",
        base_color=(0.10, 0.06, 0.04, 1.0),
        roughness=0.30, specular_ior=0.68, coat_weight=0.38, coat_roughness=0.22,
    )
    mats["MAT_FollicleSheath"] = _make_pbr_material_v2(
        "MAT_FollicleSheath",
        base_color=(0.82, 0.56, 0.49, 1.0),
        roughness=0.40, coat_weight=0.18, coat_roughness=0.34,
        subsurface_weight=0.24,
    )
    mats["MAT_ArrectorPili"] = _make_pbr_material_v2(
        "MAT_ArrectorPili",
        base_color=(0.74, 0.25, 0.23, 1.0),
        roughness=0.42, coat_weight=0.16,
    )
    mats["MAT_SweatGland"] = _make_pbr_material_v2(
        "MAT_SweatGland",
        base_color=(0.88, 0.66, 0.74, 1.0),
        roughness=0.28, coat_weight=0.38, coat_roughness=0.22,
        subsurface_weight=0.24,
    )
    mats["MAT_Sebaceous"] = _make_pbr_material_v2(
        "MAT_Sebaceous",
        base_color=(0.95, 0.84, 0.56, 1.0),
        roughness=0.34, coat_weight=0.28, coat_roughness=0.26,
        subsurface_weight=0.20,
    )
    mats["MAT_Artery"] = _make_pbr_material_v2(
        "MAT_Artery",
        base_color=(0.82, 0.10, 0.12, 1.0),
        roughness=0.24, coat_weight=0.44, coat_roughness=0.18,
    )
    mats["MAT_Vein"] = _make_pbr_material_v2(
        "MAT_Vein",
        base_color=(0.11, 0.25, 0.68, 1.0),
        roughness=0.26, coat_weight=0.40, coat_roughness=0.20,
    )
    mats["MAT_Nerves"] = _make_pbr_material_v2(
        "MAT_Nerves",
        base_color=(0.97, 0.81, 0.26, 1.0),
        roughness=0.30, coat_weight=0.22,
        emission_color=(0.98, 0.78, 0.22, 1.0),
        emission_strength=0.14,
    )
    mats["MAT_Corpuscle"] = _make_pbr_material_v2(
        "MAT_Corpuscle",
        base_color=(0.94, 0.84, 0.62, 1.0),
        roughness=0.26, coat_weight=0.34, coat_roughness=0.22,
        emission_color=(0.96, 0.82, 0.34, 1.0),
        emission_strength=0.05,
    )

    ad_n = fbm2d(512, 512, 8, 8, 4, seed=1801)
    ad_c = _voronoi_smooth(512, 512, 95, seed=1802)
    ad_rgb = lerp_color((0.88, 0.67, 0.16), (0.99, 0.87, 0.38), ad_n * 0.45 + ad_c * 0.55)
    ad_h = 0.68 * ad_c + 0.32 * ad_n
    mats["MAT_Adipose"] = _make_pbr_material_v2(
        "MAT_Adipose",
        albedo_rgb=ad_rgb,
        roughness_map=np.clip(0.24 + 0.18 * (1.0 - ad_n), 0.18, 0.48),
        normal_map=height_to_normal(ad_h, 2.8),
        ao_map=_cavity_ao(ad_h, 0.74, 0.55),
        normal_strength=0.80, coat_weight=0.32, coat_roughness=0.22,
        subsurface_weight=0.25,
        tex_prefix="skin_v2_detail_adipose",
    )
    mats["MAT_Septa"] = _make_pbr_material_v2(
        "MAT_Septa",
        base_color=(0.94, 0.89, 0.81, 1.0),
        roughness=0.52, coat_weight=0.08,
    )

    ms_s = fbm2d(512, 512, 42, 6, 4, seed=1901)
    ms_n = fbm2d(512, 512, 8, 8, 4, seed=1902)
    ms_rgb = lerp_color((0.40, 0.09, 0.10), (0.78, 0.25, 0.23), ms_s * 0.76 + ms_n * 0.24)
    # Fine white marbling / endomysium lines
    marble = np.clip((ms_s - 0.82) / 0.18, 0.0, 1.0)[..., None]
    ms_rgb = ms_rgb * (1.0 - 0.42 * marble) + np.array([0.92, 0.82, 0.78], dtype=np.float32) * (0.42 * marble)
    ms_h = 0.78 * ms_s + 0.22 * ms_n
    mats["MAT_MuscleBase"] = _make_pbr_material_v2(
        "MAT_MuscleBase",
        albedo_rgb=ms_rgb,
        roughness_map=np.clip(0.30 + 0.24 * (1.0 - ms_s), 0.22, 0.58),
        normal_map=height_to_normal(ms_h, 4.2),
        ao_map=_cavity_ao(ms_h, 0.68, 0.62),
        normal_strength=1.08, coat_weight=0.18, coat_roughness=0.30,
        tex_prefix="skin_v2_detail_muscle",
    )
    mats["MAT_Fascia"] = _make_pbr_material_v2(
        "MAT_Fascia",
        base_color=(0.93, 0.87, 0.82, 1.0),
        roughness=0.44, coat_weight=0.22, coat_roughness=0.28,
    )
    return mats


def build_layer_slab_v2(
    name: str,
    mat: bpy.types.Material,
    z_bot: float,
    z_top: float,
    wave_amp_bot: float,
    phase_bot: float,
    pap_amp_bot: float,
    wave_amp_top: float,
    phase_top: float,
    pap_amp_top: float,
    col: bpy.types.Collection,
    n_grid: int,
    apply_top_pores: bool = False,
) -> bpy.types.Object:
    """Builds a quad-only rounded-corner anatomical slab with micro-beveled top/bottom rims."""
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")

    inset = 0.0010
    hw = HALF_W - inset
    hd = HALF_D - inset
    gap_pad = 0.00022 if z_bot > 0.001 else 0.0
    bev_r_scale = 0.990
    bev_dz = 0.0024

    def grid_xy(i: int, j: int, scale: float = 1.0) -> Tuple[float, float]:
        gx = -hw + (2.0 * hw) * (i / n_grid)
        gy = -hd + (2.0 * hd) * (j / n_grid)
        rx, ry = round_square_xy(gx, gy, hw, hd, CORNER_R)
        return rx * scale, ry * scale

    top_grid: List[List[bmesh.types.BMVert]] = []
    bot_grid: List[List[bmesh.types.BMVert]] = []
    for j in range(n_grid + 1):
        t_row, b_row = [], []
        for i in range(n_grid + 1):
            is_edge = (i == 0 or i == n_grid or j == 0 or j == n_grid)
            x, y = grid_xy(i, j, bev_r_scale if is_edge else 1.0)
            zt = interface_z(x, y, z_top, wave_amp_top, phase_top, pap_amp_top, apply_top_pores) - gap_pad
            zb = interface_z(x, y, z_bot, wave_amp_bot, phase_bot, pap_amp_bot, False) + gap_pad
            t_row.append(bm.verts.new((x, y, zt)))
            b_row.append(bm.verts.new((x, y, zb)))
        top_grid.append(t_row)
        bot_grid.append(b_row)

    # Top surface faces (v: 0.515 .. 0.985)
    for j in range(n_grid):
        v0 = 0.515 + 0.470 * (j / n_grid)
        v1 = 0.515 + 0.470 * ((j + 1) / n_grid)
        for i in range(n_grid):
            u0 = 0.015 + 0.970 * (i / n_grid)
            u1 = 0.015 + 0.970 * ((i + 1) / n_grid)
            f = bm.faces.new([top_grid[j][i], top_grid[j][i + 1], top_grid[j + 1][i + 1], top_grid[j + 1][i]])
            f.smooth = True
            for loop, uv in zip(f.loops, [(u0, v0), (u1, v0), (u1, v1), (u0, v1)]):
                loop[uv_layer].uv = uv

    # Bottom surface faces (v: 0.515 .. 0.985)
    for j in range(n_grid):
        v0 = 0.515 + 0.470 * (j / n_grid)
        v1 = 0.515 + 0.470 * ((j + 1) / n_grid)
        for i in range(n_grid):
            u0 = 0.015 + 0.970 * (i / n_grid)
            u1 = 0.015 + 0.970 * ((i + 1) / n_grid)
            f = bm.faces.new([bot_grid[j][i], bot_grid[j + 1][i], bot_grid[j + 1][i + 1], bot_grid[j][i + 1]])
            f.smooth = True
            for loop, uv in zip(f.loops, [(u0, v0), (u0, v1), (u1, v1), (u1, v0)]):
                loop[uv_layer].uv = uv

    # Ordered CCW perimeter loop around the slab (when viewed from +Z)
    perim_coords: List[Tuple[int, int]] = []
    for i in range(n_grid):
        perim_coords.append((i, 0))
    for j in range(n_grid):
        perim_coords.append((n_grid, j))
    for i in range(n_grid, 0, -1):
        perim_coords.append((i, n_grid))
    for j in range(n_grid, 0, -1):
        perim_coords.append((0, j))

    # Build outer micro-beveled top & bottom skirt rings for crisp light catch along cutaways
    ring_t_outer: List[bmesh.types.BMVert] = []
    ring_b_outer: List[bmesh.types.BMVert] = []
    arc_u: List[float] = [0.0]
    for idx_p, (i, j) in enumerate(perim_coords):
        ox, oy = grid_xy(i, j, 1.0)
        zt = interface_z(ox, oy, z_top, wave_amp_top, phase_top, pap_amp_top, False) - gap_pad - bev_dz
        zb_raw = interface_z(ox, oy, z_bot, wave_amp_bot, phase_bot, pap_amp_bot, False) + gap_pad
        zb = zb_raw if z_bot <= 0.001 else (zb_raw + bev_dz)
        ring_t_outer.append(bm.verts.new((ox, oy, zt)))
        ring_b_outer.append(bm.verts.new((ox, oy, zb)))
        if idx_p > 0:
            px, py = grid_xy(perim_coords[idx_p - 1][0], perim_coords[idx_p - 1][1], 1.0)
            arc_u.append(arc_u[-1] + math.hypot(ox - px, oy - py))

    # Normalize perimeter U across each side cleanly (4 repeats around block)
    total_perim = max(arc_u[-1], 1e-6)
    side_len = total_perim * 0.25
    np_len = len(perim_coords)
    for k in range(np_len):
        kn = (k + 1) % np_len
        i0, j0 = perim_coords[k]
        i1, j1 = perim_coords[kn]
        u0 = (arc_u[k] % side_len) / side_len
        u1 = ((arc_u[k] + (side_len if kn == 0 else arc_u[kn] - arc_u[k])) % side_len) / side_len
        if u1 < u0:
            u1 = 1.0
        u0 = 0.01 + 0.98 * u0
        u1 = 0.01 + 0.98 * u1

        # Top bevel strip
        ft = bm.faces.new([ring_t_outer[k], ring_t_outer[kn], top_grid[j1][i1], top_grid[j0][i0]])
        ft.smooth = True
        for loop, uv in zip(ft.loops, [(u0, 0.455), (u1, 0.455), (u1, 0.485), (u0, 0.485)]):
            loop[uv_layer].uv = uv

        # Main cutaway vertical wall (v: 0.045 .. 0.455)
        fw = bm.faces.new([ring_b_outer[k], ring_b_outer[kn], ring_t_outer[kn], ring_t_outer[k]])
        fw.smooth = True
        for loop, uv in zip(fw.loops, [(u0, 0.045), (u1, 0.045), (u1, 0.455), (u0, 0.455)]):
            loop[uv_layer].uv = uv

        # Bottom bevel strip
        fb = bm.faces.new([bot_grid[j0][i0], bot_grid[j1][i1], ring_b_outer[kn], ring_b_outer[k]])
        fb.smooth = True
        for loop, uv in zip(fb.loops, [(u0, 0.015), (u1, 0.015), (u1, 0.045), (u0, 0.045)]):
            loop[uv_layer].uv = uv

    return finalize_mesh(bm, name, col, mat=mat, smooth=True, recalc_normals=True)


def _wall_point(wall: str, u: float, z: float, out_d: float) -> Vector:
    if wall == "front":
        return Vector((u, -HALF_D - out_d, z))
    elif wall == "right":
        return Vector((HALF_W + out_d, u, z))
    elif wall == "left":
        return Vector((-HALF_W - out_d, u, z))
    return Vector((u, HALF_D + out_d, z))


def _wall_tangent_delta(wall: str, du: float, dz: float, out_d: float = 0.0) -> Vector:
    if wall == "front":
        return Vector((du, -out_d, dz))
    elif wall == "right":
        return Vector((out_d, du, dz))
    elif wall == "left":
        return Vector((-out_d, du, dz))
    return Vector((du, out_d, dz))


def build_hair_follicles_v2(
    col: bpy.types.Collection,
    mat_hair: bpy.types.Material,
    mat_sheath: bpy.types.Material,
    mat_arrector: bpy.types.Material,
) -> bpy.types.Object:
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    rng = random.Random(2042)

    # 18 organically curving tapered surface hairs rising cleanly from pore dimples
    for rx, ry in SURFACE_HAIR_ROOTS:
        z0 = interface_z(rx, ry, 0.546, 0.0065, 0.0, 0.0020, apply_top_pores=True) - 0.004
        lean_x = rng.uniform(0.025, 0.068) * (1.0 if rng.random() > 0.25 else -0.6)
        lean_y = rng.uniform(-0.028, 0.036)
        height = rng.uniform(0.058, 0.118)
        pts = [
            Vector((rx, ry, z0)),
            Vector((rx + lean_x * 0.14, ry + lean_y * 0.14, z0 + height * 0.24)),
            Vector((rx + lean_x * 0.36, ry + lean_y * 0.36, z0 + height * 0.52)),
            Vector((rx + lean_x * 0.68, ry + lean_y * 0.68, z0 + height * 0.78)),
            Vector((rx + lean_x, ry + lean_y, z0 + height)),
        ]
        rads = [0.0031, 0.0025, 0.0018, 0.0011, 0.00035]
        add_tube_along_points(bm, pts, rads, sides=5, cap_ends=True, mat_index=0, uv_layer=uv)

    # 6 layered cutaway follicles with bulb, pale root sheath cuff, and arrector pili muscle band
    for wall, u0, rz, drift in CUTAWAY_FOLLICLES:
        base = _wall_point(wall, u0, rz, 0.0035)
        is_y_norm = wall in ("front", "back")
        # Hair bulb
        b_rad = Vector((0.0118, 0.0082, 0.0195)) if is_y_norm else Vector((0.0082, 0.0118, 0.0195))
        add_ellipsoid(bm, base, b_rad, segments=8, rings=5, mat_index=0, uv_layer=uv)

        shaft_pts: List[Vector] = []
        shaft_rads: List[float] = []
        sheath_pts: List[Vector] = []
        sheath_rads: List[float] = []
        for k in range(13):
            t = k / 12.0
            z = base.z + 0.010 + t * 0.405
            du = drift * (t ** 1.15) + 0.007 * math.sin(t * math.pi * 1.6)
            # Dark hair shaft sits proud of cutaway sheath so both hair & root sheath read unmistakably!
            out_hair = 0.0068 if t <= 0.80 else (0.0068 - (t - 0.80) * 0.085)
            shaft_pts.append(_wall_point(wall, u0 + du, z, out_hair))
            shaft_rads.append(0.0038 * (1.0 - 0.38 * t) if t < 0.80 else max(0.0004, 0.0024 * (1.0 - (t - 0.80) * 4.1)))
            if t <= 0.76:
                sheath_pts.append(_wall_point(wall, u0 + du, z, 0.0022))
                sheath_rads.append(0.0072 * (1.0 - 0.24 * t))

        add_tube_along_points(bm, shaft_pts, shaft_rads, sides=6, cap_ends=True, mat_index=0, uv_layer=uv)
        add_tube_along_points(bm, sheath_pts, sheath_rads, sides=6, cap_ends=True, mat_index=1, uv_layer=uv)

        # Arrector pili smooth muscle band: originates on follicle bulge (z~0.35), terminates INSIDE papillary dermis (z~0.492)!
        p_bulge = sheath_pts[4]
        side_sign = 1.0 if drift < 0.0 else -1.0
        target_z = 0.492
        dz_span = max(0.065, target_z - p_bulge.z)
        muscle_pts = [
            p_bulge + _wall_tangent_delta(wall, side_sign * 0.005, 0.0, 0.0008),
            p_bulge + _wall_tangent_delta(wall, side_sign * 0.019, dz_span * 0.35, 0.0014),
            p_bulge + _wall_tangent_delta(wall, side_sign * 0.036, dz_span * 0.72, 0.0010),
            p_bulge + _wall_tangent_delta(wall, side_sign * 0.052, dz_span, -0.0012),
        ]
        add_tube_along_points(bm, muscle_pts, [0.0032, 0.0044, 0.0040, 0.0024], sides=6, cap_ends=True, mat_index=2, uv_layer=uv)

    obj = finalize_mesh(bm, "Detail_HairFollicle", col, mat=None, smooth=True)
    obj.data.materials.append(mat_hair)
    obj.data.materials.append(mat_sheath)
    obj.data.materials.append(mat_arrector)
    return obj


def build_sebaceous_glands_v2(col: bpy.types.Collection, mat_seb: bpy.types.Material) -> bpy.types.Object:
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    rng = random.Random(2077)

    # Lobulated grape-cluster acini + short excretory neck duct hugging every cutaway follicle inside Layer_04_Tamra zone
    for wall, u0, rz, drift in CUTAWAY_FOLLICLES:
        t_seb = 0.415  # aligns around z ~ 0.378 (inside Tamra 0.340..0.402 for clean explode!)
        du_f = drift * (t_seb ** 1.15) + 0.007 * math.sin(t_seb * math.pi * 1.6)
        side_s = 1.0 if drift >= 0.0 else -1.0
        base = _wall_point(wall, u0 + du_f + side_s * 0.021, 0.376, 0.0055)
        neck_end = _wall_point(wall, u0 + du_f + side_s * 0.005, 0.386, 0.0042)
        add_tube_along_points(bm, [base, neck_end], [0.0065, 0.0042], sides=5, cap_ends=True, uv_layer=uv)

        is_y_norm = wall in ("front", "back")
        for k in range(9):
            ang = k * (2.0 * math.pi / 9.0) + rng.uniform(-0.22, 0.22)
            rad_spread = rng.uniform(0.006, 0.017)
            du = math.cos(ang) * rad_spread
            dz = math.sin(ang) * rad_spread * 1.18
            dout = rng.uniform(-0.003, 0.004)
            p = base + _wall_tangent_delta(wall, du, dz, dout)
            r = rng.uniform(0.0072, 0.0115)
            ell_rad = Vector((r * 1.05, r * 0.78, r * 1.12)) if is_y_norm else Vector((r * 0.78, r * 1.05, r * 1.12))
            add_ellipsoid(bm, p, ell_rad, segments=7, rings=5, uv_layer=uv)

    return finalize_mesh(bm, "Detail_SebaceousGland", col, mat=mat_seb, smooth=True)


def build_sweat_glands_v2(col: bpy.types.Collection, mat_gland: bpy.types.Material) -> bpy.types.Object:
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")

    anchors = [
        ("front", -0.095, 0.205),
        ("front", 0.145, 0.200),
        ("right", 0.005, 0.204),
        ("left", -0.185, 0.208),
    ]
    for wall, u0, cz in anchors:
        center = _wall_point(wall, u0, cz, 0.0042)
        pts: List[Vector] = []
        rads: List[float] = []
        # Tightly knotted smooth 3D eccrine secretory coil ball
        for k in range(48):
            t = k / 47.0
            ang = t * 9.0 * math.pi
            rad = 0.022 * (0.16 + 0.84 * math.sin(t * math.pi * 0.94))
            du = math.cos(ang) * rad
            dz = math.sin(ang) * rad * 0.88 + 0.006 * math.sin(ang * 2.1)
            dout = 0.002 + math.sin(ang * 1.8 + 0.5) * 0.0048
            pts.append(center + _wall_tangent_delta(wall, du, dz, dout))
            rads.append(0.0045)
        # Silky ascending helical duct reaching Avabhasini surface
        last = pts[-1]
        for k in range(1, 29):
            t = k / 28.0
            z = last.z + t * (0.542 - last.z)
            wave = math.sin(t * 5.8 * math.pi) * (0.0085 + 0.0028 * (1.0 - t))
            dout = 0.0038 - max(0.0, t - 0.84) * 0.055
            p = _wall_point(wall, u0 + wave, z, dout)
            pts.append(p)
            rads.append(0.0026 * (1.0 - 0.22 * t))
        add_tube_along_points(bm, pts, rads, sides=5, cap_ends=True, uv_layer=uv)
        # Subtle epidermal sweat pore ring
        pore_c = pts[-1]
        add_ellipsoid(bm, pore_c, Vector((0.0052, 0.0052, 0.0022)), segments=6, rings=3, uv_layer=uv)

    return finalize_mesh(bm, "Detail_SweatGland", col, mat=mat_gland, smooth=True)


def build_vessels_v2(
    col: bpy.types.Collection,
    mat_artery: bpy.types.Material,
    mat_vein: bpy.types.Material,
) -> bpy.types.Object:
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")

    def add_tree(points: List[Vector], r0: float, r1: float, mat_idx: int, sides: int = 5) -> None:
        rads = [r0 + (r1 - r0) * (i / max(len(points) - 1, 1)) for i in range(len(points))]
        add_tube_along_points(bm, points, rads, sides=sides, cap_ends=True, mat_index=mat_idx, uv_layer=uv)

    # Trunks + rising branched arterioles/venules + arch-shaped papillary capillary hairpin loops
    for wall, span_lo, span_hi, loop_us in [
        ("front", -0.312, 0.312, [-0.265, -0.150, -0.025, 0.100, 0.200, 0.285]),
        ("right", -0.312, 0.312, [-0.245, -0.090, 0.075, 0.240]),
        ("left", -0.312, 0.312, [-0.230, -0.045, 0.145]),
    ]:
        art_trunk = [
            _wall_point(wall, span_lo + (span_hi - span_lo) * (i / 14.0), 0.174 + 0.011 * math.sin(i * 0.85), 0.0050)
            for i in range(15)
        ]
        vein_trunk = [
            _wall_point(wall, span_lo + (span_hi - span_lo) * (i / 14.0), 0.160 + 0.009 * math.cos(i * 0.78), 0.0058)
            for i in range(15)
        ]
        add_tree(art_trunk, 0.0074, 0.0066, 0, sides=6)
        add_tree(vein_trunk, 0.0072, 0.0064, 1, sides=6)

        for idx, u_base in enumerate(loop_us):
            apex_z = 0.486 + 0.016 * math.sin(idx * 1.9)
            w_spread = 0.016
            # Ascending red arteriole limb
            a_pts = []
            for k in range(9):
                t = k / 8.0
                z = 0.174 + (apex_z - 0.174) * t
                lat = -w_spread * 0.55 + math.sin(t * 4.5 + idx) * 0.009
                a_pts.append(_wall_point(wall, u_base + lat, z, 0.0044))
            add_tree(a_pts, 0.0036, 0.0014, 0, sides=5)

            # Descending blue venule limb connected via hairpin loop arch!
            v_pts = []
            for k in range(9):
                t = k / 8.0
                z = apex_z - (apex_z - 0.160) * t
                lat = w_spread * 0.55 + math.cos(t * 4.2 + idx * 1.3) * 0.008
                v_pts.append(_wall_point(wall, u_base + lat, z, 0.0048))
            add_tree(v_pts, 0.0014, 0.0034, 1, sides=5)

            # Smooth semicircular capillary hairpin arch right inside dermal papillae crest!
            a_end = a_pts[-1]
            v_end = v_pts[0]
            mid_u = u_base + (math.sin(4.5 + idx) * 0.009 + math.cos(4.2 + idx * 1.3) * 0.008) * 0.5
            half_span = max(0.004, abs((v_end - a_end).length) * 0.5)
            arch_pts = []
            for s in range(9):
                ang = math.pi * (1.0 - s / 8.0)
                uu = mid_u + math.cos(ang) * half_span
                zz = apex_z + math.sin(ang) * 0.014
                arch_pts.append(_wall_point(wall, uu, zz, 0.0045))
            arch_pts[0] = a_end
            arch_pts[-1] = v_end
            add_tree(arch_pts, 0.0016, 0.0016, 0, sides=5)

            # Lateral sub-papillary anastomosing twigs at Rohini / Vedini boundary
            twig_dir = 1.0 if (idx % 2 == 0) else -1.0
            mid_z = 0.285 + 0.045 * (idx % 3)
            twig = [
                _wall_point(wall, u_base, mid_z, 0.0046),
                _wall_point(wall, u_base + twig_dir * 0.028, mid_z + 0.022, 0.0042),
                _wall_point(wall, u_base + twig_dir * 0.056, mid_z + 0.042, 0.0036),
            ]
            add_tree(twig, 0.0020, 0.0009, 0 if idx % 2 == 0 else 1, sides=4)

    obj = finalize_mesh(bm, "Detail_Vessels", col, mat=None, smooth=True)
    obj.data.materials.append(mat_artery)
    obj.data.materials.append(mat_vein)
    return obj


def build_nerves_v2(
    col: bpy.types.Collection,
    mat_nerves: bpy.types.Material,
    mat_corpuscle: bpy.types.Material,
) -> bpy.types.Object:
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    rng = random.Random(2055)

    for wall in ("front", "right", "left"):
        is_y_norm = wall == "front"
        # Smooth horizontal myelinated nerve plexus in Vedini (clamped cleanly inside rounded corners!)
        for row in range(3):
            z0 = 0.274 + row * 0.025
            pts: List[Vector] = []
            rads: List[float] = []
            for k in range(28):
                u = -0.312 + 0.624 * (k / 27.0)
                z = z0 + math.sin(u * 16.0 + row * 2.2) * 0.010 + math.cos(u * 27.0 - row) * 0.0035
                pts.append(_wall_point(wall, u, z, 0.0062))
                # Gentle physiological Nodes of Ranvier waisting (no needle-sharp pinch!)
                rads.append(0.0021 if (k % 4 == 2) else 0.0026)
            add_tube_along_points(bm, pts, rads, sides=5, cap_ends=True, mat_index=0, uv_layer=uv)

        # Ascending forked free nerve endings + Meissner's corpuscles inside papillary crests
        for k in range(6):
            u0 = -0.255 + k * 0.102 + rng.uniform(-0.015, 0.015)
            z_top = rng.uniform(0.395, 0.488)
            du = rng.uniform(-0.040, 0.040)
            twig: List[Vector] = []
            for s in range(7):
                t = s / 6.0
                uu = u0 + du * (t ** 0.9) + 0.010 * math.sin(t * 5.2 + k)
                zz = 0.276 + (z_top - 0.276) * t
                twig.append(_wall_point(wall, uu, zz, 0.0048))
            add_tube_along_points(bm, twig, [0.0022 * (1.0 - 0.56 * (s / 6.0)) for s in range(7)], sides=4, cap_ends=True, mat_index=0, uv_layer=uv)

            # Meissner tactile corpuscle (smooth ovoid pearly capsule) at papillary tip on alternating endings
            if k % 2 == 0:
                tip = twig[-1]
                rad = Vector((0.0075, 0.0052, 0.0135)) if is_y_norm else Vector((0.0052, 0.0075, 0.0135))
                add_ellipsoid(bm, tip, rad, segments=10, rings=6, mat_index=1, uv_layer=uv)

            # Forked sensory branchlet
            fb = twig[3]
            f_pts = [
                fb,
                fb + _wall_tangent_delta(wall, -du * 0.55, 0.028, 0.0),
                fb + _wall_tangent_delta(wall, -du * 0.92, 0.056, -0.0005),
            ]
            add_tube_along_points(bm, f_pts, [0.0014, 0.0010, 0.0006], sides=4, cap_ends=True, mat_index=0, uv_layer=uv)

        # Pacinian lamellar pressure corpuscles (distinct concentric oval capsules in deep dermis)
        pac_us = [-0.145, 0.170] if wall == "front" else [0.085]
        for pu in pac_us:
            stem_top = _wall_point(wall, pu, 0.274, 0.0052)
            pac_c = _wall_point(wall, pu + 0.010, 0.228, 0.0062)
            add_tube_along_points(bm, [stem_top, pac_c], [0.0018, 0.0016], sides=4, cap_ends=True, mat_index=0, uv_layer=uv)
            rad = Vector((0.0135, 0.0085, 0.0195)) if is_y_norm else Vector((0.0085, 0.0135, 0.0195))
            add_ellipsoid(bm, pac_c, rad, segments=10, rings=6, mat_index=1, uv_layer=uv)

    obj = finalize_mesh(bm, "Detail_Nerves", col, mat=None, smooth=True)
    obj.data.materials.append(mat_nerves)
    obj.data.materials.append(mat_corpuscle)
    return obj


def build_adipose_v2(
    col: bpy.types.Collection,
    mat_adipose: bpy.types.Material,
    mat_septa: bpy.types.Material,
) -> bpy.types.Object:
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    rng = random.Random(2303)

    # Rebalanced tri count: 6x3 segments for compact multi-scale interlocking golden lobules + fibrous septa!
    per_side = 16
    for side_idx, wall in enumerate(("front", "right", "back", "left")):
        is_y_norm = wall in ("front", "back")
        for row in range(3):
            for i in range(per_side):
                t = -0.320 + 0.640 * (i + 0.42 * (row % 2)) / per_side
                if abs(t) > 0.326:
                    continue
                z = 0.098 + row * 0.019 + rng.uniform(-0.004, 0.004)
                rx = rng.uniform(0.016, 0.023)
                ry = rng.uniform(0.009, 0.014)
                rz = rng.uniform(0.011, 0.017)
                c = _wall_point(wall, t, z, 0.0022)
                rad = Vector((rx, ry, rz)) if is_y_norm else Vector((ry, rx, rz))
                rot = Euler((rng.uniform(-0.26, 0.26), rng.uniform(-0.26, 0.26), rng.uniform(-0.26, 0.26))).to_matrix()
                add_ellipsoid(bm, c, rad, segments=6, rings=3, mat_index=0, rot_matrix=rot, uv_layer=uv)

        # Fibrous collagen septa bands weaving diagonally across adipose cushion
        for s_idx in range(5):
            su = -0.255 + s_idx * 0.128 + rng.uniform(-0.018, 0.018)
            lean = rng.uniform(-0.036, 0.036)
            pts = [
                _wall_point(wall, su, 0.088, 0.0075),
                _wall_point(wall, su + lean * 0.55, 0.118, 0.0085),
                _wall_point(wall, su + lean, 0.146, 0.0068),
            ]
            add_tube_along_points(bm, pts, [0.0028, 0.0032, 0.0026], sides=4, cap_ends=True, mat_index=1, uv_layer=uv)

    obj = finalize_mesh(bm, "Detail_Adipose", col, mat=None, smooth=True)
    obj.data.materials.append(mat_adipose)
    obj.data.materials.append(mat_septa)
    return obj


def build_muscle_base_v2(
    col: bpy.types.Collection,
    mat_muscle: bpy.types.Material,
    mat_fascia: bpy.types.Material,
) -> bpy.types.Object:
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")

    hw = HALF_W + 0.0022
    hd = HALF_D + 0.0022
    n_seg = 16
    z_rings = 10
    z_lo, z_hi = 0.000, 0.086

    # Build rounded-corner striated skeletal muscle fascicle block (5 distinct stacked muscle belly swells!)
    def build_wall(p0, p1, _nx, _ny):
        cr = CORNER_R + 0.001
        iw = hw - cr
        id_ = hd - cr
        grid = []
        for zr in range(z_rings + 1):
            zt = zr / z_rings
            z = z_lo + (z_hi - z_lo) * zt
            # Pronounced horizontal parallel fascicle bundle swells wrapping seamlessly around corners!
            fascicle = abs(math.sin(zt * math.pi * 5.0))
            groove = ((fascicle ** 0.55) * 0.0068 - 0.0014) * min(1.0, zt * 8.0)
            row = []
            for s in range(n_seg + 1):
                st = s / n_seg
                px = p0[0] + (p1[0] - p0[0]) * st
                py = p0[1] + (p1[1] - p0[1]) * st
                rx, ry = round_square_xy(px, py, hw, hd, cr)
                # Smooth outward rounded-rect normal eliminates corner accordion zig-zags
                cx = max(-iw, min(iw, rx))
                cy = max(-id_, min(id_, ry))
                onx, ony = rx - cx, ry - cy
                olen = math.hypot(onx, ony)
                if olen > 1e-6:
                    onx, ony = onx / olen, ony / olen
                else:
                    onx, ony = _nx, _ny
                wave_z = 0.0016 * math.sin((rx + ry) * 10.0) * math.sin(zt * math.pi)
                row.append(bm.verts.new((rx + onx * groove, ry + ony * groove, z + wave_z)))
            grid.append(row)
        for zr in range(z_rings):
            for s in range(n_seg):
                f = bm.faces.new([grid[zr][s], grid[zr][s + 1], grid[zr + 1][s + 1], grid[zr + 1][s]])
                f.material_index = 0
                f.smooth = True
                for loop, uv_c in zip(f.loops, [(s / n_seg, zr / z_rings), ((s + 1) / n_seg, zr / z_rings), ((s + 1) / n_seg, (zr + 1) / z_rings), (s / n_seg, (zr + 1) / z_rings)]):
                    loop[uv].uv = uv_c

    build_wall((-hw, -hd), (hw, -hd), 0.0, -1.0)
    build_wall((hw, -hd), (hw, hd), 1.0, 0.0)
    build_wall((hw, hd), (-hw, hd), 0.0, 1.0)
    build_wall((-hw, hd), (-hw, -hd), -1.0, 0.0)

    # Solid rounded bottom cap plate matching muscle wall corners
    bot_ring = []
    for p0, p1 in [((-hw, -hd), (hw, -hd)), ((hw, -hd), (hw, hd)), ((hw, hd), (-hw, hd)), ((-hw, hd), (-hw, -hd))]:
        for s in range(n_seg):
            st = s / n_seg
            rx, ry = round_square_xy(p0[0] + (p1[0] - p0[0]) * st, p0[1] + (p1[1] - p0[1]) * st, hw, hd, CORNER_R + 0.001)
            bot_ring.append(bm.verts.new((rx, ry, 0.0)))
    fb = bm.faces.new(list(reversed(bot_ring)))
    fb.material_index = 0
    fb.smooth = False
    for loop in fb.loops:
        v_co = loop.vert.co
        loop[uv].uv = ((v_co.x + hw) / (2.0 * hw), (v_co.y + hd) / (2.0 * hd))

    # Thin pearly epimysium fascia collar separating muscle fascicles from adipose cushion
    f_lo, f_hi = 0.083, 0.090
    fhw, fhd = hw + 0.0020, hd + 0.0020
    for p0, p1, nx, ny in [
        ((-fhw, -fhd), (fhw, -fhd), 0.0, -1.0),
        ((fhw, -fhd), (fhw, fhd), 1.0, 0.0),
        ((fhw, fhd), (-fhw, fhd), 0.0, 1.0),
        ((-fhw, fhd), (-fhw, -fhd), -1.0, 0.0),
    ]:
        bot_r, top_r = [], []
        for s in range(n_seg + 1):
            st = s / n_seg
            px = p0[0] + (p1[0] - p0[0]) * st
            py = p0[1] + (p1[1] - p0[1]) * st
            rx, ry = round_square_xy(px, py, fhw, fhd, CORNER_R + 0.004)
            dz = 0.0022 * math.sin((rx + ry) * 8.5)
            bot_r.append(bm.verts.new((rx + nx * 0.001, ry + ny * 0.001, f_lo + dz)))
            top_r.append(bm.verts.new((rx + nx * 0.001, ry + ny * 0.001, f_hi + dz)))
        for s in range(n_seg):
            ff = bm.faces.new([bot_r[s], bot_r[s + 1], top_r[s + 1], top_r[s]])
            ff.material_index = 1
            ff.smooth = True
            for loop, uv_c in zip(ff.loops, [(s / n_seg, 0.0), ((s + 1) / n_seg, 0.0), ((s + 1) / n_seg, 1.0), (s / n_seg, 1.0)]):
                loop[uv].uv = uv_c

    obj = finalize_mesh(bm, "Detail_MuscleBase", col, mat=None, smooth=True)
    obj.data.materials.append(mat_muscle)
    obj.data.materials.append(mat_fascia)
    return obj


def _clear_scene_safe() -> None:
    """Clears scene data without calling read_factory_settings (safe inside live blender-mcp)."""
    ensure_dirs()
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    for col in list(bpy.data.collections):
        bpy.data.collections.remove(col)
    for mesh in list(bpy.data.meshes):
        if mesh.users == 0:
            bpy.data.meshes.remove(mesh)
    for mat in list(bpy.data.materials):
        if mat.users == 0:
            bpy.data.materials.remove(mat)
    for img in list(bpy.data.images):
        if img.users == 0:
            bpy.data.images.remove(img)
    for ng in list(bpy.data.node_groups):
        if ng.users == 0:
            bpy.data.node_groups.remove(ng)


def build_skin_layers_block_v2(save_files: bool = True, use_factory_reset: bool = False) -> List[bpy.types.Object]:
    if use_factory_reset:
        reset_scene()
    else:
        _clear_scene_safe()
    col_layers = ensure_collection("COL_SkinLayers")
    col_details = ensure_collection("COL_AnatomicalDetails")
    mats = create_layer_materials()
    created: List[bpy.types.Object] = []

    for idx, (name, mat_name, zb, zt, w_amp, phase, p_amp, n_grid) in enumerate(LAYER_SPECS):
        if idx < len(LAYER_SPECS) - 1:
            _, _, _, _, wb_amp, wb_phase, pb_amp, _ = LAYER_SPECS[idx + 1]
        else:
            wb_amp, wb_phase, pb_amp = 0.0, 0.0, 0.0
        slab = build_layer_slab_v2(
            name, mats[mat_name], zb, zt,
            wb_amp, wb_phase, pb_amp,
            w_amp, phase, p_amp,
            col_layers, n_grid=n_grid,
            apply_top_pores=(idx == 0),
        )
        created.append(slab)

    created.append(build_hair_follicles_v2(col_details, mats["MAT_Hair"], mats["MAT_FollicleSheath"], mats["MAT_ArrectorPili"]))
    created.append(build_sweat_glands_v2(col_details, mats["MAT_SweatGland"]))
    created.append(build_sebaceous_glands_v2(col_details, mats["MAT_Sebaceous"]))
    created.append(build_vessels_v2(col_details, mats["MAT_Artery"], mats["MAT_Vein"]))
    created.append(build_nerves_v2(col_details, mats["MAT_Nerves"], mats["MAT_Corpuscle"]))
    created.append(build_adipose_v2(col_details, mats["MAT_Adipose"], mats["MAT_Septa"]))
    created.append(build_muscle_base_v2(col_details, mats["MAT_MuscleBase"], mats["MAT_Fascia"]))

    # Print tri breakdown immediately
    total_tris = 0
    for o in created:
        tc = count_object_tris(o)
        total_tris += tc
        print(f"  {o.name}: {tc} tris, mats={[m.name for m in o.data.materials if m]}")
    print(f"TOTAL TRIS: {total_tris} / 42000")

    if save_files:
        blend_path = save_blend("skin_layers_block.blend")
        glb_path = export_glb("skin_layers_block.glb", created)
        print(f"SAVED: {blend_path}")
        print(f"EXPORTED: {glb_path} ({glb_path.stat().st_size} bytes)")
    return created


def _setup_preview_studio(
    cam_loc: Tuple[float, float, float],
    target: Tuple[float, float, float],
    lens_mm: float = 50.0,
    res_x: int = 920,
    res_y: int = 680,
    samples: int = 28,
) -> None:
    scene = bpy.context.scene
    try:
        scene.render.engine = "CYCLES"
    except TypeError:
        pass
    scene.cycles.device = "CPU"
    scene.cycles.samples = samples
    scene.cycles.use_adaptive_sampling = True
    try:
        scene.cycles.use_denoising = True
    except Exception:
        pass
    scene.render.resolution_x = res_x
    scene.render.resolution_y = res_y
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    vts = [i.identifier for i in scene.view_settings.bl_rna.properties["view_transform"].enum_items]
    if "AgX" in vts:
        scene.view_settings.view_transform = "AgX"
    elif "Filmic" in vts:
        scene.view_settings.view_transform = "Filmic"
    scene.view_settings.exposure = 0.20

    if scene.world is None:
        scene.world = bpy.data.worlds.new("StudioWorld")
    if scene.world.node_tree is None:
        scene.world.use_nodes = True
    bg = next((n for n in scene.world.node_tree.nodes if n.type == "BACKGROUND"), None)
    if bg is not None:
        bg.inputs["Color"].default_value = (0.048, 0.056, 0.072, 1.0)
        bg.inputs["Strength"].default_value = 0.85

    for o in list(bpy.data.objects):
        if o.type in {"LIGHT", "CAMERA"}:
            bpy.data.objects.remove(o, do_unlink=True)

    tgt_vec = Vector(target)
    span = max((Vector(cam_loc) - tgt_vec).length, 0.4)

    def add_area(name: str, loc: Tuple[float, float, float], energy: float, size: float, color=(1.0, 1.0, 1.0)):
        ldata = bpy.data.lights.new(name=name, type="AREA")
        ldata.energy = energy * (span * span)
        ldata.size = size * span
        ldata.color = color
        lobj = bpy.data.objects.new(name, ldata)
        scene.collection.objects.link(lobj)
        lobj.location = loc
        lobj.rotation_euler = (tgt_vec - Vector(loc)).to_track_quat("-Z", "Y").to_euler()

    # Warm clinical inspection studio lighting
    add_area("KeyLight", (tgt_vec.x + span * 1.15, tgt_vec.y - span * 1.25, tgt_vec.z + span * 1.00), 34.0, 0.65, (1.0, 0.95, 0.88))
    add_area("FillLight", (tgt_vec.x - span * 1.35, tgt_vec.y - span * 0.72, tgt_vec.z + span * 0.42), 16.0, 0.95, (1.0, 0.93, 0.86))
    add_area("RimLight", (tgt_vec.x + span * 0.20, tgt_vec.y + span * 1.45, tgt_vec.z + span * 1.08), 24.0, 0.72, (0.94, 0.97, 1.0))

    cdata = bpy.data.cameras.new("RenderCam")
    cdata.lens = lens_mm
    cdata.clip_start = 0.01
    cdata.clip_end = 50.0
    cobj = bpy.data.objects.new("RenderCam", cdata)
    scene.collection.objects.link(cobj)
    cobj.location = cam_loc
    cobj.rotation_euler = (tgt_vec - Vector(cam_loc)).to_track_quat("-Z", "Y").to_euler()
    scene.camera = cobj


def render_previews(skin_objs: List[bpy.types.Object], prefix: str = "TASK-13-blender") -> None:
    ensure_dirs()
    _setup_preview_studio((1.18, -1.28, 0.84), (0.0, 0.0, 0.27), lens_mm=52.0, res_x=960, res_y=720, samples=28)
    bpy.context.scene.render.filepath = str(PREVIEW_DIR / f"{prefix}_34.png")
    bpy.ops.render.render(write_still=True)

    _setup_preview_studio((0.0, -1.52, 0.30), (0.0, 0.0, 0.27), lens_mm=54.0, res_x=960, res_y=680, samples=24)
    bpy.context.scene.render.filepath = str(PREVIEW_DIR / f"{prefix}_front.png")
    bpy.ops.render.render(write_still=True)

    # Close-up on dermal papillae, hair follicles, sebaceous acini, capillary loops & corpuscles
    _setup_preview_studio((0.28, -0.78, 0.44), (0.02, -0.34, 0.36), lens_mm=60.0, res_x=920, res_y=680, samples=28)
    bpy.context.scene.render.filepath = str(PREVIEW_DIR / f"{prefix}_closeup.png")
    bpy.ops.render.render(write_still=True)

    # Exploded shot (in-memory only — .blend and .glb already saved assembled!)
    offsets = {
        "Layer_01_Avabhasini": 0.44,
        "Layer_02_Lohita": 0.35,
        "Layer_03_Shweta": 0.26,
        "Layer_04_Tamra": 0.18,
        "Layer_05_Vedini": 0.10,
        "Layer_06_Rohini": 0.03,
        "Layer_07_Mamsadhara": -0.02,
        "Detail_HairFollicle": 0.44,
        "Detail_SebaceousGland": 0.18,
        "Detail_Nerves": 0.10,
        "Detail_Vessels": 0.03,
        "Detail_SweatGland": 0.03,
        "Detail_Adipose": -0.02,
        "Detail_MuscleBase": -0.02,
    }
    for o in skin_objs:
        if o.name in offsets:
            o.location.z = offsets[o.name]
    _setup_preview_studio((1.38, -1.55, 0.96), (0.0, 0.0, 0.48), lens_mm=44.0, res_x=920, res_y=720, samples=24)
    bpy.context.scene.render.filepath = str(PREVIEW_DIR / f"{prefix}_exploded.png")
    bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    do_render = "--render-previews" in sys.argv
    objs = build_skin_layers_block_v2(save_files=True, use_factory_reset=True)
    if do_render:
        render_previews(objs)

