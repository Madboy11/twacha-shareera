# Project Summary — Twacha-Shareera Ralph Loop (`v1.1.0`)

- **Baseline:** `v1.0.0` (`5b48a35`, tag `v1.0.0` published on GitHub; `TASK-1`–`TASK-12` all passing).
- **Live MCPs Verified (2026-12-28 22:10):** `blender-mcp` (`5.3.1`, addon `2.11`, protocol `23`) AND `godot-ai` (`4.7.2-stable`, `readiness: "ready"`). **AssetForge banned.**
- **Active Upgrade Scope (`v1.1.0`, `TASK-13`–`TASK-20`, `8` tasks):**
  - `TASK-13`: Realistic high-detail 7-layer skin GLB + baked `1024×1024` PBR + SSS-sheen shaders + warm clinical light (`blender-mcp`).
  - `TASK-14`: Sculpted animated 3D VR hands (`vr_hand_{left,right}.glb`) replacing box controllers + optional Quest 3 bare-hand tracking (`blender-mcp` + `godot-ai`).
  - `TASK-15`: Audio pause-on-far / resume-on-return, zero repeating `step_back` spam, smooth volume fades & seekable transport APIs.
  - `TASK-16`: Overflow-free scrollable `ControllerInfoPanel` + desktop `HUD/InfoCard` with full verbatim narrator speech, seek bar (`-5s / Play-Pause / +5s / scrub`), `Shloka | Narration` chips, live-highlighted auto-scroll transcript (using design skills).
  - `TASK-17`: Locked *Kala*-only highlight & picking on Scenes `05`–`11`, Scene `03`/`12` hover info pill, smooth frame-rate-independent lerp animations everywhere.
  - `TASK-18`: `0.5 m` side-trigger (`grip`/`grip_click`) 360° grab, move, rotate & two-hand scale (`0.55×`–`2.4×`), proximity grab halo, release lerp/slerp return (cancelable on re-grab), `Reset Pose` button, desktop fallback.
  - `TASK-19`: Design-skills layout polish pass (`ShlokaScrollPanel` padding, `ChapterControls` height, `InfoCard` clearance), full `tests/test_v110_features.gd` + `tests/test_twacha_all_scenes.gd`, Vulkan Mobile captures, and verified Quest 3 `v1.1.0` APK (`versionCode=6`).
  - `TASK-20`: Docs (`README.md`, `CHANGELOG.md`, Obsidian logs), `git push origin main`, tag `v1.1.0`, and publish GitHub Release `v1.1.0` with APK.
- **Total Tasks in `.agent/tasks.json`:** `20` (`12` complete from `v1.0.0`, `8` pending for `v1.1.0`).
