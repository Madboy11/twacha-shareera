# Ralph Loop Activity Log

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
