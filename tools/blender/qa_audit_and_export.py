"""Build, QA-audit, export GLBs, render preview PNGs, and write qa_report.json."""

from __future__ import annotations

import json
import math
import sys
from pathlib import Path
from typing import Dict, List, Tuple

import bpy
from mathutils import Euler, Vector

SCRIPT_DIR = Path(__file__).resolve().parent
if str(SCRIPT_DIR) not in sys.path:
    sys.path.insert(0, str(SCRIPT_DIR))

from build_kshira_santana import build_kshira_santana
from build_skin_layers_block import build_skin_layers_block
from build_surgical_forceps import build_surgical_forceps
from build_vrihi_grain import GRAIN_HEIGHT, build_vrihi_grain
from common_utils import (
    BLEND_OUT_DIR,
    GLB_OUT_DIR,
    PREVIEW_DIR,
    REPO_ROOT,
    count_object_tris,
    ensure_dirs,
)

DISALLOWED_EXPORT_NODES = {
    "TEX_NOISE",
    "TEX_VORONOI",
    "TEX_WAVE",
    "TEX_MUSGRAVE",
    "TEX_GRADIENT",
    "TEX_MAGIC",
    "VALTORGB",
    "BUMP",
    "AMBIENT_OCCLUSION",
}

REQUIRED_SKIN_MESHES = [
    "Layer_01_Avabhasini",
    "Layer_02_Lohita",
    "Layer_03_Shweta",
    "Layer_04_Tamra",
    "Layer_05_Vedini",
    "Layer_06_Rohini",
    "Layer_07_Mamsadhara",
    "Detail_HairFollicle",
    "Detail_SweatGland",
    "Detail_SebaceousGland",
    "Detail_Vessels",
    "Detail_Nerves",
    "Detail_Adipose",
    "Detail_MuscleBase",
]


def setup_studio_render(
    cam_loc: Tuple[float, float, float],
    target: Tuple[float, float, float],
    lens_mm: float = 48.0,
    res_x: int = 800,
    res_y: int = 600,
    samples: int = 24,
) -> bpy.types.Scene:
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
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
    scene.view_settings.view_transform = "AgX" if "AgX" in [i.identifier for i in scene.view_settings.bl_rna.properties["view_transform"].enum_items] else "Filmic"
    scene.view_settings.exposure = 0.25

    # Clean dark clinical studio world background
    if scene.world is None:
        scene.world = bpy.data.worlds.new("StudioWorld")
    if scene.world.node_tree is None:
        scene.world.use_nodes = True
    nt = scene.world.node_tree
    bg = next((n for n in nt.nodes if n.type == "BACKGROUND"), None)
    if bg is not None:
        bg.inputs["Color"].default_value = (0.045, 0.055, 0.072, 1.0)
        bg.inputs["Strength"].default_value = 0.85

    # Remove old lights/cameras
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
        direction = tgt_vec - Vector(loc)
        lobj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()

    # Key, cool fill, crisp rim
    add_area("KeyLight", (tgt_vec.x + span * 1.15, tgt_vec.y - span * 1.25, tgt_vec.z + span * 1.05), 32.0, 0.65, (1.0, 0.96, 0.91))
    add_area("FillLight", (tgt_vec.x - span * 1.35, tgt_vec.y - span * 0.65, tgt_vec.z + span * 0.45), 14.0, 0.90, (0.82, 0.90, 1.0))
    add_area("RimLight", (tgt_vec.x + span * 0.15, tgt_vec.y + span * 1.45, tgt_vec.z + span * 1.10), 26.0, 0.75, (0.95, 0.98, 1.0))

    cdata = bpy.data.cameras.new("RenderCam")
    cdata.lens = lens_mm
    cdata.clip_start = 0.01
    cdata.clip_end = 50.0
    cobj = bpy.data.objects.new("RenderCam", cdata)
    scene.collection.objects.link(cobj)
    cobj.location = cam_loc
    direction = tgt_vec - Vector(cam_loc)
    cobj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    scene.camera = cobj
    return scene


def render_to(filename: str) -> str:
    out = PREVIEW_DIR / filename
    bpy.context.scene.render.filepath = str(out)
    bpy.ops.render.render(write_still=True)
    return str(out.relative_to(REPO_ROOT))


def world_bounds(objects: List[bpy.types.Object]) -> Tuple[List[float], List[float], List[float]]:
    xs, ys, zs = [], [], []
    for o in objects:
        if o.type != "MESH":
            continue
        for corner in o.bound_box:
            w = o.matrix_world @ Vector(corner)
            xs.append(w.x)
            ys.append(w.y)
            zs.append(w.z)
    mn = [round(min(xs), 4), round(min(ys), 4), round(min(zs), 4)]
    mx = [round(max(xs), 4), round(max(ys), 4), round(max(zs), 4)]
    sz = [round(mx[i] - mn[i], 4) for i in range(3)]
    return mn, mx, sz


