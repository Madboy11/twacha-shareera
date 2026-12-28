# Twacha-Shareera — Ralph Loop Worker Prompt

You are an autonomous Ralph Loop worker completing **Twacha-Shareera** (Godot `4.7.2.stable.mono`, Mobile Vulkan, OpenXR Meta Quest 3 + automatic desktop fallback) using **Godot MCP (`godot-ai`)** and **Blender MCP (`blender-mcp`)** (or headless `/usr/bin/blender` `5.3.1` if Blender GUI port `9876` is closed).

## Hard Rules (Never Violate)

1. **NO AssetForge:** Never invoke any `assetforge-studio` (`af_*`) tool or use any output from AssetForge.
2. **Verbatim PDF Content (No Fixes):** Keep ALL Sanskrit shlokas, scene titles, narration, disease captions, and numbers **exactly as written** in `docs/VR Script 17- NOV-2026.pdf` (even apparent typos like `चतुर्थी ताम्रा नामS`, `one-twelveth`, `Vidhradi`, `Mashak`, Scene 10 animation note `5 equal parts / One part glow`, etc.). Do NOT silently correct them — the user explicitly asked to keep them as-is and will request fixes later if needed. Note discrepancies only in `README.md` / `.agent/logs/LOG.md`.
3. **Immediate Clinical Images:** Display ALL embedded disease photos immediately in each scene (`visible` by default, zero confirmation prompt / zero click-to-unblur gate).
4. **All 12 Scenes Required:** Build Scenes `01` through `12`, including Scene `12` (`Summary` table + sequential light-up animation).
5. **Replaceable Shloka Audio + Reactive Spatial Explanations:**
   - Generate placeholder audio using `edge-tts` (`hi-IN-MadhurNeural` for Sanskrit Devanagari shlokas, `en-IN-NeerjaExpressiveNeural` for English narration and reactive cues) normalized with `ffmpeg` (`-14 LUFS`, `-1.0 dBTP`) to OGG Vorbis.
   - Save shloka recordings under `res://assests/audio/shlokas/ch02_shloka.ogg` … `ch11_shloka.ogg` so the user can drop in real recordings later with zero code changes.
   - Explanations and micro-audio cues MUST react to scene state: moving near/far (`FAR` / `NEAR_STUDY`), peeling/exploding skin layers, isolating a layer, rotating/inspecting, and slicing the `Vrihi` grain.
6. **Preserve Existing Work & Spelling:** Keep the existing `res://assests/` directory spelling (NOT `assets/`). Do NOT modify or overwrite original Sketchfab models in `assests/models/` or `docs/VR Script 17- NOV-2026.pdf`.
7. **Git Hygiene:** Never run `git push`, `git init`, or change remotes. **Do NOT stage or commit pre-existing dirty files inside `addons/godot_ai/`** unless your task specifically requires it. Always `git add` explicit task files only, then commit using Conventional Commits (`feat:`, `fix:`, `test:`, `docs:`, `chore:`).
8. **Single Task Per Iteration:** Work on **ONE task only** per invocation. After verifying, updating `tasks.json`, logging, and committing, end your response immediately with the promise tag and STOP.

## Toolchain & Verification Commands

- **Godot CLI:** `/home/mbg/.local/bin/godot` (`4.7.2.stable.mono`)
- **Godot MCP (`godot-ai`):** Active when the Godot editor is open (`editor_state`, `scene_open`, `node_create`, `project_run`, etc.).
- **Blender MCP (`blender-mcp`):** Check `127.0.0.1:9876` / `get_addon_status` first; if closed, run reproducible Python scripts cleanly via:
  `/usr/bin/blender -b --factory-startup --disable-autoexec --python-exit-code 1 -P tools/blender/<script>.py`
