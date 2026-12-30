#!/usr/bin/env python3
"""Generate lightweight seamless PBR detail textures for Twacha-Shareera lab & body.

Outputs 512x512 (256x256 for soft shadow masks) periodic seamless PNG maps into
res://assests/textures/lab_pbr/ so Godot compresses them to ETC2/ASTC with mipmaps.
All normal maps use OpenGL (+Y up) convention expected by Godot 4.7.
"""

from pathlib import Path
import numpy as np
from PIL import Image

OUT_DIR = Path(__file__).resolve().parent.parent / "assests" / "textures" / "lab_pbr"


def periodic_fbm(size: int, octaves: list[tuple[int, float]], seed: int) -> np.ndarray:
    """Create a seamless periodic value-noise field in [0, 1] using bilinearly upsampled grids."""
    rng = np.random.default_rng(seed)
    acc = np.zeros((size, size), dtype=np.float32)
    total_w = 0.0
    yy, xx = np.meshgrid(
        np.arange(size, dtype=np.float32),
        np.arange(size, dtype=np.float32),
        indexing="ij",
    )
    for freq, weight in octaves:
        grid = rng.random((freq, freq), dtype=np.float32)
        gx = (xx / size) * freq
        gy = (yy / size) * freq
        x0 = np.floor(gx).astype(np.int32) % freq
        y0 = np.floor(gy).astype(np.int32) % freq
        x1 = (x0 + 1) % freq
        y1 = (y0 + 1) % freq
        fx = gx - np.floor(gx)
        fy = gy - np.floor(gy)
        # Smoothstep interpolation for clean organic derivatives.
        sx = fx * fx * (3.0 - 2.0 * fx)
        sy = fy * fy * (3.0 - 2.0 * fy)
        v00 = grid[y0, x0]
        v10 = grid[y0, x1]
        v01 = grid[y1, x0]
        v11 = grid[y1, x1]
        v0 = v00 + (v10 - v00) * sx
        v1 = v01 + (v11 - v01) * sx
        acc += (v0 + (v1 - v0) * sy) * weight
        total_w += weight
    out = acc / max(total_w, 1e-6)
    return np.clip(out, 0.0, 1.0)


def height_to_normal(height: np.ndarray, strength: float) -> np.ndarray:
    """Convert seamless periodic height field [0, 1] to OpenGL tangent-space normal RGB uint8."""
    dh_dx = (np.roll(height, -1, axis=1) - np.roll(height, 1, axis=1)) * 0.5 * strength
    dh_dy = (np.roll(height, -1, axis=0) - np.roll(height, 1, axis=0)) * 0.5 * strength
    nx = -dh_dx
    # OpenGL normal (+Y up): image Y grows downward, so invert dy.
    ny = dh_dy
    nz = np.ones_like(height)
    inv_len = 1.0 / np.sqrt(nx * nx + ny * ny + nz * nz + 1e-8)
    rgb = np.stack([nx * inv_len * 0.5 + 0.5, ny * inv_len * 0.5 + 0.5, nz * inv_len * 0.5 + 0.5], axis=-1)
    return np.clip(rgb * 255.0, 0, 255).astype(np.uint8)


def save_rgb(name: str, arr: np.ndarray) -> None:
    Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), mode="RGB").save(OUT_DIR / name)


def save_gray(name: str, arr01: np.ndarray) -> None:
    u8 = np.clip(arr01 * 255.0, 0, 255).astype(np.uint8)
    Image.fromarray(u8, mode="L").save(OUT_DIR / name)


def save_rgba(name: str, arr: np.ndarray) -> None:
    Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), mode="RGBA").save(OUT_DIR / name)


