# PRD — Twacha-Shareera `v1.1.0` Realism, Comfort & Control Upgrade

## Goal

Upgrade shipped **`v1.0.0`** (`5b48a35`) to **`v1.1.0`** (`versionCode=6`), fixing user-reported Quest 3 testing bugs and adding realistic Blender-sculpted skin anatomy, animated 3D VR hands (with optional bare-hand tracking), near-range 360° side-trigger grab manipulation, smooth lerp animations everywhere, and an overflow-free scrollable transcript panel with seekable audio.

## Confirmed Requirements (All 7 User Answers + Improvements A–G)

1. **Info Panel Overflow Fix + Full Narrator Speech + Seek Bar + Live Transcript Highlight:**
   - Replace unclipped `Label3D` `ControllerInfoPanel` with opaque HarfBuzz-safe `SubViewport` panel; upgrade desktop `HUD/InfoCard` with `ScrollContainer`.
   - Display Scene Summary + **full verbatim `narration_text`** + Shloka block with **zero overflow**.
   - Add seekable progress bar (`scrub`, `-5s`, `Play/Pause`, `+5s`, `Shloka | Narration` jump chips) and **live-highlighted, auto-scrolling transcript** synced to playback position.
2. **Pause-on-Far / Resume-on-Return Without Repeating Prompts:**
   - Walking far immediately **pauses** shloka/narration cleanly (faded out over `0.18 s`, position preserved) and stops repeating `"step_back"` / `"go near"` voice prompts.
   - Stepping back close **resumes** from the exact paused position (faded in over `0.16 s`). `approach_body` voice cue fires at most once per session (skipped silently when resuming).
3. **Realistic & Detailed 7-Layer Skin Model (`blender-mcp` `5.3.1`):**
   - Higher detail budget (`~36k–42k` tris, safe since `human.glb` is hidden in Scenes 03–12), organic undulating dermal papillae/rete ridges, rounded cutaway edges, baked `1024×1024` PBR albedo/normal/roughness/cavity maps per tissue, richer hair follicles + pore dimples + arrector pili, lobulated sebaceous glands, branched arterial/venous capillary loops, coiled eccrine sweat glands with vertical ducts, myelinated nerve arbors + Meissner/Pacinian corpuscles, tight multi-scale adipose lobules with fibrous septa, striated muscle fascicles + fascia.
   - Upgraded Godot shaders (normal mapping, wrap-diffuse/warm subsurface sheen, crisp ghost alpha sorting) + dedicated warm clinical inspection light on Scenes 03–12.
4. **Locked *Kala*-Only Highlight & Picking (Scenes 05–11):**
   - Only `chapter.focus_layer_index` highlights and accepts ray/click selection; the other 6 slabs and 6 tags have `collision_layer = 0`, muted styling, and are blocked in `pick_layer()` / `set_hovered_layer()`.
   - Scene 03 & Scene 12 keep all 7 layers interactive with a compact hover info pill (`Layer N/7 • Vrihi • N diseases`).
5. **Dual-Mode 3D VR Hands (Replacing Box Controllers):**
   - Sculpted left & right 3D VR hands (`vr_hand_left.glb`, `vr_hand_right.glb`, `<= 4k` tris each) built in `blender-mcp` with lerped finger curl driven by `trigger` and `grip`.
   - Enable optional Meta Quest 3 bare-hand tracking (`meta_xr_features/hand_tracking=1`, `OpenXRFbHandTrackingMesh` / `XRHandTracker` pinch-aim fallback via `godotopenxrvendors` `5.2.1-stable` when controllers are idle).
6. **`0.5 m` Near Side-Trigger Grab, 360° Rotate, Two-Hand Scale & Lerp Return:**
   - Either controller side trigger (`grip` / `grip_click`) grabs `SkinLayerBlock` within `0.5 m` of hand palm/tip (with soft glowing proximity halo + haptic tick).
   - One-hand grab: offset-preserved move + **full 360°** rotation (any axis).
   - Two-hand grab: distance ratio scales (`0.55×`–`2.4×`), midpoint moves, vector rotates **360°**.
   - On release: **smooth lerp/slerp return** to station home pose (cancelled immediately if re-grabbed mid-return). Auto-reset on chapter switch + `Reset Pose` button + desktop fallback (`Shift + Drag`, mouse wheel over block).
7. **Smooth Lerp Animations + Design-Skills Layout Polish:**
   - Frame-rate-independent lerp (`1.0 - exp(-k * delta)`) across explode, focus/ghost, forceps, tags, panels, zoom, hover, hand curls, audio fades, and grab return.
   - Apply `game-ui-ux`, `visual-hierarchy`, `readable-measure`, `color-system`, `typography-scale`, `spacing-system`, `animation-principles`, `game-feel` to eliminate `ShlokaScrollPanel` bottom crowding, clear `ChapterControls` off the bright floor ring, and keep `InfoCard` clear of `SHLOKA` pill.
8. **Release & Publish:**
   - Run full E2E regression + `v1.1.0` feature test suite, build & verify `build/android/twacha-shareera-quest3-v1.1.0.apk` (`versionName="1.1.0"`, `versionCode=6`), push `main` + tag `v1.1.0`, publish GitHub Release `v1.1.0`, update README/CHANGELOG/Obsidian logs.

## Non-Regression & Constraints

- Zero AssetForge usage (`af_*` banned).
- Preserve all PDF text verbatim (no silent edits).
- Immediate clinical photos (zero confirmation gate).
- Keep `addons/godot_ai/` dirty files and `docs/` unstaged.
- Never overwrite original Sketchfab models in `assests/models/`.
