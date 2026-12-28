"""Build Twacha-Shareera v1.1.0 anatomical clinical 3D VR left & right hands.

Safe for both live `blender-mcp` (via `_clear_scene_safe()`, NEVER calling
`read_factory_settings`) and headless Blender 5.3.1 CLI fallback:
  /usr/bin/blender -b --factory-startup --disable-autoexec --python-exit-code 1 \
      -P tools/blender/build_vr_hands.py

Outputs:
  - tools/blender_src/vr_hands.blend
  - assests/models/generated/vr_hand_left.glb   (<= 4,000 tris, +Y Up)
  - assests/models/generated/vr_hand_right.glb  (<= 4,000 tris, +Y Up)
  - .agent/screenshots/TASK-14-blender_hands.png
  - Updates tools/blender/qa_report.json with vr_hand_left & vr_hand_right

Coordinate Frame (Blender Z-up -> glTF +Y Up -> Godot):
  Blender +X -> Godot +X (right)
  Blender +Y -> Godot -Z (forward aim)
  Blender +Z -> Godot +Y (up / dorsum)
So in Blender rest pose: palm faces DOWN (-Z), fingers extend FORWARD (+Y),
wrist sits BACK (-Y). In Godot, local +X rotation bends fingers UP (+Y) and
local -X rotation curls fingers DOWN (-Y) into the palm.
"""

from __future__ import annotations

import json
import math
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
    TEX_CACHE_DIR,
    add_ellipsoid,
    count_object_tris,
    ensure_collection,
    ensure_dirs,
    export_glb,
    fbm2d,
    finalize_mesh,
    get_principled_bsdf,
    height_to_normal,
    lerp_color,
    load_packed_image,
    save_blend,
    save_png,
    set_bsdf_input,
)

HAND_TRI_BUDGET = 4000


def _clear_scene_safe() -> None:
    """Clear scene datablocks without calling read_factory_settings (keeps MCP alive)."""
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    for col in list(bpy.data.collections):
        bpy.data.collections.remove(col)
    for block_store in (
        bpy.data.meshes,
        bpy.data.materials,
        bpy.data.images,
        bpy.data.lights,
        bpy.data.cameras,
        bpy.data.node_groups,
    ):
        for item in list(block_store):
            if item.users == 0:
                block_store.remove(item)
    ensure_dirs()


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


def _attach_gltf_occlusion(mat: bpy.types.Material, ao_arr: np.ndarray, prefix: str) -> None:
    nt = mat.node_tree
    if nt is None:
        return
    p = save_png(ao_arr, TEX_CACHE_DIR / f"{prefix}_ao.png")
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = load_packed_image(p, "Non-Color")
    tex.location = (-420, -560)
    ng = _get_or_create_gltf_settings_group()
    grp = nt.nodes.new("ShaderNodeGroup")
    grp.name = "glTF Material Output"
    grp.node_tree = ng
    grp.location = (80, -520)
    if "Occlusion" in grp.inputs:
        nt.links.new(tex.outputs["Color"], grp.inputs["Occlusion"])


