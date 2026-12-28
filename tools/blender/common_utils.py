"""Shared headless Blender 5.3.1 utilities for Twacha-Shareera hero assets."""

from __future__ import annotations

import math
import os
from pathlib import Path
from typing import Iterable, List, Optional, Sequence, Tuple

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector
from PIL import Image

REPO_ROOT = Path(__file__).resolve().parents[2]
TEX_CACHE_DIR = REPO_ROOT / "tools" / "blender_src" / "textures"
BLEND_OUT_DIR = REPO_ROOT / "tools" / "blender_src"
GLB_OUT_DIR = REPO_ROOT / "assests" / "models" / "generated"
PREVIEW_DIR = REPO_ROOT / ".agent" / "screenshots"


def ensure_dirs() -> None:
    for d in (TEX_CACHE_DIR, BLEND_OUT_DIR, GLB_OUT_DIR, PREVIEW_DIR):
        d.mkdir(parents=True, exist_ok=True)


def reset_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    ensure_dirs()


def ensure_collection(name: str, parent: Optional[bpy.types.Collection] = None) -> bpy.types.Collection:
    if name in bpy.data.collections:
        return bpy.data.collections[name]
    col = bpy.data.collections.new(name)
    target = parent if parent is not None else bpy.context.scene.collection
    target.children.link(col)
    return col


def link_to_collection(obj: bpy.types.Object, col: bpy.types.Collection) -> None:
    for existing in list(obj.users_collection):
        existing.objects.unlink(obj)
    col.objects.link(obj)


def set_smooth(obj: bpy.types.Object, smooth: bool = True) -> None:
    if obj.type != "MESH" or obj.data is None:
        return
    mesh = obj.data
    vals = [smooth] * len(mesh.polygons)
    if vals:
        mesh.polygons.foreach_set("use_smooth", vals)
    mesh.update()


def finalize_mesh(
    bm: bmesh.types.BMesh,
    name: str,
    col: bpy.types.Collection,
    mat: Optional[bpy.types.Material] = None,
    smooth: bool = True,
    recalc_normals: bool = True,
) -> bpy.types.Object:
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-6)
    # Triangulate n-gon caps (>4 verts) so glTF tangent calculation succeeds with zero warnings
    ngons = [f for f in bm.faces if len(f.verts) > 4]
    if ngons:
        bmesh.ops.triangulate(bm, faces=ngons)
    if recalc_normals:
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    link_to_collection(obj, col)
    if mat is not None:
        obj.data.materials.append(mat)
    set_smooth(obj, smooth)
    obj.location = (0.0, 0.0, 0.0)
    obj.rotation_euler = (0.0, 0.0, 0.0)
    obj.scale = (1.0, 1.0, 1.0)
    return obj


# --- Procedural periodic numpy noise & PBR texture helpers ---

def periodic_value_noise(h: int, w: int, freq_y: int, freq_x: int, rng: np.random.Generator) -> np.ndarray:
    grid = rng.random((freq_y, freq_x), dtype=np.float32)
    y = (np.arange(h, dtype=np.float32) / h) * freq_y
    x = (np.arange(w, dtype=np.float32) / w) * freq_x
    yi = np.floor(y).astype(np.int32)
    xi = np.floor(x).astype(np.int32)
    yf = y - yi
    xf = x - xi
    # Smoothstep interpolation
    uy = yf * yf * (3.0 - 2.0 * yf)
    ux = xf * xf * (3.0 - 2.0 * xf)

    y0 = yi % freq_y
    y1 = (yi + 1) % freq_y
    x0 = xi % freq_x
    x1 = (xi + 1) % freq_x

    v00 = grid[np.ix_(y0, x0)]
    v10 = grid[np.ix_(y1, x0)]
    v01 = grid[np.ix_(y0, x1)]
    v11 = grid[np.ix_(y1, x1)]

    top = v00 * (1.0 - ux)[None, :] + v01 * ux[None, :]
    bot = v10 * (1.0 - ux)[None, :] + v11 * ux[None, :]
    return top * (1.0 - uy)[:, None] + bot * uy[:, None]