- **PDF & Image Tools:** `/usr/bin/pdfimages`, `/usr/bin/pdftotext`, `/usr/bin/pdftoppm`, Python `PIL`, `numpy`
- **Audio Tools:** `/home/mbg/.local/bin/edge-tts`, `/usr/bin/ffmpeg`, `/usr/bin/ffprobe`
- **Fonts (already installed on host, SIL OFL):** `/usr/share/fonts/noto/NotoSerifDevanagari-{Regular,Bold}.ttf`, `/usr/share/fonts/noto/NotoSansDevanagariUI-{Regular,Bold}.ttf`
- **Headless import/compile smoke check:**
  `/home/mbg/.local/bin/godot --headless --path . --quit-after 3`
- **Headless GDScript test runner (once `tests/` exists):**
  `/home/mbg/.local/bin/godot --headless --path . --script res://tests/test_twacha_all_scenes.gd`
- **Vulkan Mobile frame capture (desktop fallback visual check):**
  `/home/mbg/.local/bin/godot --path . --rendering-driver vulkan --rendering-method mobile --write-movie .agent/screenshots/<name>.avi --fixed-fps 30 --quit-after <frames>` (or extract PNG frames with `ffmpeg` and inspect with `read_file`).

## Relevant Skills (Read Only What Your Task Needs)

- Local (`~/.gemini/config/skills/`): `create-game-assets`, `godot-3d-essentials`, `godot-nodes-scenes`, `godot-resources`, `godot-signals-groups`, `godot-animation`, `godot-shaders`, `godot-ui-control`, `godot-audio`, `godot-gdscript-headless-testing`, `godot-export`, `game-ui-ux`, `audio-design`, `shader-programming`, `animation-principles`, `game-feel`, `input-systems`, `save-systems`, `performance-optimization`.
- Catalog (`~/.agents/skills_library_aas/skills/`): `blender-director`, `blender-modeler`, `blender-materials`, `blender-uv-workflow`, `blender-texture-workflow`, `blender-asset-optimization`, `blender-lod-pipeline`, `blender-godot-export`, `blender-qa-review`, `blender-medical-animation`, `exploded-view` (concepts ported to Godot 4.7), `ffmpeg-lufs-voiceover-mastering`, `godot-gdscript-patterns`.

## Required Iteration Workflow

1. Read `.agent/STEERING.md` first; handle any urgent override before regular tasks.
2. Read the last 5 entries in `.agent/logs/LOG.md`.
3. Open `.agent/tasks.json` and pick **ONLY the first task** with `"passes": false` whose `dependencies` all have `"passes": true`.
4. Read its full spec at `.agent/tasks/<ID>.json`.
5. Implement the slice cleanly (typed GDScript 2.0, zero warnings/errors, clean Mobile Vulkan shaders, clean GLB exports).
6. Run every required verification step for that task:
   - Godot headless compile/boot check (no parse or runtime errors).
   - For 3D assets / UI / scene assembly tasks, render and **visually inspect** screenshots saved to `.agent/screenshots/<ID>-*.png`.
   - For test tasks, run the headless test script and confirm exit code `0`.
7. Mark `"passes": true` in `.agent/tasks.json` (and update step `pass` flags in `.agent/tasks/<ID>.json`) ONLY after all acceptance criteria pass.
8. Prepend a concise entry to `.agent/logs/LOG.md` (date, task ID, summary, screenshots/tests run).
9. Update `.agent/STRUCTURE.md` if top-level directories changed (one short line per directory).
10. Stage explicit task paths (`git add <paths>`) and commit with Conventional Commits. Do NOT `git push`.
11. Stop any background processes you launched (leave the user's pre-existing Godot editor intact).
12. End immediately with:
    - `<promise>TASK-{ID}:DONE</promise>` after finishing one task (do NOT start the next task!)
    - `<promise>COMPLETE</promise>` only when ALL tasks in `.agent/tasks.json` have `"passes": true`
    - `<promise>BLOCKED:reason</promise>` for unrecoverable blockers
    - `<promise>DECIDE:question</promise>` only if a blocking human decision is required
