# Repository Structure

- `addons/` — Third-party Godot plugins (`godot_ai` enabled; `godotopenxrvendors` gitignored).
- `android/` — Godot Android Gradle build template (gitignored).
- `assests/` — Game assets (original spelling): `models/` (Sketchfab GLBs + `optimized/` + `generated/`), `textures/` (`diseases/` + `pdf_refs/`), `fonts/` (Noto Devanagari + Latin TTFs), and `audio/` (`shlokas/`, `narration/`, `cues/`, `ambience/`).
- `build/` — Exported Quest 3 APKs (gitignored).
- `data/` — Verbatim PDF chapter JSON (`chapters_source_verbatim.json`), disease media manifest (`disease_media.json`), audio manifest (`audio_manifest.json`), and `chapters/` (`01_welcome.tres` .. `12_summary.tres`).
- `docs/` — Source reference PDF (`VR Script 17- NOV-2026.pdf`).
- `scenes/` — Godot scenes (`main.tscn` and reusable `components/`).
- `scripts/` — Typed GDScript 2.0 logic (`audio_director.gd`, `chapter_director.gd`, etc.) and `data/` (`ChapterData` custom Resource).
- `shaders/` — Mobile-Vulkan-compatible `.gdshader` files.
- `tests/` — Headless GDScript verification scripts (`test_task{4..10}_*.gd`, `test_twacha_all_scenes.gd`).
- `tools/` — Headless Blender `5.3.1` scripts (`blender/`), `.blend` sources (`blender_src/`), `audio/generate_audio.py`, `qa_report.json`, and `generate_chapters_tres.py` (`.gdignore`d from Godot).
- `.agent/` — Ralph Loop PRD, task specs, logs, steering, and screenshots.