def fbm2d(
    h: int,
    w: int,
    base_fy: int = 4,
    base_fx: int = 4,
    octaves: int = 4,
    seed: int = 1,
    persistence: float = 0.52,
) -> np.ndarray:
    rng = np.random.default_rng(seed)
    acc = np.zeros((h, w), dtype=np.float32)
    amp = 1.0
    norm = 0.0
    fy, fx = base_fy, base_fx
    for _ in range(octaves):
        acc += periodic_value_noise(h, w, min(fy, h), min(fx, w), rng) * amp
        norm += amp
        amp *= persistence
        fy *= 2
        fx *= 2
    out = acc / max(norm, 1e-6)
    out = (out - out.min()) / max(float(out.max() - out.min()), 1e-6)
    return out


def voronoi_cells(h: int, w: int, count: int, seed: int = 7) -> np.ndarray:
    """Periodic cellular distance field (0 at cell center, 1 at ridges)."""
    rng = np.random.default_rng(seed)
    pts_y = rng.random(count).astype(np.float32)
    pts_x = rng.random(count).astype(np.float32)
    yy, xx = np.meshgrid(
        np.linspace(0.0, 1.0, h, endpoint=False, dtype=np.float32),
        np.linspace(0.0, 1.0, w, endpoint=False, dtype=np.float32),
        indexing="ij",
    )
    d1 = np.full((h, w), 10.0, dtype=np.float32)
    d2 = np.full((h, w), 10.0, dtype=np.float32)
    for py, px in zip(pts_y, pts_x):
        dy = np.abs(yy - py)
        dx = np.abs(xx - px)
        dy = np.minimum(dy, 1.0 - dy)
        dx = np.minimum(dx, 1.0 - dx)
        dist = np.sqrt(dy * dy + dx * dx)
        mask1 = dist < d1
        d2 = np.where(mask1, d1, np.minimum(d2, dist))
        d1 = np.where(mask1, dist, d1)
    edge = np.clip(d2 - d1, 0.0, 1.0)
    edge = (edge - edge.min()) / max(float(edge.max() - edge.min()), 1e-6)
    return edge


def height_to_normal(height: np.ndarray, strength: float = 2.0) -> np.ndarray:
    """OpenGL (+Y up) tangent-space normal map in [0, 1] RGB float32."""
    dx = (np.roll(height, -1, axis=1) - np.roll(height, 1, axis=1)) * 0.5 * strength
    dy = (np.roll(height, -1, axis=0) - np.roll(height, 1, axis=0)) * 0.5 * strength
    # Image row 0 is top; UV v=1 is top, so row increases downward (-Y in OpenGL UV space)
    nx = -dx
    ny = dy
    nz = np.ones_like(height)
    inv_len = 1.0 / np.sqrt(nx * nx + ny * ny + nz * nz + 1e-8)
    rgb = np.stack([nx * inv_len * 0.5 + 0.5, ny * inv_len * 0.5 + 0.5, nz * inv_len * 0.5 + 0.5], axis=-1)
    return np.clip(rgb, 0.0, 1.0)


def save_png(arr: np.ndarray, path: Path) -> Path:
    path.parent.mkdir(parents=True, exist_ok=True)
    if arr.dtype != np.uint8:
        arr_u8 = np.clip(arr * 255.0 + 0.5, 0.0, 255.0).astype(np.uint8)
    else:
        arr_u8 = arr
    if arr_u8.ndim == 2:
        img = Image.fromarray(arr_u8, mode="L")
    else:
        img = Image.fromarray(arr_u8, mode="RGB")
    img.save(path, format="PNG")
    return path


def load_packed_image(path: Path, colorspace: str = "sRGB") -> bpy.types.Image:
    abs_str = str(path.resolve())
    img = bpy.data.images.load(abs_str, check_existing=True)
    img.colorspace_settings.name = colorspace
    try:
        img.pack()
    except RuntimeError:
        pass
    return img