def _build_hand_materials() -> Dict[str, bpy.types.Material]:
    """Build cohesive clinical slate-blue/pearlescent VR medical-hand PBR materials."""
    size = 512
    n_fine = fbm2d(size, size, base_fy=10, base_fx=10, octaves=4, seed=41)
    n_micro = fbm2d(size, size, base_fy=28, base_fx=28, octaves=3, seed=42)
    yy, xx = np.meshgrid(
        np.linspace(0.0, 1.0, size, endpoint=False, dtype=np.float32),
        np.linspace(0.0, 1.0, size, endpoint=False, dtype=np.float32),
        indexing="ij",
    )

    # Fine diagonal clinical weave / satin medical glove micro-texture (subtle!)
    weave = 0.5 + 0.25 * np.sin((xx * 72.0 + yy * 72.0) * math.pi) + 0.25 * np.sin((xx * 72.0 - yy * 72.0) * math.pi)
    v_grad = np.clip(yy, 0.0, 1.0)
    body_base = lerp_color((0.11, 0.21, 0.33), (0.19, 0.33, 0.48), 0.32 + 0.44 * v_grad + 0.24 * n_fine)
    # Subtle anatomical crease shadow lines near mid-height
    crease = np.exp(-((yy - 0.52) / 0.04) ** 2) * 0.18 + np.exp(-((yy - 0.25) / 0.03) ** 2) * 0.10
    body_rgb = np.clip(body_base * (1.0 - crease[..., None]) + (weave[..., None] - 0.5) * 0.012, 0.0, 1.0)
    body_rough = np.clip(0.30 + 0.14 * n_micro + 0.06 * (1.0 - weave) + 0.10 * crease, 0.22, 0.60)
    body_h = 0.65 * n_micro + 0.35 * weave - 0.28 * crease
    body_nrm = height_to_normal(body_h, strength=0.85)
    body_ao = np.clip(0.95 - 0.26 * crease - 0.06 * (1.0 - weave), 0.58, 1.0)

    def make_mat_pbr(
        name: str,
        albedo: Optional[np.ndarray] = None,
        base_color: Tuple[float, float, float, float] = (0.3, 0.45, 0.6, 1.0),
        rough_map: Optional[np.ndarray] = None,
        roughness: float = 0.35,
        nrm_map: Optional[np.ndarray] = None,
        ao_map: Optional[np.ndarray] = None,
        metallic: float = 0.12,
        coat_weight: float = 0.35,
        coat_roughness: float = 0.22,
        emission_color: Optional[Tuple[float, float, float, float]] = None,
        emission_strength: float = 0.0,
    ) -> bpy.types.Material:
        mat = bpy.data.materials.new(name=name)
        mat.use_nodes = True
        nt = mat.node_tree
        bsdf = get_principled_bsdf(mat)
        set_bsdf_input(bsdf, "Base Color", base_color)
        set_bsdf_input(bsdf, "Metallic", metallic)
        set_bsdf_input(bsdf, "Roughness", roughness)
        set_bsdf_input(bsdf, "Coat Weight", coat_weight)
        set_bsdf_input(bsdf, "Coat Roughness", coat_roughness)
        set_bsdf_input(bsdf, "Specular IOR Level", 0.55)
        if emission_color is not None and emission_strength > 0.0:
            set_bsdf_input(bsdf, "Emission Color", emission_color)
            set_bsdf_input(bsdf, "Emission Strength", emission_strength)
        if albedo is not None:
            p = save_png(albedo, TEX_CACHE_DIR / f"{name}_albedo.png")
            tex = nt.nodes.new("ShaderNodeTexImage")
            tex.image = load_packed_image(p, "sRGB")
            tex.location = (-420, 260)
            nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
        if rough_map is not None:
            p = save_png(rough_map, TEX_CACHE_DIR / f"{name}_rough.png")
            tex = nt.nodes.new("ShaderNodeTexImage")
            tex.image = load_packed_image(p, "Non-Color")
            tex.location = (-420, -20)
            nt.links.new(tex.outputs["Color"], bsdf.inputs["Roughness"])
        if nrm_map is not None:
            p = save_png(nrm_map, TEX_CACHE_DIR / f"{name}_normal.png")
            tex = nt.nodes.new("ShaderNodeTexImage")
            tex.image = load_packed_image(p, "Non-Color")
            tex.location = (-640, -300)
            nrm = nt.nodes.new("ShaderNodeNormalMap")
            nrm.inputs["Strength"].default_value = 0.85
            nrm.location = (-360, -300)
            nt.links.new(tex.outputs["Color"], nrm.inputs["Color"])
            nt.links.new(nrm.outputs["Normal"], bsdf.inputs["Normal"])
        if ao_map is not None:
            _attach_gltf_occlusion(mat, ao_map, name)
        return mat

    mat_body = make_mat_pbr(
        "MAT_Hand_Body",
        albedo=body_rgb,
        rough_map=body_rough,
        nrm_map=body_nrm,
        ao_map=body_ao,
        metallic=0.16,
        coat_weight=0.42,
        coat_roughness=0.22,
        emission_color=(0.04, 0.16, 0.30, 1.0),
        emission_strength=0.05,
    )

    # Joint collar / palmar pad material: darker satin slate-navy for crisp articulation contrast
    pad_rgb = lerp_color((0.045, 0.085, 0.145), (0.075, 0.125, 0.205), 0.35 + 0.65 * n_micro)
    pad_rough = np.clip(0.44 + 0.14 * n_fine, 0.36, 0.64)
    mat_joint = make_mat_pbr(
        "MAT_Hand_JointPad",
        albedo=pad_rgb,
        rough_map=pad_rough,
        metallic=0.28,
        coat_weight=0.20,
        coat_roughness=0.34,
    )

    # Anodized clinical wrist cuff housing
    cuff_rgb = lerp_color((0.04, 0.07, 0.12), (0.08, 0.125, 0.21), 0.3 + 0.7 * n_fine)
    cuff_rough = np.clip(0.24 + 0.12 * n_micro, 0.18, 0.42)
    mat_cuff = make_mat_pbr(
        "MAT_Hand_Cuff",
        albedo=cuff_rgb,
        rough_map=cuff_rough,
        metallic=0.68,
        coat_weight=0.45,
        coat_roughness=0.18,
    )

    # Glowing cyan tracking accent ring + subtle fingernail edge glint
    mat_glow = make_mat_pbr(
        "MAT_Hand_CyanGlow",
        base_color=(0.24, 0.88, 1.0, 1.0),
        roughness=0.18,
        metallic=0.05,
        coat_weight=0.6,
        coat_roughness=0.10,
        emission_color=(0.20, 0.86, 1.0, 1.0),
        emission_strength=3.4,
    )

    # Pearlescent pale ice-blue fingernail plates
    mat_nail = make_mat_pbr(
        "MAT_Hand_Nail",
        base_color=(0.66, 0.84, 0.96, 1.0),
        roughness=0.14,
        metallic=0.08,
        coat_weight=0.82,
        coat_roughness=0.08,
        emission_color=(0.18, 0.56, 0.78, 1.0),
        emission_strength=0.18,
    )

    return {
        "body": mat_body,
        "joint": mat_joint,
        "cuff": mat_cuff,
        "glow": mat_glow,
        "nail": mat_nail,
    }


def _assign_materials(obj: bpy.types.Object, mats: Sequence[bpy.types.Material]) -> None:
    # Do NOT call obj.data.materials.clear() in Blender 5.x: it resets face material_index to 0!
    for m in mats:
        obj.data.materials.append(m)


