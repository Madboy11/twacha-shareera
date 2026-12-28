# Repository Structure

- `addons/` — Third-party Godot plugins (`godot_ai` enabled; `godotopenxrvendors` gitignored).
- `android/` — Godot Android Gradle build template (gitignored).
- `assests/` — Game assets (original spelling): `models/` (Sketchfab GLBs + `optimized/` + future `generated/`), `textures/` (`diseases/` + `pdf_refs/`), `fonts/` (Noto Devanagari TTFs), and future `audio/`.
- `build/` — Exported Quest 3 APKs (gitignored).
- `data/` — Verbatim PDF chapter JSON (`chapters_source_verbatim.json`) and disease media manifest (`disease_media.json`).
- `docs/` — Source reference PDF (`VR Script 17- NOV-2026.pdf`).
- `scenes/` — Godot scenes (`main.tscn` and reusable `components/`).
- `scripts/` — Typed GDScript 2.0 logic (future `data/` for custom Resources).
- `shaders/` — Mobile-Vulkan-compatible `.gdshader` files.
- `tools/` — Headless Blender `5.3.1` scripts (`blender/`), editable `.blend` sources (`blender_src/`), and `qa_report.json` (`.gdignore`d from Godot).
- `.agent/` — Ralph Loop PRD, task specs, logs, steering, and screenshots.
