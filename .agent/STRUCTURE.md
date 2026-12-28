# Repository Structure

- `addons/` — Third-party Godot plugins (`godot_ai` enabled; `godotopenxrvendors` gitignored).
- `android/` — Godot Android Gradle build template (gitignored).
- `assests/` — Game assets (original spelling): `models/` (Sketchfab GLBs + `optimized/` + future `generated/`), `textures/` (`diseases/` + `pdf_refs/`), `fonts/` (Noto Devanagari TTFs), and future `audio/`.
- `build/` — Exported Quest 3 APKs (gitignored).
- `data/` — Verbatim PDF chapter JSON (`chapters_source_verbatim.json`), disease media manifest (`disease_media.json`), and `chapters/` (`01_welcome.tres` .. `12_summary.tres`).
- `docs/` — Source reference PDF (`VR Script 17- NOV-2026.pdf`).
- `scenes/` — Godot scenes (`main.tscn` and reusable `components/`).
- `scripts/` — Typed GDScript 2.0 logic and `data/` (`ChapterData` custom Resource).
- `shaders/` — Mobile-Vulkan-compatible `.gdshader` files.
- `tests/` — Headless GDScript verification scripts (`test_task4_data_and_director.gd`).
- `tools/` — Headless Blender `5.3.1` scripts (`blender/`), `.blend` sources (`blender_src/`), `qa_report.json`, and `generate_chapters_tres.py` (`.gdignore`d from Godot).
- `.agent/` — Ralph Loop PRD, task specs, logs, steering, and screenshots.
