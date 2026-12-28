# Project Summary — Twacha-Shareera Ralph Loop

- **Engine:** Godot `4.7.2.stable.mono` (Mobile Vulkan, Jolt Physics, OpenXR Meta Quest 3 + desktop fallback)
- **3D Pipeline:** Blender `5.3.1` (`blender-mcp` when live on `localhost:9876`, else headless `bpy` scripts). **No AssetForge.**
- **Editor MCP:** `godot-ai` `4.6.6` (live in Godot editor)
- **Source Script:** `docs/VR Script 17- NOV-2026.pdf` (24 pages, 12 scenes, Sanskrit shlokas verbatim, 23 embedded clinical disease image objects shown immediately)
- **Audio:** Placeholder `edge-tts` + `ffmpeg` (`-14 LUFS`, OGG) under `assests/audio/` with drop-in `shlokas/chXX_shloka.ogg` slots + reactive proximity/part-motion micro-explanations
- **Milestones:**
  - `M1` (`TASK-1`–`TASK-7`): Assets, Devanagari font, Blender GLBs, data layer, interactive rigs, immediate photo gallery, audio & reactive cue engine
  - `M2` (`TASK-8`–`TASK-10`): All 12 scenes wired and visually verified on Vulkan Mobile
  - `M3` (`TASK-11`–`TASK-12`): Automated E2E test suite, Quest 3 `v1.0.0` APK build/verification, README/CHANGELOG/audio-swap docs
- **Total Tasks:** 12 (`TASK-1` through `TASK-12`)