def _add_lofted_rings(
    bm: bmesh.types.BMesh,
    rings: Sequence[Sequence[bmesh.types.BMVert]],
    v_coords: Sequence[float],
    mat_index: int = 0,
    cap_start: bool = True,
    cap_end: bool = True,
    uv_layer=None,
) -> None:
    n_sides = len(rings[0])
    for ri in range(len(rings) - 1):
        r0 = rings[ri]
        r1 = rings[ri + 1]
        v0 = v_coords[ri]
        v1 = v_coords[ri + 1]
        for s in range(n_sides):
            sn = (s + 1) % n_sides
            f = bm.faces.new([r0[s], r0[sn], r1[sn], r1[s]])
            f.material_index = mat_index
            f.smooth = True
            if uv_layer is not None:
                u0 = s / n_sides
                u1 = (s + 1) / n_sides
                for loop, uv in zip(f.loops, [(u0, v0), (u1, v0), (u1, v1), (u0, v1)]):
                    loop[uv_layer].uv = uv
    if cap_start:
        c = sum((v.co for v in rings[0]), Vector()) / n_sides
        vc = bm.verts.new(c)
        for s in range(n_sides):
            sn = (s + 1) % n_sides
            f = bm.faces.new([rings[0][sn], rings[0][s], vc])
            f.material_index = mat_index
            f.smooth = True
            if uv_layer is not None:
                for loop in f.loops:
                    loop[uv_layer].uv = (0.5, v_coords[0])
    if cap_end:
        c = sum((v.co for v in rings[-1]), Vector()) / n_sides
        vc = bm.verts.new(c)
        for s in range(n_sides):
            sn = (s + 1) % n_sides
            f = bm.faces.new([rings[-1][s], rings[-1][sn], vc])
            f.material_index = mat_index
            f.smooth = True
            if uv_layer is not None:
                for loop in f.loops:
                    loop[uv_layer].uv = (0.5, v_coords[-1])


def _make_empty(name: str, col: bpy.types.Collection, parent: Optional[bpy.types.Object], local_pos: Tuple[float, float, float], local_euler: Tuple[float, float, float] = (0.0, 0.0, 0.0)) -> bpy.types.Object:
    emp = bpy.data.objects.new(name, None)
    emp.empty_display_type = "PLAIN_AXES"
    emp.empty_display_size = 0.014
    col.objects.link(emp)
    if parent is not None:
        emp.parent = parent
    emp.location = local_pos
    emp.rotation_euler = Euler(local_euler, "XYZ")
    return emp


def _build_wrist_cuff(name: str, col: bpy.types.Collection, mats: Dict[str, bpy.types.Material], sign: float) -> bpy.types.Object:
    """Build sleek anodized clinical wrist cuff with recessed cyan optical tracking ring."""
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    sides = 16

    # (y, rx, rz, z_off, mat_idx) — mat 0=cuff, 1=glow, 2=joint inner lining
    profile = [
        (-0.098, 0.0325, 0.0235, -0.0020, 0),
        (-0.094, 0.0345, 0.0252, -0.0020, 0),
        (-0.081, 0.0338, 0.0246, -0.0016, 0),
        (-0.079, 0.0326, 0.0237, -0.0014, 1),  # recessed glow ring start
        (-0.074, 0.0326, 0.0237, -0.0012, 1),  # glow ring end
        (-0.072, 0.0338, 0.0246, -0.0010, 0),
        (-0.056, 0.0330, 0.0236, -0.0005, 0),
        (-0.049, 0.0315, 0.0222, 0.0000, 0),
        (-0.048, 0.0285, 0.0196, 0.0000, 2),   # dark inner wrist collar
        (-0.056, 0.0278, 0.0190, -0.0005, 2),
    ]

    rings: List[List[bmesh.types.BMVert]] = []
    vs: List[float] = []
    for idx, (y, rx, rz, z_off, _mi) in enumerate(profile):
        ring: List[bmesh.types.BMVert] = []
        for s in range(sides):
            ang = 2.0 * math.pi * s / sides
            # Slightly flatter volar (bottom) and wider dorsal arch
            ca = math.cos(ang)
            sa = math.sin(ang)
            r_scale = 1.0 + (0.04 if sa > 0 else -0.03) * (sa * sa)
            x = ca * rx * r_scale + 0.001 * sign
            z = sa * rz * r_scale + z_off
            ring.append(bm.verts.new(Vector((x, y, z))))
        rings.append(ring)
        vs.append(idx / max(len(profile) - 1, 1))

    for ri in range(len(rings) - 1):
        mat_idx = profile[ri][4]
        if ri == 2 or ri == 4:
            mat_idx = 0
        if ri == 3:
            mat_idx = 1
        if ri >= 7:
            mat_idx = 2
        r0 = rings[ri]
        r1 = rings[ri + 1]
        v0, v1 = vs[ri], vs[ri + 1]
        for s in range(sides):
            sn = (s + 1) % sides
            f = bm.faces.new([r0[s], r0[sn], r1[sn], r1[s]])
            f.material_index = mat_idx
            f.smooth = True
            for loop, luv in zip(f.loops, [(s / sides, v0), ((s + 1) / sides, v0), ((s + 1) / sides, v1), (s / sides, v1)]):
                loop[uv].uv = luv

    # Subtle dorsal status bezel (small sleek ridge on back of cuff)
    add_ellipsoid(
        bm,
        center=Vector((0.0, -0.064, 0.0238)),
        radii=Vector((0.0082, 0.0052, 0.0020)),
        segments=8,
        rings=3,
        mat_index=1,
        uv_layer=uv,
    )

    # Cap forearm back opening with dark inner joint pad
    back_center = bm.verts.new(Vector((0.001 * sign, -0.095, -0.002)))
    for s in range(sides):
        sn = (s + 1) % sides
        f = bm.faces.new([rings[0][sn], rings[0][s], back_center])
        f.material_index = 2
        f.smooth = True
        for loop in f.loops:
            loop[uv].uv = (0.5, 0.0)

    obj = finalize_mesh(bm, name, col, smooth=True)
    _assign_materials(obj, [mats["cuff"], mats["glow"], mats["joint"]])
    return obj