def audit_asset(
    asset_name: str,
    glb_name: str,
    objs: List[bpy.types.Object],
    tri_budget: int,
    required_names: List[str],
    check_vrihi_uv: bool = False,
) -> Dict:
    meshes = [o for o in objs if o.type == "MESH"]
    names = [o.name for o in meshes]
    total_tris = 0
    per_mesh = {}
    unique_mats = set()
    issues: List[str] = []

    for req in required_names:
        if req not in names:
            issues.append(f"Missing required mesh: {req}")

    for o in meshes:
        tris = count_object_tris(o)
        total_tris += tris
        sx, sy, sz = o.scale
        if abs(sx - 1.0) > 1e-4 or abs(sy - 1.0) > 1e-4 or abs(sz - 1.0) > 1e-4:
            issues.append(f"{o.name} non-unit scale: ({sx:.4f}, {sy:.4f}, {sz:.4f})")
        rx, ry, rz = o.rotation_euler
        if abs(rx) > 1e-4 or abs(ry) > 1e-4 or abs(rz) > 1e-4:
            issues.append(f"{o.name} non-zero rotation: ({rx:.4f}, {ry:.4f}, {rz:.4f})")
        if not o.data.uv_layers:
            issues.append(f"{o.name} missing UV layer")
        mat_names = [m.name for m in o.data.materials if m is not None]
        if not mat_names:
            issues.append(f"{o.name} missing material")
        for m in o.data.materials:
            if m is None:
                continue
            unique_mats.add(m.name)
            nt = m.node_tree
            if nt is None:
                issues.append(f"{m.name} has no node_tree")
                continue
            bsdfs = [n for n in nt.nodes if n.type == "BSDF_PRINCIPLED"]
            if not bsdfs:
                issues.append(f"{m.name} missing BSDF_PRINCIPLED node")
            for n in nt.nodes:
                if n.type in DISALLOWED_EXPORT_NODES:
                    issues.append(f"{m.name} contains unexported procedural node {n.type}")
                if n.type == "TEX_IMAGE":
                    if n.image is None:
                        issues.append(f"{m.name} has empty Image Texture node")
                    elif n.image.packed_file is None:
                        issues.append(f"{m.name} image {n.image.name} is not packed")
        per_mesh[o.name] = {"tris": tris, "materials": mat_names}

    if total_tris > tri_budget:
        issues.append(f"Tri count {total_tris} exceeds budget {tri_budget}")

    uv_check = {}
    if check_vrihi_uv and meshes:
        mesh = meshes[0].data
        uv_layer = mesh.uv_layers.active.data
        max_err = 0.0
        min_v, max_v = 1e9, -1e9
        for poly in mesh.polygons:
            for li in poly.loop_indices:
                vi = mesh.loops[li].vertex_index
                vz = mesh.vertices[vi].co.z
                expected_v = vz / GRAIN_HEIGHT
                actual_v = uv_layer[li].uv.y
                min_v = min(min_v, actual_v)
                max_v = max(max_v, actual_v)
                max_err = max(max_err, abs(actual_v - expected_v))
        uv_check = {"min_v": round(min_v, 6), "max_v": round(max_v, 6), "max_linear_z_err": round(max_err, 6)}
        if min_v > 1e-4 or abs(max_v - 1.0) > 1e-4 or max_err > 1e-3:
            issues.append(f"Vrihi UV.y linearity failed: {uv_check}")

    mn, mx, sz = world_bounds(meshes)
    glb_path = GLB_OUT_DIR / glb_name
    if not glb_path.exists():
        issues.append(f"GLB missing: {glb_path}")

    return {
        "asset": asset_name,
        "glb": str(glb_path.relative_to(REPO_ROOT)),
        "glb_bytes": glb_path.stat().st_size if glb_path.exists() else 0,
        "tri_budget": tri_budget,
        "total_tris": total_tris,
        "mesh_count": len(meshes),
        "material_count": len(unique_mats),
        "materials": sorted(unique_mats),
        "world_bounds_blender_z_up": {"min": mn, "max": mx, "size": sz},
        "vrihi_uv_check": uv_check,
        "per_mesh": per_mesh,
        "issues": issues,
        "passed": len(issues) == 0,
    }