def make_wall_panels(size: int = 512) -> None:
    grain = periodic_fbm(size, [(8, 0.35), (24, 0.30), (64, 0.22), (128, 0.13)], seed=101)
    u = np.arange(size, dtype=np.float32) / size
    xx, yy = np.meshgrid(u, u)
    # 2x2 architectural cleanroom composite panels with soft bevel seams.
    fx = np.minimum(np.mod(xx * 2.0, 1.0), 1.0 - np.mod(xx * 2.0, 1.0))
    fy = np.minimum(np.mod(yy * 2.0, 1.0), 1.0 - np.mod(yy * 2.0, 1.0))
    seam_x = np.clip((fx - 0.008) / 0.012, 0.0, 1.0)
    seam_y = np.clip((fy - 0.008) / 0.012, 0.0, 1.0)
    panel_mask = seam_x * seam_y
    # Subtle per-panel tone shift so large walls don't feel uniform.
    pid = (np.floor(xx * 2.0) + np.floor(yy * 2.0) * 2.0) % 2.0
    tone = (pid - 0.5) * 0.025
    height = panel_mask * 0.80 + (grain - 0.5) * 0.12
    lum = np.clip(0.92 + tone + (grain - 0.5) * 0.065 - (1.0 - panel_mask) * 0.18, 0.0, 1.0)
    rgb = np.stack([lum * 0.94, lum * 0.97, lum * 1.0], axis=-1) * 255.0
    rough = np.clip(0.76 + (grain - 0.5) * 0.14 + (1.0 - panel_mask) * 0.16, 0.45, 0.96)
    save_rgb("wall_panel_albedo.png", rgb)
    save_rgb("wall_panel_normal.png", height_to_normal(height, 3.2))
    save_gray("wall_panel_rough.png", rough)


def make_dado_panels(size: int = 512) -> None:
    grain = periodic_fbm(size, [(16, 0.35), (48, 0.35), (128, 0.30)], seed=202)
    u = np.arange(size, dtype=np.float32) / size
    xx, _yy = np.meshgrid(u, u)
    # Subtle vertical architectural ribs.
    rib = 0.5 + 0.5 * np.cos(xx * 2.0 * np.pi * 16.0)
    rib_sharp = np.power(rib, 0.55)
    groove = np.clip((np.minimum(np.mod(xx * 8.0, 1.0), 1.0 - np.mod(xx * 8.0, 1.0)) - 0.02) / 0.04, 0.0, 1.0)
    height = rib_sharp * 0.25 + groove * 0.60 + (grain - 0.5) * 0.10
    lum = np.clip(0.90 + (grain - 0.5) * 0.06 + (rib_sharp - 0.5) * 0.04 - (1.0 - groove) * 0.16, 0.0, 1.0)
    rgb = np.stack([lum * 0.93, lum * 0.97, lum * 1.0], axis=-1) * 255.0
    rough = np.clip(0.60 + (grain - 0.5) * 0.14 + (1.0 - groove) * 0.18, 0.35, 0.92)
    save_rgb("dado_albedo.png", rgb)
    save_rgb("dado_normal.png", height_to_normal(height, 2.8))
    save_gray("dado_rough.png", rough)


def make_ceiling_tiles(size: int = 512) -> None:
    grain = periodic_fbm(size, [(16, 0.25), (48, 0.35), (128, 0.40)], seed=303)
    u = np.arange(size, dtype=np.float32) / size
    xx, yy = np.meshgrid(u, u)
    fx = np.minimum(np.mod(xx * 2.0, 1.0), 1.0 - np.mod(xx * 2.0, 1.0))
    fy = np.minimum(np.mod(yy * 2.0, 1.0), 1.0 - np.mod(yy * 2.0, 1.0))
    mask = np.clip((fx - 0.018) / 0.016, 0.0, 1.0) * np.clip((fy - 0.018) / 0.016, 0.0, 1.0)
    height = mask * 0.78 + (grain - 0.5) * 0.16
    lum = np.clip(0.92 + (grain - 0.5) * 0.08 - (1.0 - mask) * 0.26, 0.0, 1.0)
    rgb = np.stack([lum * 0.95, lum * 0.97, lum * 1.0], axis=-1) * 255.0
    rough = np.clip(0.84 + (grain - 0.5) * 0.10 + (1.0 - mask) * 0.10, 0.55, 0.98)
    save_rgb("ceiling_albedo.png", rgb)
    save_rgb("ceiling_normal.png", height_to_normal(height, 3.8))
    save_gray("ceiling_rough.png", rough)


def make_brushed_steel(size: int = 512) -> None:
    rng = np.random.default_rng(404)
    # Horizontal brushed streaks tiled seamlessly.
    base = periodic_fbm(size, [(8, 0.30), (32, 0.30), (64, 0.40)], seed=405)
    row_noise = rng.normal(0.0, 1.0, (size, 1)).astype(np.float32)
    row_smooth = (
        np.roll(row_noise, -1, axis=0) * 0.2
        + row_noise * 0.6
        + np.roll(row_noise, 1, axis=0) * 0.2
    )
    streak = 0.5 + 0.16 * row_smooth + 0.12 * (base - 0.5)
    streak = np.clip(streak, 0.0, 1.0)
    lum = np.clip(0.88 + (streak - 0.5) * 0.16, 0.0, 1.0)
    rgb = np.stack([lum * 0.96, lum * 0.98, lum * 1.0], axis=-1) * 255.0
    rough = np.clip(0.36 + (streak - 0.5) * 0.18, 0.20, 0.62)
    save_rgb("brushed_steel_albedo.png", rgb)
    save_rgb("brushed_steel_normal.png", height_to_normal(streak, 1.6))
    save_gray("brushed_steel_rough.png", rough)