def _build_palm(name: str, col: bpy.types.Collection, mats: Dict[str, bpy.types.Material], sign: float) -> bpy.types.Object:
    """Build sculpted anatomical metacarpal palm with arch, thenar/hypothenar pads, and tendon ridges.

    sign = +1.0 for RIGHT hand (thumb at -X, pinky at +X).
    sign = -1.0 for LEFT hand (thumb at +X, pinky at -X).
    """
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    sides = 18
    # Y stations from inside wrist cuff (-0.058) to knuckle line (+0.038)
    y_vals = [-0.058, -0.042, -0.024, -0.006, 0.012, 0.028, 0.038]
    rings: List[List[bmesh.types.BMVert]] = []
    vs: List[float] = []

    for ri, y in enumerate(y_vals):
        t = (y - y_vals[0]) / (y_vals[-1] - y_vals[0])  # 0=wrist, 1=knuckles
        # Half-width flares from wrist (0.028) to metacarpal head (0.0425)
        half_w = 0.0275 + 0.0155 * (t ** 0.78)
        if t > 0.88:
            half_w *= 0.96
        # Thickness tapers from sturdy heel of palm to slim knuckles
        half_h = 0.0178 - 0.0048 * t
        if t > 0.88:
            half_h *= 0.88
        # Radial side (thumb) slightly shifted forward at MCP edge
        center_x = 0.0005 * sign * (1.0 - t)
        center_z = 0.0020 * math.sin(t * math.pi)

        ring: List[bmesh.types.BMVert] = []
        for s in range(sides):
            ang = 2.0 * math.pi * s / sides
            ca = math.cos(ang)  # -1 = left (-X), +1 = right (+X)
            sa = math.sin(ang)  # +1 = dorsum (+Z), -1 = palm (-Z)
            radial = -ca * sign  # +1 on thumb side, -1 on pinky side

            # Superellipse rounded rectangular palm cross-section
            sx = math.copysign(abs(ca) ** 0.78, ca)
            sz = math.copysign(abs(sa) ** 0.82, sa)
            x = center_x + sx * half_w
            z = center_z + sz * half_h

            # Subtle dorsal arch curve (higher near middle/index)
            if sa > 0.0:
                arch = 0.0038 * (1.0 - (ca * 0.85) ** 2) * sa * math.sin(t * math.pi * 0.92 + 0.15)
                # 4 delicate dorsal extensor tendon ridges running to knuckles
                tendon = 0.0
                for tc in (-0.62, -0.18, 0.22, 0.62):
                    dist = abs(ca * sign - tc)
                    tendon += math.exp(-((dist / 0.09) ** 2))
                z += arch + 0.0014 * tendon * sa * (0.35 + 0.65 * math.sin(t * math.pi))
                # Knuckle prominence near t = 0.90
                knuckle_wave = math.exp(-((t - 0.89) / 0.11) ** 2)
                z += 0.0022 * knuckle_wave * sa * max(0.0, tendon)
            else:
                # Palmar concavity in center + muscular thenar/hypothenar pads near wrist/heel
                palm_cup = -0.0026 * (1.0 - ca * ca) * (-sa) * math.sin(t * math.pi)
                thenar = 0.0072 * math.exp(-((t - 0.30) / 0.26) ** 2) * math.exp(-((radial - 0.62) / 0.38) ** 2) * (-sa)
                hypothenar = 0.0044 * math.exp(-((t - 0.32) / 0.28) ** 2) * math.exp(-((radial + 0.72) / 0.32) ** 2) * (-sa)
                distal_pad = 0.0022 * math.exp(-((t - 0.82) / 0.13) ** 2) * (-sa)
                z -= (-palm_cup + thenar + hypothenar + distal_pad)

            # Slight radial contour taper for pinky corner near MCP
            if radial < -0.35 and t > 0.65:
                y_shift = -0.0075 * ((-radial - 0.35) / 0.65) * ((t - 0.65) / 0.35)
            else:
                y_shift = 0.0
            ring.append(bm.verts.new(Vector((x, y + y_shift, z))))
        rings.append(ring)
        vs.append(t)

    _add_lofted_rings(bm, rings, vs, mat_index=0, cap_start=True, cap_end=True, uv_layer=uv)

    # Subtle knuckle socket rings & palm sensory emblem pad (mat_index = 1 joint pad, 2 cyan glint)
    knuckle_xs = [
        (-0.0315 * sign, 0.0345, 0.0018, 0.0095),
        (-0.0102 * sign, 0.0378, 0.0042, 0.0100),
        (0.0115 * sign, 0.0348, 0.0020, 0.0094),
        (0.0315 * sign, 0.0282, -0.0022, 0.0080),
    ]
    for kx, ky, kz, kr in knuckle_xs:
        add_ellipsoid(bm, Vector((kx, ky, kz)), Vector((kr * 1.06, kr * 0.88, kr * 0.88)), segments=8, rings=4, mat_index=1, uv_layer=uv)

    # Subtle recessed palmar tracking pad (matches clinical grip zone)
    add_ellipsoid(bm, Vector((-0.002 * sign, 0.001, -0.0128)), Vector((0.0185, 0.0180, 0.0026)), segments=10, rings=3, mat_index=1, uv_layer=uv)
    # Thin glowing dorsal bridge bar across mid-hand (minimal high-tech lab signature)
    add_ellipsoid(bm, Vector((0.0, -0.024, 0.0156)), Vector((0.0215, 0.0024, 0.0018)), segments=8, rings=3, mat_index=2, uv_layer=uv)

    obj = finalize_mesh(bm, name, col, smooth=True)
    _assign_materials(obj, [mats["body"], mats["joint"], mats["glow"]])
    return obj