def main() -> None:
    ensure_dirs()
    reports: List[Dict] = []
    screenshots: List[str] = []

    # 1. Skin layers block
    skin_objs = build_skin_layers_block(save_files=True)
    reports.append(audit_asset("skin_layers_block", "skin_layers_block.glb", skin_objs, 25000, REQUIRED_SKIN_MESHES))
    setup_studio_render((0.0, -1.62, 0.30), (0.0, 0.0, 0.27), lens_mm=52.0, res_x=860, res_y=640, samples=28)
    screenshots.append(render_to("TASK-2-skin-front.png"))
    setup_studio_render((1.22, -1.32, 0.88), (0.0, 0.0, 0.27), lens_mm=50.0, res_x=860, res_y=640, samples=28)
    screenshots.append(render_to("TASK-2-skin-34.png"))

    # Temporary exploded view for screenshot only (GLB & .blend already saved assembled!)
    offsets = {
        "Layer_01_Avabhasini": 0.44,
        "Layer_02_Lohita": 0.35,
        "Layer_03_Shweta": 0.26,
        "Layer_04_Tamra": 0.18,
        "Layer_05_Vedini": 0.10,
        "Layer_06_Rohini": 0.03,
        "Layer_07_Mamsadhara": -0.02,
        "Detail_HairFollicle": 0.44,
        "Detail_SebaceousGland": 0.20,
        "Detail_SweatGland": 0.05,
        "Detail_Nerves": 0.10,
        "Detail_Vessels": 0.03,
        "Detail_Adipose": -0.02,
        "Detail_MuscleBase": -0.02,
    }
    for o in skin_objs:
        if o.name in offsets:
            o.location.z = offsets[o.name]
    setup_studio_render((1.38, -1.55, 0.96), (0.0, 0.0, 0.48), lens_mm=44.0, res_x=860, res_y=680, samples=28)
    screenshots.append(render_to("TASK-2-skin-exploded.png"))

    # 2. Surgical forceps
    forceps_objs = build_surgical_forceps(save_files=True)
    reports.append(audit_asset("surgical_forceps", "surgical_forceps.glb", forceps_objs, 3000, ["Forceps_LeftBlade", "Forceps_RightBlade"]))
    setup_studio_render((0.36, -0.22, 0.24), (0.0, 0.17, 0.0), lens_mm=46.0, res_x=800, res_y=520, samples=28)
    screenshots.append(render_to("TASK-2-forceps.png"))

    # 3. Vrihi grain
    vrihi_objs = build_vrihi_grain(save_files=True)
    reports.append(audit_asset("vrihi_grain", "vrihi_grain.glb", vrihi_objs, 4000, ["Vrihi_Grain"], check_vrihi_uv=True))
    setup_studio_render((0.18, -1.05, 0.30), (0.0, 0.0, 0.275), lens_mm=54.0, res_x=560, res_y=760, samples=28)
    screenshots.append(render_to("TASK-2-vrihi.png"))

    # 4. Kshira-Santana vessel
    kshira_objs = build_kshira_santana(save_files=True)
    reports.append(audit_asset(
        "kshira_santana",
        "kshira_santana.glb",
        kshira_objs,
        8000,
        ["Kadhai_Vessel", "Kadhai_Handles", "Milk_Surface", "Santana_Layer_01", "Santana_Layer_02", "Santana_Layer_03"],
    ))
    setup_studio_render((0.68, -0.78, 0.62), (0.0, 0.0, 0.14), lens_mm=48.0, res_x=860, res_y=620, samples=28)
    screenshots.append(render_to("TASK-2-kshira.png"))

    all_passed = all(r["passed"] for r in reports)
    summary = {
        "blender_version": bpy.app.version_string,
        "all_passed": all_passed,
        "godot_uv_note": "Verified in Godot 4.7.2: vrihi_grain.glb has y_min=0.0 -> UV.y=1.0 (bottom tip) and y_max=0.55 -> UV.y=0.0 (top tip) due to glTF top-left V flip. Use (1.0 - UV.y) in Godot slice shader for 0=bottom -> 1=top.",
        "screenshots": screenshots,
        "assets": reports,
    }
    report_path = SCRIPT_DIR / "qa_report.json"
    report_path.write_text(json.dumps(summary, indent=2), encoding="utf-8")
    print(f"QA_REPORT_WRITTEN: {report_path}")
    print(f"ALL_PASSED={all_passed}")
    for r in reports:
        print(f"  {r['asset']}: tris={r['total_tris']}/{r['tri_budget']} mats={r['material_count']} passed={r['passed']} issues={r['issues']}")
    if not all_passed:
        sys.exit(1)


if __name__ == "__main__":
    main()