def get_principled_bsdf(mat: bpy.types.Material) -> bpy.types.Node:
    nt = mat.node_tree
    if nt is None:
        mat.use_nodes = True
        nt = mat.node_tree
    for node in nt.nodes:
        if node.type == "BSDF_PRINCIPLED":
            return node
    out = next((n for n in nt.nodes if n.type == "OUTPUT_MATERIAL"), None)
    if out is None:
        out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return bsdf


def set_bsdf_input(bsdf: bpy.types.Node, name: str, value) -> None:
    if name in bsdf.inputs:
        bsdf.inputs[name].default_value = value


def make_pbr_material(
    name: str,
    albedo_rgb: Optional[np.ndarray] = None,
    base_color: Tuple[float, float, float, float] = (0.8, 0.8, 0.8, 1.0),
    roughness_map: Optional[np.ndarray] = None,
    roughness: float = 0.5,
    normal_map: Optional[np.ndarray] = None,
    normal_strength: float = 1.0,
    metallic: float = 0.0,
    alpha: float = 1.0,
    coat_weight: float = 0.0,
    coat_roughness: float = 0.25,
    specular_ior: float = 0.5,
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
    if emission_color is not None and emission_strength > 0.0:
        set_bsdf_input(bsdf, "Emission Color", emission_color)
        set_bsdf_input(bsdf, "Emission Strength", emission_strength)

    if albedo_rgb is not None:
        p = save_png(albedo_rgb, TEX_CACHE_DIR / f"{prefix}_albedo.png")
        tex = nt.nodes.new("ShaderNodeTexImage")
        tex.image = load_packed_image(p, "sRGB")
        tex.location = (-420, 260)
        nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])

    if roughness_map is not None:
        p = save_png(roughness_map, TEX_CACHE_DIR / f"{prefix}_rough.png")
        tex = nt.nodes.new("ShaderNodeTexImage")
        tex.image = load_packed_image(p, "Non-Color")
        tex.location = (-420, -20)
        nt.links.new(tex.outputs["Color"], bsdf.inputs["Roughness"])

    if normal_map is not None:
        p = save_png(normal_map, TEX_CACHE_DIR / f"{prefix}_normal.png")
        tex = nt.nodes.new("ShaderNodeTexImage")
        tex.image = load_packed_image(p, "Non-Color")
        tex.location = (-640, -300)
        nrm = nt.nodes.new("ShaderNodeNormalMap")
        nrm.inputs["Strength"].default_value = normal_strength
        nrm.location = (-360, -300)
        nt.links.new(tex.outputs["Color"], nrm.inputs["Color"])
        nt.links.new(nrm.outputs["Normal"], bsdf.inputs["Normal"])

    return mat


def draw_branching_veins(
    canvas_h: int,
    canvas_w: int,
    num_roots: int,
    seed: int,
    thickness: float = 1.6,
    horizontal_bias: float = 0.0,
) -> np.ndarray:
    """Returns float32 mask in [0, 1] of organic branching capillary/nerve lines."""
    rng = np.random.default_rng(seed)
    mask = np.zeros((canvas_h, canvas_w), dtype=np.float32)

    def stamp_line(x0: float, y0: float, x1: float, y1: float, rad: float) -> None:
        steps = max(2, int(math.hypot(x1 - x0, y1 - y0) * 1.4))
        xs = np.linspace(x0, x1, steps)
        ys = np.linspace(y0, y1, steps)
        ir = max(1, int(math.ceil(rad + 1.0)))
        for px, py in zip(xs, ys):
            cx = int(round(px))
            cy = int(round(py))
            for dy in range(-ir, ir + 1):
                yy = (cy + dy) % canvas_h
                for dx in range(-ir, ir + 1):
                    xx = (cx + dx) % canvas_w
                    d = math.hypot(dx, dy)
                    v = max(0.0, 1.0 - d / max(rad, 0.5))
                    if v > mask[yy, xx]:
                        mask[yy, xx] = v

    for _ in range(num_roots):
        x = rng.uniform(0, canvas_w)
        y = rng.uniform(0, canvas_h)
        if horizontal_bias > 0.5:
            ang = rng.choice([0.0, math.pi]) + rng.uniform(-0.45, 0.45)
        else:
            ang = rng.uniform(0, 2.0 * math.pi)
        stack: List[Tuple[float, float, float, float, int]] = [(x, y, ang, thickness, 0)]
        while stack:
            cx, cy, ca, cr, depth = stack.pop()
            segs = rng.integers(5, 11) if depth == 0 else rng.integers(3, 6)
            for _s in range(segs):
                step = rng.uniform(10.0, 22.0) * (0.72 ** depth)
                ca += rng.uniform(-0.52, 0.52)
                nx = cx + math.cos(ca) * step
                ny = cy + math.sin(ca) * step
                stamp_line(cx, cy, nx, ny, cr)
                cx, cy = nx, ny
                if depth < 2 and rng.random() < 0.34:
                    side = rng.choice([-1.0, 1.0])
                    stack.append((cx, cy, ca + side * rng.uniform(0.45, 0.95), cr * 0.65, depth + 1))
    return mask