def _build_phalanx_mesh(
    name: str,
    col: bpy.types.Collection,
    mats: Dict[str, bpy.types.Material],
    length: float,
    r_base_x: float,
    r_base_z: float,
    r_tip_x: float,
    r_tip_z: float,
    include_joint_ball: bool = True,
    is_distal: bool = False,
    nail_width_scale: float = 0.78,
) -> bpy.types.Object:
    """Build a sculpted anatomical finger segment extending along +Y from origin (0,0,0)."""
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    sides = 10

    if include_joint_ball:
        add_ellipsoid(
            bm,
            Vector((0.0, 0.0, 0.0)),
            Vector((r_base_x * 0.96, r_base_x * 0.90, r_base_z * 0.95)),
            segments=8,
            rings=4,
            mat_index=1,  # MAT_Hand_JointPad
            uv_layer=uv,
        )

    steps = 4 if not is_distal else 5
    rings: List[List[bmesh.types.BMVert]] = []
    vs: List[float] = []
    for i in range(steps):
        t = i / (steps - 1)
        if is_distal:
            # Smooth rounded fingertip dome
            y = length * (0.04 + 0.96 * t)
            if t < 0.65:
                k = t / 0.65
                rx = r_base_x * (1.0 - k) + r_tip_x * k
                rz = r_base_z * (1.0 - k) + r_tip_z * k
                pad_bulge = 0.0012 * math.sin(k * math.pi)
            else:
                k = (t - 0.65) / 0.35
                dome = math.sqrt(max(0.04, 1.0 - k * k * 0.92))
                rx = r_tip_x * dome
                rz = r_tip_z * dome
                pad_bulge = 0.0
        else:
            y = length * (0.04 + 0.92 * t)
            # Slight anatomical waist mid-phalanx
            waist = 1.0 - 0.075 * math.sin(t * math.pi)
            rx = (r_base_x * (1.0 - t) + r_tip_x * t) * waist
            rz = (r_base_z * (1.0 - t) + r_tip_z * t) * waist
            pad_bulge = 0.0009 * math.sin(t * math.pi)

        ring: List[bmesh.types.BMVert] = []
        for s in range(sides):
            ang = 2.0 * math.pi * s / sides
            ca = math.cos(ang)
            sa = math.sin(ang)
            # Slightly flattened dorsal back, fuller fleshy volar pad underneath
            z_mod = rz * (0.92 if sa > 0 else 1.08) + (pad_bulge * (-sa) if sa < 0 else 0.0)
            ring.append(bm.verts.new(Vector((ca * rx, y, sa * z_mod))))
        rings.append(ring)
        vs.append(t)

    _add_lofted_rings(bm, rings, vs, mat_index=0, cap_start=True, cap_end=True, uv_layer=uv)

    if is_distal:
        # Subtle glossy dorsal fingernail plate (seated flush on dorsum)
        nail_len = length * 0.42
        nail_y = length * 0.64
        nail_rx = r_tip_x * nail_width_scale
        nail_rz = r_tip_z * 0.16
        nail_z = r_tip_z * 0.72
        add_ellipsoid(
            bm,
            Vector((0.0, nail_y, nail_z)),
            Vector((nail_rx, nail_len * 0.54, nail_rz)),
            segments=8,
            rings=3,
            mat_index=2,  # MAT_Hand_Nail
            uv_layer=uv,
        )
        # Flush fingertip tactile pad seated smoothly beneath the dome
        add_ellipsoid(
            bm,
            Vector((0.0, length * 0.62, -r_tip_z * 0.74)),
            Vector((r_tip_x * 0.74, length * 0.25, r_tip_z * 0.13)),
            segments=8,
            rings=3,
            mat_index=1,  # MAT_Hand_JointPad
            uv_layer=uv,
        )

    obj = finalize_mesh(bm, name, col, smooth=True)
    if is_distal:
        _assign_materials(obj, [mats["body"], mats["joint"], mats["nail"]])
    else:
        _assign_materials(obj, [mats["body"], mats["joint"]])
    return obj