def make_cabinet_laminate(size: int = 512) -> None:
    grain = periodic_fbm(size, [(10, 0.38), (28, 0.32), (72, 0.20), (144, 0.10)], seed=506)
    u = np.arange(size, dtype=np.float32) / size
    xx, yy = np.meshgrid(u, u)
    # Subtle bevel border per square laminate module.
    fx = np.minimum(xx, 1.0 - xx)
    fy = np.minimum(yy, 1.0 - yy)
    edge = np.clip((np.minimum(fx, fy) - 0.008) / 0.015, 0.0, 1.0)
    height = edge * 0.35 + (grain - 0.5) * 0.10
    lum = np.clip(0.95 + (grain - 0.5) * 0.045 - (1.0 - edge) * 0.06, 0.0, 1.0)
    rgb = np.stack([lum * 0.97, lum * 0.985, lum * 1.0], axis=-1) * 255.0
    rough = np.clip(0.47 + (grain - 0.5) * 0.12, 0.32, 0.68)
    save_rgb("cabinet_albedo.png", rgb)
    save_rgb("cabinet_normal.png", height_to_normal(height, 1.4))
    save_gray("cabinet_rough.png", rough)


def make_skin_microdetail(size: int = 512) -> None:
    # Subtle organic skin pore cellular micro-texture + soft tone variation.
    macro = periodic_fbm(size, [(12, 0.55), (32, 0.45)], seed=607)
    mid = periodic_fbm(size, [(48, 0.5), (96, 0.5)], seed=608)
    pores = periodic_fbm(size, [(96, 0.45), (160, 0.55)], seed=609)
    # Softly sharpen tiny pore dimples without making noisy static.
    dimples = np.power(np.clip(pores, 0.0, 1.0), 1.65)
    height = macro * 0.35 + mid * 0.30 + dimples * 0.35
    rough = np.clip(0.60 + (macro - 0.5) * 0.14 + (dimples - 0.35) * 0.14, 0.42, 0.80)
    save_rgb("skin_detail_normal.png", height_to_normal(height, 1.75))
    save_gray("skin_detail_rough.png", rough)


def make_contact_shadows(size: int = 256) -> None:
    lin = np.linspace(-1.0, 1.0, size, dtype=np.float32)
    xx, yy = np.meshgrid(lin, lin)
    # Radial soft shadow disc (transparent edges, dark soft center).
    r2 = xx * xx + yy * yy
    alpha_rad = np.exp(-r2 * 4.4) * np.clip((1.0 - np.sqrt(r2)) * 4.0, 0.0, 1.0)
    rad = np.zeros((size, size, 4), dtype=np.float32)
    rad[..., 3] = np.clip(alpha_rad, 0.0, 1.0) * 255.0
    save_rgba("contact_shadow_radial.png", rad)

    # Rounded rectangular soft shadow (for tables/benches/cabinets).
    dx = np.maximum(np.abs(xx) - 0.62, 0.0) / 0.38
    dy = np.maximum(np.abs(yy) - 0.62, 0.0) / 0.38
    d2 = dx * dx + dy * dy
    edge_clip = np.clip(1.0 - np.maximum(np.abs(xx), np.abs(yy)), 0.0, 1.0) * 6.0
    alpha_rect = np.exp(-d2 * 3.8) * np.clip(edge_clip, 0.0, 1.0)
    rect = np.zeros((size, size, 4), dtype=np.float32)
    rect[..., 3] = np.clip(alpha_rect, 0.0, 1.0) * 255.0
    save_rgba("contact_shadow_rect.png", rect)


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    make_wall_panels(512)
    make_dado_panels(512)
    make_ceiling_tiles(512)
    make_brushed_steel(512)
    make_cabinet_laminate(512)
    make_skin_microdetail(512)
    make_contact_shadows(256)
    files = sorted(OUT_DIR.glob("*.png"))
    total_kb = sum(p.stat().st_size for p in files) / 1024.0
    print(f"Generated {len(files)} textures in {OUT_DIR} ({total_kb:.1f} KB total)")


if __name__ == "__main__":
    main()