def add_tube_along_points(
    bm: bmesh.types.BMesh,
    points: Sequence[Vector],
    radii: Sequence[float],
    sides: int = 6,
    cap_ends: bool = True,
    mat_index: int = 0,
    uv_layer=None,
) -> None:
    if len(points) < 2:
        return
    rings: List[List[bmesh.types.BMVert]] = []
    prev_up = Vector((0.0, 0.0, 1.0))
    cum_len = [0.0]
    for i in range(1, len(points)):
        cum_len.append(cum_len[-1] + (points[i] - points[i - 1]).length)
    total_len = max(cum_len[-1], 1e-6)

    for i, p in enumerate(points):
        if i == 0:
            tangent = (points[1] - points[0]).normalized()
        elif i == len(points) - 1:
            tangent = (points[-1] - points[-2]).normalized()
        else:
            tangent = (points[i + 1] - points[i - 1]).normalized()
        if tangent.length < 1e-6:
            tangent = Vector((0.0, 0.0, 1.0))
        if abs(tangent.dot(prev_up)) > 0.92:
            ref = Vector((1.0, 0.0, 0.0)) if abs(tangent.x) < 0.8 else Vector((0.0, 1.0, 0.0))
        else:
            ref = prev_up
        binormal = tangent.cross(ref).normalized()
        normal = binormal.cross(tangent).normalized()
        prev_up = normal
        r = radii[i]
        ring: List[bmesh.types.BMVert] = []
        for s in range(sides):
            ang = 2.0 * math.pi * s / sides
            offset = normal * (math.cos(ang) * r) + binormal * (math.sin(ang) * r)
            ring.append(bm.verts.new(p + offset))
        rings.append(ring)

    for i in range(len(rings) - 1):
        r0 = rings[i]
        r1 = rings[i + 1]
        v0 = cum_len[i] / total_len
        v1 = cum_len[i + 1] / total_len
        for s in range(sides):
            sn = (s + 1) % sides
            try:
                f = bm.faces.new([r0[s], r0[sn], r1[sn], r1[s]])
                f.material_index = mat_index
                f.smooth = True
                if uv_layer is not None:
                    u0 = s / sides
                    u1 = (s + 1) / sides
                    uvs = [(u0, v0), (u1, v0), (u1, v1), (u0, v1)]
                    for loop, uv in zip(f.loops, uvs):
                        loop[uv_layer].uv = uv
            except ValueError:
                pass

    if cap_ends:
        try:
            f0 = bm.faces.new(list(reversed(rings[0])))
            f0.material_index = mat_index
            f0.smooth = True
            if uv_layer is not None:
                for loop in f0.loops:
                    loop[uv_layer].uv = (0.5, 0.0)
        except ValueError:
            pass
        try:
            f1 = bm.faces.new(rings[-1])
            f1.material_index = mat_index
            f1.smooth = True
            if uv_layer is not None:
                for loop in f1.loops:
                    loop[uv_layer].uv = (0.5, 1.0)
        except ValueError:
            pass