def _build_hand_rig(
    side_label: str,
    sign: float,
    mats: Dict[str, bpy.types.Material],
) -> Tuple[bpy.types.Object, bpy.types.Collection, List[bpy.types.Object]]:
    """Construct complete anatomical left or right hand hierarchy under HandRoot."""
    col = ensure_collection(f"Hand_{side_label}")
    all_objs: List[bpy.types.Object] = []

    root = _make_empty("HandRoot", col, None, (0.0, 0.0, 0.0))
    all_objs.append(root)

    cuff = _build_wrist_cuff("WristCuff", col, mats, sign)
    cuff.parent = root
    all_objs.append(cuff)

    palm = _build_palm("Palm", col, mats, sign)
    palm.parent = root
    all_objs.append(palm)

    # 4 Fingers: (prefix, mcp_pos_rhs, yaw_z_deg, pitch_x_deg, lengths, radii_x, radii_z)
    # Note: yaw_z rotates around +Z (up) to splay fingers slightly radially/ulnarly.
    finger_specs = [
        ("Index",  (-0.0315, 0.0345,  0.0018),  4.2, -2.0, (0.041, 0.025, 0.021), (0.0094, 0.0086, 0.0078, 0.0068), (0.0090, 0.0081, 0.0072, 0.0060)),
        ("Middle", (-0.0102, 0.0378,  0.0042),  0.4, -1.5, (0.045, 0.028, 0.022), (0.0098, 0.0090, 0.0081, 0.0071), (0.0094, 0.0085, 0.0075, 0.0062)),
        ("Ring",   ( 0.0115, 0.0348,  0.0020), -3.2, -2.5, (0.042, 0.026, 0.021), (0.0092, 0.0084, 0.0076, 0.0066), (0.0089, 0.0080, 0.0070, 0.0058)),
        ("Pinky",  ( 0.0315, 0.0282, -0.0022), -7.4, -4.0, (0.033, 0.020, 0.018), (0.0078, 0.0071, 0.0065, 0.0057), (0.0076, 0.0068, 0.0060, 0.0050)),
    ]

    for fname, (mx, my, mz), yaw_deg, pitch_deg, (l1, l2, l3), (rx0, rx1, rx2, rx3), (rz0, rz1, rz2, rz3) in finger_specs:
        mcp = _make_empty(
            f"{fname}_MCP",
            col,
            root,
            (mx * sign, my, mz),
            (math.radians(pitch_deg), 0.0, math.radians(yaw_deg * sign)),
        )
        all_objs.append(mcp)
        seg1 = _build_phalanx_mesh(f"{fname}_Prox", col, mats, l1, rx0, rz0, rx1, rz1, include_joint_ball=True, is_distal=False)
        seg1.parent = mcp
        all_objs.append(seg1)

        pip = _make_empty(f"{fname}_PIP", col, mcp, (0.0, l1, 0.0), (math.radians(-4.0), 0.0, 0.0))
        all_objs.append(pip)
        seg2 = _build_phalanx_mesh(f"{fname}_Mid", col, mats, l2, rx1, rz1, rx2, rz2, include_joint_ball=True, is_distal=False)
        seg2.parent = pip
        all_objs.append(seg2)

        dip = _make_empty(f"{fname}_DIP", col, pip, (0.0, l2, 0.0), (math.radians(-3.0), 0.0, 0.0))
        all_objs.append(dip)
        seg3 = _build_phalanx_mesh(f"{fname}_Dist", col, mats, l3, rx2, rz2, rx3, rz3, include_joint_ball=True, is_distal=True)
        seg3.parent = dip
        all_objs.append(seg3)

    # Thumb: anatomically rotated out radially and slightly rolled so flexion opposes the palm!
    # Right hand (sign=+1): radial side is -X, so yaw around +Z is +44 deg, roll around +Y is -52 deg
    # (negative roll drops the thumb's -Z palmar face inward toward +X center of palm!).
    thumb_cmc = _make_empty(
        "Thumb_CMC",
        col,
        root,
        (-0.029 * sign, -0.026, -0.008),
        (math.radians(-14.0), math.radians(-52.0 * sign), math.radians(40.0 * sign)),
    )
    all_objs.append(thumb_cmc)
    t_meta = _build_phalanx_mesh("Thumb_Meta", col, mats, 0.041, 0.0138, 0.0126, 0.0114, 0.0108, include_joint_ball=True, is_distal=False)
    t_meta.parent = thumb_cmc
    all_objs.append(t_meta)

    thumb_mcp = _make_empty("Thumb_MCP", col, thumb_cmc, (0.0, 0.041, 0.0), (math.radians(-8.0), 0.0, math.radians(-8.0 * sign)))
    all_objs.append(thumb_mcp)
    t_prox = _build_phalanx_mesh("Thumb_Prox", col, mats, 0.031, 0.0112, 0.0104, 0.0098, 0.0089, include_joint_ball=True, is_distal=False)
    t_prox.parent = thumb_mcp
    all_objs.append(t_prox)

    thumb_ip = _make_empty("Thumb_IP", col, thumb_mcp, (0.0, 0.031, 0.0), (math.radians(-6.0), 0.0, 0.0))
    all_objs.append(thumb_ip)
    t_dist = _build_phalanx_mesh("Thumb_Dist", col, mats, 0.025, 0.0096, 0.0087, 0.0082, 0.0072, include_joint_ball=True, is_distal=True, nail_width_scale=0.84)
    t_dist.parent = thumb_ip
    all_objs.append(t_dist)

    return root, col, all_objs


