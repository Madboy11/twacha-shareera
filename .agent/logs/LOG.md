# Ralph Loop Activity Log

## 2026-12-28 — TASK-2 — Blender 3D Hero Assets (Skin Block, Forceps, Vrihi, Kshira-Santana)
- Port `9876` closed, so authored reproducible headless Blender `5.3.1` scripts under `tools/blender/` (`common_utils.py`, `build_skin_layers_block.py`, `build_surgical_forceps.py`, `build_vrihi_grain.py`, `build_kshira_santana.py`, `qa_audit_and_export.py`), using packed `numpy`/`PIL` PBR maps wired directly to `BSDF_PRINCIPLED` (zero Blender-only procedural nodes). Added `tools/.gdignore` so Godot ignores `.blend` sources and intermediate textures.
- Exported `.blend` sources to `tools/blender_src/` and `+Y Up` GLBs to `assests/models/generated/`:
  - `skin_layers_block.glb` (`23814 / 25000` tris, `15` mats, `4.16 MB`): `Layer_01_Avabhasini`..`Layer_07_Mamsadhara` (monotonically increasing thickness, translucent pale epidermis, coral Lohita, ivory Shweta, coppery Tamra, nerve-rich Vedini, vascular Rohini, fat+muscle Mamsadhara) + `Detail_HairFollicle`, `Detail_SweatGland`, `Detail_SebaceousGland`, `Detail_Vessels` (`MAT_Artery`/`MAT_Vein`), `Detail_Nerves`, `Detail_Adipose`, `Detail_MuscleBase`.
  - `surgical_forceps.glb` (`792 / 3000` tris, `1` mat, `121 KB`): brushed stainless steel, pivot at pinch tip `(0,0,0)`, knurled thumb-grip ribs and serrated inner jaws.
  - `vrihi_grain.glb` (`1872 / 4000` tris, `1` mat, `399 KB`): golden-ivory rice grain (`0.55 m` tall) with exact linear Blender `UV.y` (`0.0` bottom -> `1.0` top, max error `0.0`). **Finding for TASK-5:** Godot `4.7.2` imports glTF V-flipped (`y_min=0.0 -> UV.y=1.0`, `y_max=0.55 -> UV.y=0.0`), so slice shader should use `1.0 - UV.y`.
  - `kshira_santana.glb` (`6888 / 8000` tris, `3` mats, `563 KB`): hammered dark iron/copper kadhai + handles, simmering milk surface, and 3 draped rippled cream *santanika* sheets (`Santana_Layer_01..03`).
- Triangulated n-gon caps (`>4` verts) in `finalize_mesh()` so all 4 glTF exports emitted zero tangent warnings.
- Verified visually via Cycles CPU preview PNGs (`.agent/screenshots/TASK-2-{skin-front,skin-34,skin-exploded,forceps,vrihi,kshira}.png`) after a polish pass, recorded metrics in `tools/blender/qa_report.json` (`ALL_PASSED=True`), and verified Godot headless import + node/UV inspection.

## 2026-12-28 — TASK-1 — Prerequisites, PDF Assets, Fonts, and Verbatim JSON
- Verified prerequisites P-1 (`Godot 4.7.2.stable.mono`), P-3 (`Blender 5.3.1`), P-5 (`docs/VR Script 17- NOV-2026.pdf`, 24 pages, 48 images), P-6 (`pdfimages`, `pdftotext`, `pdftoppm`), P-7 (Noto Devanagari fonts), P-8 (`edge-tts 7.4.2`, `ffmpeg`, `ffprobe`), and P-9 (Android export templates at `/home/mbg/.local/share/godot/export_templates/4.7.2.stable.mono/`).
- Bundled `NotoSerifDevanagari-{Regular,Bold}.ttf` and `NotoSansDevanagariUI-{Regular,Bold}.ttf` into `assests/fonts/`. **Finding for TASK-3:** Noto Devanagari TTFs contain no ASCII Latin glyphs; UI theme/FontVariation must attach a Latin fallback font.
- Extracted and trimmed 30 clean clinical disease PNGs (max edge 985px) across all 7 layers into `assests/textures/diseases/<layer_id>/`, splitting stacked composites (`sidhma`, `ajagallika`, `kilasa_kushtha`, `kushtha`, `granthi`, `bhagandara`) and cropping textbook caption margins (`bhagandara_01`/`02` clamped to `x=10..475`).
- Saved 23 reference PNGs to `assests/textures/pdf_refs/` including `scene03_sanskrit_scroll.png` and `scene10_vrihi_5part_ref.png`; excluded Scene 12 stock graphic (`img-047`).
- Authored `data/disease_media.json` and `data/chapters_source_verbatim.json` preserving PDF text verbatim (`चतुर्थी ताम्रा नामS`, `one-twelveth`, `Mashak`, `Vidhradi`, Scene 10 `Divides into 5 equal parts / One part glow`, Scene 5 `Buttons- Next Laye`). Note: PDF `scene03_sanskrit_scroll.png` is an AI-generated scroll image with minor Devanagari glyph artifacts, so Scene 3 text is assembled verbatim from PDF Scene 2 + Scenes 5–11 Devanagari lines.
- Note on `img-032` (Scene 9 Kushtha): PDF page 17 displays only the bottom hand photo (`Fig. 14.24`); cropped to match. Scene 5 `img-011` and `img-013` share PDF object ID 36 (identical MD5 `8cd263dd`).
- Verified visually via `.agent/screenshots/TASK-1-contact-sheet.png` (`read_file`), JSON assertion checks, and `/home/mbg/.local/bin/godot --headless --path . --import --quit` (exit code `0`).

## 2026-12-28 — Initial Setup
- Created `.agent/` PRD, prerequisites ledger, prompt, steering, structure map, and 12 vertical-slice task specs grounded in `docs/VR Script 17- NOV-2026.pdf`.
- Confirmed baseline `v0.4.0` (`263d6dc`), Godot `4.7.2.stable.mono` + `godot-ai` MCP ready, Blender `5.3.1` CLI ready (`blender-mcp` port `9876` currently closed; tasks gracefully use headless `bpy` fallback if closed), `edge-tts`, `ffmpeg`, `pdfimages`, and Noto Devanagari fonts available.
- AssetForge (`assetforge-studio`) explicitly excluded.