def add_ellipsoid(
    bm: bmesh.types.BMesh,
    center: Vector,
    radii: Vector,
    segments: int = 8,
    rings: int = 5,
    mat_index: int = 0,
    rot_matrix: Optional[Matrix] = None,
    uv_layer=None,
) -> None:
    """Adds a clean UV-mapped low-poly smooth ellipsoid to bm."""
    ring_verts: List[List[bmesh.types.BMVert]] = []

    def xform(local: Vector) -> Vector:
        v = Vector((local.x * radii.x, local.y * radii.y, local.z * radii.z))
        if rot_matrix is not None:
            v = rot_matrix @ v
        return center + v

    pole_bot = bm.verts.new(xform(Vector((0.0, 0.0, -1.0))))
    for r_idx in range(1, rings):
        phi = -0.5 * math.pi + math.pi * r_idx / rings
        cz = math.sin(phi)
        cr = math.cos(phi)
        row: List[bmesh.types.BMVert] = []
        for s_idx in range(segments):
            theta = 2.0 * math.pi * s_idx / segments
            row.append(bm.verts.new(xform(Vector((cr * math.cos(theta), cr * math.sin(theta), cz)))))
        ring_verts.append(row)
    pole_top = bm.verts.new(xform(Vector((0.0, 0.0, 1.0))))

    for s in range(segments):
        sn = (s + 1) % segments
        f = bm.faces.new([pole_bot, ring_verts[0][sn], ring_verts[0][s]])
        f.material_index = mat_index
        f.smooth = True
        if uv_layer is not None:
            for loop in f.loops:
                loop[uv_layer].uv = (0.5, 0.5)

    for ri in range(len(ring_verts) - 1):
        r0 = ring_verts[ri]
        r1 = ring_verts[ri + 1]
        v0 = (ri + 1) / rings
        v1 = (ri + 2) / rings
        for s in range(segments):
            sn = (s + 1) % segments
            f = bm.faces.new([r0[s], r0[sn], r1[sn], r1[s]])
            f.material_index = mat_index
            f.smooth = True
            if uv_layer is not None:
                u0 = s / segments
                u1 = (s + 1) / segments
                for loop, uv in zip(f.loops, [(u0, v0), (u1, v0), (u1, v1), (u0, v1)]):
                    loop[uv_layer].uv = uv

    last = ring_verts[-1]
    for s in range(segments):
        sn = (s + 1) % segments
        f = bm.faces.new([last[s], last[sn], pole_top])
        f.material_index = mat_index
        f.smooth = True
        if uv_layer is not None:
            for loop in f.loops:
                loop[uv_layer].uv = (0.5, 0.5)


def lerp_color(c0: Sequence[float], c1: Sequence[float], t: np.ndarray) -> np.ndarray:
    tt = np.clip(t, 0.0, 1.0)[..., None]
    a = np.asarray(c0, dtype=np.float32)[None, None, :]
    b = np.asarray(c1, dtype=np.float32)[None, None, :]
    return a * (1.0 - tt) + b * tt


def count_object_tris(obj: bpy.types.Object) -> int:
    if obj.type != "MESH":
        return 0
    deps = bpy.context.evaluated_depsgraph_get()
    eval_obj = obj.evaluated_get(deps)
    mesh = eval_obj.to_mesh()
    mesh.calc_loop_triangles()
    tris = len(mesh.loop_triangles)
    eval_obj.to_mesh_clear()
    return tris


def save_blend(filename: str) -> Path:
    ensure_dirs()
    out = BLEND_OUT_DIR / filename
    bpy.ops.wm.save_as_mainfile(filepath=str(out))
    return out


def export_glb(filename: str, objects: Optional[Iterable[bpy.types.Object]] = None) -> Path:
    ensure_dirs()
    out = GLB_OUT_DIR / filename
    use_sel = objects is not None
    if use_sel:
        bpy.ops.object.select_all(action="DESELECT")
        for o in objects:
            o.select_set(True)
    bpy.ops.export_scene.gltf(
        filepath=str(out),
        export_format="GLB",
        use_selection=use_sel,
        export_yup=True,
        export_apply=True,
        export_texcoords=True,
        export_normals=True,
        export_tangents=True,
        export_materials="EXPORT",
        export_image_format="AUTO",
    )
    return out