def _render_hands_preview(out_png: Path, right_root: bpy.types.Object, left_root: bpy.types.Object) -> None:
    """Render Cycles studio preview showing both hands side-by-side (left open, right slight grip)."""
    scene = bpy.context.scene
    try:
        scene.render.engine = "CYCLES"
    except TypeError:
        pass
    scene.cycles.device = "CPU"
    scene.cycles.samples = 36
    scene.cycles.use_adaptive_sampling = True
    try:
        scene.cycles.use_denoising = True
    except Exception:
        pass
    scene.render.resolution_x = 1280
    scene.render.resolution_y = 720
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    vt_items = [i.identifier for i in scene.view_settings.bl_rna.properties["view_transform"].enum_items]
    scene.view_settings.view_transform = "AgX" if "AgX" in vt_items else "Filmic"
    scene.view_settings.exposure = 0.35

    if scene.world is None:
        scene.world = bpy.data.worlds.new("HandStudioWorld")
    bg = next((n for n in scene.world.node_tree.nodes if n.type == "BACKGROUND"), None)
    if bg is not None:
        bg.inputs["Color"].default_value = (0.04, 0.055, 0.082, 1.0)
        bg.inputs["Strength"].default_value = 0.85

    # Pose right hand curled slightly for preview (restored before export!)
    saved_rots: List[Tuple[bpy.types.Object, Euler]] = []
    for obj in list(bpy.data.objects):
        if obj.type == "EMPTY" and not obj.name.endswith("HandRoot"):
            if any(k in obj.name for k in ("Index_", "Middle_", "Ring_", "Pinky_", "Thumb_")):
                # Only pose right hand children (under right_root)
                cur = obj.parent
                while cur is not None:
                    if cur == right_root:
                        saved_rots.append((obj, obj.rotation_euler.copy()))
                        obj.rotation_euler.x -= math.radians(48.0 if "Thumb" not in obj.name else 28.0)
                        break
                    cur = cur.parent

    # Temporarily spread left (open dorsal-3/4) & right (curled palm-3/4) for thorough inspection
    left_root.location = (-0.115, 0.0, 0.0)
    left_root.rotation_euler = Euler((math.radians(6.0), math.radians(24.0), math.radians(-18.0)), "XYZ")
    right_root.location = (0.115, 0.0, 0.0)
    right_root.rotation_euler = Euler((math.radians(10.0), math.radians(148.0), math.radians(20.0)), "XYZ")
    bpy.context.view_layer.update()

    tgt = Vector((0.0, 0.02, 0.0))

    def add_area(name: str, loc: Tuple[float, float, float], energy: float, size: float, color):
        ldata = bpy.data.lights.new(name=name, type="AREA")
        ldata.energy = energy
        ldata.size = size
        ldata.color = color
        lobj = bpy.data.objects.new(name, ldata)
        scene.collection.objects.link(lobj)
        lobj.location = loc
        lobj.rotation_euler = (tgt - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
        return lobj

    lights = [
        add_area("Key", (0.28, -0.34, 0.34), 12.0, 0.45, (1.0, 0.96, 0.92)),
        add_area("Fill", (-0.36, -0.22, 0.22), 6.0, 0.55, (0.76, 0.89, 1.0)),
        add_area("Rim", (0.0, 0.42, 0.30), 10.0, 0.50, (0.62, 0.90, 1.0)),
        add_area("Bounce", (0.0, -0.10, -0.32), 2.8, 0.55, (0.45, 0.65, 0.90)),
    ]

    cdata = bpy.data.cameras.new("HandsCam")
    cdata.lens = 50.0
    cobj = bpy.data.objects.new("HandsCam", cdata)
    scene.collection.objects.link(cobj)
    cobj.location = (0.0, -0.45, 0.37)
    cobj.rotation_euler = (Vector((0.0, 0.00, 0.0)) - cobj.location).to_track_quat("-Z", "Y").to_euler()
    scene.camera = cobj
    scene.render.filepath = str(out_png)
    bpy.ops.render.render(write_still=True)

    # Restore exact export poses and remove temp studio lights/cam
    for obj, euler in saved_rots:
        obj.rotation_euler = euler
    left_root.location = (0.0, 0.0, 0.0)
    left_root.rotation_euler = (0.0, 0.0, 0.0)
    right_root.location = (0.0, 0.0, 0.0)
    right_root.rotation_euler = (0.0, 0.0, 0.0)
    for lobj in lights:
        bpy.data.objects.remove(lobj, do_unlink=True)
    bpy.data.objects.remove(cobj, do_unlink=True)
    bpy.context.view_layer.update()


def _audit_hand(objs: Sequence[bpy.types.Object], glb_path: Path, asset_name: str) -> Dict:
    per_mesh: Dict[str, Dict] = {}
    total_tris = 0
    mats_used = set()
    bmin = [1e9, 1e9, 1e9]
    bmax = [-1e9, -1e9, -1e9]

    bpy.context.view_layer.update()
    for o in objs:
        if o.type != "MESH":
            continue
        tris = count_object_tris(o)
        total_tris += tris
        omats = sorted({m.name for m in o.data.materials if m is not None})
        mats_used.update(omats)
        per_mesh[o.name] = {"tris": tris, "materials": omats}
        for corner in o.bound_box:
            wc = o.matrix_world @ Vector(corner)
            for i in range(3):
                bmin[i] = min(bmin[i], wc[i])
                bmax[i] = max(bmax[i], wc[i])

    issues: List[str] = []
    if total_tris > HAND_TRI_BUDGET:
        issues.append(f"Total tris {total_tris} exceeds budget {HAND_TRI_BUDGET}")
    if not glb_path.exists():
        issues.append(f"Missing GLB {glb_path}")
    return {
        "asset": asset_name,
        "glb": str(glb_path.relative_to(SCRIPT_DIR.parents[1])),
        "glb_bytes": glb_path.stat().st_size if glb_path.exists() else 0,
        "tri_budget": HAND_TRI_BUDGET,
        "total_tris": total_tris,
        "mesh_count": len(per_mesh),
        "material_count": len(mats_used),
        "materials": sorted(mats_used),
        "world_bounds_blender_z_up": {
            "min": [round(x, 4) for x in bmin],
            "max": [round(x, 4) for x in bmax],
            "size": [round(bmax[i] - bmin[i], 4) for i in range(3)],
        },
        "vrihi_uv_check": {},
        "per_mesh": per_mesh,
        "issues": issues,
        "passed": len(issues) == 0,
        "version": "v1.1.0",
    }


def _update_qa_report(new_entries: Sequence[Dict], new_shots: Sequence[str]) -> None:
    report_path = SCRIPT_DIR / "qa_report.json"
    if report_path.exists():
        data = json.loads(report_path.read_text(encoding="utf-8"))
    else:
        data = {"blender_version": bpy.app.version_string.split()[0], "all_passed": True, "screenshots": [], "assets": []}
    names = {e["asset"] for e in new_entries}
    data["assets"] = [a for a in data.get("assets", []) if a.get("asset") not in names] + list(new_entries)
    shots = list(data.get("screenshots", []))
    for s in new_shots:
        if s not in shots:
            shots.append(s)
    data["screenshots"] = shots
    data["all_passed"] = all(bool(a.get("passed", False)) for a in data["assets"])
    report_path.write_text(json.dumps(data, indent=2) + "\n", encoding="utf-8")


def _rename_strip_prefix(objs: Sequence[bpy.types.Object], prefix: str) -> None:
    for o in objs:
        if o.name.startswith(prefix):
            o.name = o.name[len(prefix):]


def _rename_add_prefix(objs: Sequence[bpy.types.Object], prefix: str) -> None:
    for o in objs:
        if not o.name.startswith(prefix):
            o.name = f"{prefix}{o.name}"
        if o.type == "MESH" and o.data is not None and not o.data.name.startswith(prefix):
            o.data.name = f"{prefix}{o.data.name}"


def main() -> None:
    _clear_scene_safe()
    mats = _build_hand_materials()

    # Build & export LEFT hand with exact un-suffixed node names (HandRoot, Index_MCP, ...)
    left_root, _left_col, left_objs = _build_hand_rig("Left", -1.0, mats)
    bpy.context.view_layer.update()
    left_glb = export_glb("vr_hand_left.glb", left_objs)
    left_audit = _audit_hand(left_objs, left_glb, "vr_hand_left")
    _rename_add_prefix(left_objs, "L_")

    # Build & export RIGHT hand with exact un-suffixed node names (HandRoot, Index_MCP, ...)
    right_root, _right_col, right_objs = _build_hand_rig("Right", 1.0, mats)
    bpy.context.view_layer.update()
    right_glb = export_glb("vr_hand_right.glb", right_objs)
    right_audit = _audit_hand(right_objs, right_glb, "vr_hand_right")
    _rename_add_prefix(right_objs, "R_")

    # Render Cycles inspection preview (left open dorsal-3/4, right curled palm-3/4)
    preview_path = PREVIEW_DIR / "TASK-14-blender_hands.png"
    _render_hands_preview(preview_path, right_root, left_root)

    # Spread hands slightly inside saved .blend for clean inspection
    left_root.location = (-0.12, 0.0, 0.0)
    right_root.location = (0.12, 0.0, 0.0)
    save_blend("vr_hands.blend")

    _update_qa_report(
        [left_audit, right_audit],
        [".agent/screenshots/TASK-14-blender_hands.png"],
    )

    print(
        f"[TASK-14] Built VR hands: "
        f"left={left_audit['total_tris']} tris ({left_audit['glb_bytes']} B, pass={left_audit['passed']}), "
        f"right={right_audit['total_tris']} tris ({right_audit['glb_bytes']} B, pass={right_audit['passed']})"
    )
    if left_audit["issues"] or right_audit["issues"]:
        print("[TASK-14] ISSUES:", left_audit["issues"], right_audit["issues"])
        raise SystemExit(1)


if __name__ == "__main__":
    main()
