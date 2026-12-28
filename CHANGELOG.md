# Changelog

All notable changes to **Twacha-Shareera** are documented in this file.

## [1.1.0] - 2026-12-28

Major realism, comfort, audio-transport, and VR hand-interaction upgrade across Milestones M4–M5 (preserving all 12 verbatim scenes from `docs/VR Script 17- NOV-2026.pdf`, immediate clinical images, and zero AssetForge).

### Added
- **High-Detail v2 7-Layer Skin Block & SSS-Sheen Shaders (`TASK-13`):**
  - Rebuilt `assests/models/generated/skin_layers_block.glb` (**`37,664 / 42,000` tris**, `19` materials, `14.9 MB`) and `tools/blender_src/skin_layers_block.blend` via `tools/blender/build_skin_layers_block_v2.py` with rounded-corner undulating dermal papillae slabs, micro-beveled rims, epidermal pore dimples, 18 curved hairs + 6 cutaway follicles/sheaths/arrector pili, multi-lobed sebaceous acini, knotted eccrine sweat glands + helical ducts, hairpin capillary loops, myelinated nerve plexus + Meissner/Pacinian corpuscles, packed multi-scale adipose lobules + fibrous septa, and rounded muscle fascicles + fascia.
  - Added packed `1024×1024` PBR albedo/normal/roughness + AO maps (`512×512` adipose/muscle) with Godot ORM sidecars.
  - Upgraded `shaders/skin_layer_opaque.gdshader` (AO, wrap-diffuse, warm subsurface terminator scatter, coat sheen), `shaders/skin_layer_focus.gdshader`, and warm clinical inspection lighting in `scripts/main_scene.gd` (`<= 7` active `Light3D`s).
- **Sculpted 3D VR Hands & Optional Quest 3 Bare-Hand Tracking (`TASK-14`):**
  - Authored `tools/blender/build_vr_hands.py`, `tools/blender_src/vr_hands.blend`, `assests/models/generated/vr_hand_left.glb`, and `vr_hand_right.glb` (**`3,192 / 4,000` tris** each, `15` finger joint pivots, cyan optical wrist cuff, `512×512` PBR maps), replacing boxy `BoxMesh` controllers via `scripts/vr_hand_visual.gd`.
  - Enabled optional Quest 3 bare-hand tracking (`meta_xr_features/hand_tracking=1` in `export_presets.cfg`, `OpenXR` extensions in `project.godot`, runtime-guarded `XRNode3D -> OpenXRFbHandTrackingMesh -> XRHandModifier3D` in `scripts/vr_rig.gd`).
- **Pause-on-Far / Resume-on-Near Audio & Seekable Transport (`TASK-15` + Steering):**
  - Upgraded `scripts/audio_director.gd` with smooth linear per-player fade-out/fade-in (`0.18 s` / `0.16 s`), exact stopped-position resume, zero repeating `step_back` / `leave_near` voice prompts, once-per-session `approach_body`, manual-vs-distance pause isolation, and seekable transport API (`pause_voice`, `resume_voice`, `toggle_play_pause`, `seek_voice`, `skip_voice`, `jump_to_channel`, `get_active_transcript_segments`, `get_active_segment_index`).
  - Expanded narration play/stop distances by **`+1.0 m`**: `SkinLayerBlock` `near_enter_distance = 2.65 m` / `near_exit_distance = 3.05 m`, and `FloatingBody` separate `narration_enter_radius = 3.55 m` / `narration_exit_radius = 4.35 m` (`narration_entered` / `narration_exited` signals) so body descent choreography (`2.55 / 3.35 m`) stays intact.
- **Scrollable Info Panels with Live Transcript & Seek Bar (`TASK-16`):**
  - Added shared `scripts/transcript_slate_view.gd` (`TranscriptSlateView`) powering both the opaque `920×680` VR wrist slate (`scenes/components/controller_info_panel.tscn`, `scripts/controller_info_panel.gd`) and the docked/expandable desktop `HUD/InfoCard` (`scripts/desktop_info_card.gd`): Summary + verbatim Devanagari Shloka + **FULL verbatim narrator speech**, live active-line highlight + exponential lerp auto-scroll, calm distance-pause badge, seekable `HSlider`, `-5s` / `Play-Pause` / `+5s`, `Shloka | Narration` jump chips, VR `Up`/`Dn` + right-stick-Y scroll, and desktop `More`/`Less`.
- **Locked Active-*Kala* Picking, Hover Info Pill & Smooth Lerp Everywhere (`TASK-17`):**
  - Scenes `05`–`11` lock selection/hover strictly to the active chapter's `focus_layer_index` (other 6 slabs/tags move to `collision_layer = 0` and mute visually); Scenes `03` and `12` retain full 7-layer picking with a floating opaque `HoverInfoPill` (`"Layer N/7 • Vrihi • N diseases"`).
  - Replaced snaps/harsh tweens with frame-rate-independent exponential smoothing (`1.0 - exp(-k * delta)`) across skin layers, forceps, tags, hover pill, galleries, controls, summary table, scroll panel, hand curls, audio fades, chamber lights, and grab return.
- **`0.50 m` Near Side-Trigger 360° Grab, Active-Layer-Only Mode & Lerp Return (`TASK-18` + Steering):**
  - Added `shaders/grab_halo.gdshader` + single-draw-call `GrabHalo` corner frame (cyan proximity within `0.50 m`, emerald when held), OpenXR `grip`/`grip_click` hysteresis (`0.72` / `0.45`) + bare-hand pinch fallback (`0.028 / 0.045 m`), two-hand scale clamp (`0.55×`–`2.40×`), `Reset [0]` (`KEY_0`) dock button, and desktop fallback (`Shift + Left-Drag` / `Shift + Ctrl + Left-Drag` / wheel scale).
  - On unlocked Scenes `03` and `12`, grab moves/rotates/scales the whole skin block. On locked Scenes `05`–`11`, grab moves/rotates/scales **only the active *Kala* layer** (hiding its forceps cleanly and tracking its leader line) while the other 6 ghosted layers remain stationary. Releasing smoothly lerps/slerps back to rest/exploded pose (immediately cancelable on re-grab).
- **Layout Polish, Test Suites & Quest 3 `v1.1.0` APK (`TASK-19` + Steering):**
  - Polished spacing/contrast across `ShlokaScrollPanel`, `DiseaseGalleryPanel`, Scene 02/03/layer_focus clearances, `ChapterControls` (`y=0.91, z=1.00`), `SubtitleBar3D` (`y=1.10, z=0.94`), and `HUD/HintLabel`.
  - Verified headless suites: `test_twacha_all_scenes.gd` (`444 passed, 0 failed`), `test_v110_features.gd` (`348 passed, 0 failed`), `test_task18_grab_and_return.gd` (`84 passed, 0 failed`), `test_task15_audio_v110.gd` (`111 passed, 0 failed`), `test_task17_locked_kala_and_lerp.gd` (`392 passed, 0 failed`), `test_task8_scenes_01_04.gd` (`40 passed, 0 failed`), `test_task5_components.gd` (`49 passed, 0 failed`), plus Vulkan Mobile PNG inspection (including `STEER-ch09_active_layer_grab.png`).
  - Rebuilt & verified `build/android/twacha-shareera-quest3-v1.1.0.apk`: `150M` (`156,902,110` bytes), `com.twachashareera.vr`, `versionCode=6`, `versionName="1.1.0"`, `arm64-v8a`, `minSdkVersion=29`, `targetSdkVersion=36`, APK Signature Scheme v2 `Verifies` (cert SHA-256 `fc129bf496600e76f40090c4afcc7388cdc40e6851a17d97396381d2821f4cb7`), file SHA-256 `3227f24b4d25af1f58dd111fb084290c56230df5f524542174c9fb8ec6aa7f79`, `951` `assets/` entries, zero forbidden leaks.

## [1.0.0] - 2026-12-28

Complete 12-scene *Twacha Sharir* VR learning module built across Milestones M1–M3 from `docs/VR Script 17- NOV-2026.pdf` (verbatim content preserved with zero silent edits; no AssetForge used).

### Added
- **PDF Assets, Verbatim Chapter Data & Director (M1):**
  - Extracted and trimmed **30 clinical disease PNGs** across all 7 skin layers (`assests/textures/diseases/<layer_id>/`) plus `assests/textures/pdf_refs/scene03_sanskrit_scroll.png` (`data/disease_media.json`, `data/chapters_source_verbatim.json`).
  - Added `scripts/data/chapter_data.gd` (`ChapterData` Resource), `tools/generate_chapters_tres.py`, and generated all 12 `data/chapters/01_welcome.tres` .. `12_summary.tres` resources with verbatim text, disease media pairings, 8 reactive cue keys per chapter, and reserved shloka/narration audio paths.
  - Added `scripts/progress_store.gd` (versioned atomic temp + `.bak` + rename on `user://progress.cfg` with safe recovery) and `scripts/chapter_director.gd` (persistent zero-reload navigation, visited tracking, per-event cooldowns).
- **Blender 5.3.1 Procedural 3D Hero Assets (M1):**
  - Reproducible headless `bpy` scripts under `tools/blender/` (`qa_audit_and_export.py` + asset builders, `.gdignore`d from Godot) exporting `.blend` sources to `tools/blender_src/` and `+Y Up` GLBs to `assests/models/generated/` (`tools/blender/qa_report.json` `ALL_PASSED=True`):
    - `skin_layers_block.glb` (`23,814 / 25,000` tris, `15` materials, 7 anatomical slabs + follicles, glands, vessels, nerves, adipose, muscle base)
    - `surgical_forceps.glb` (`792 / 3,000` tris, pinch-tip pivot)
    - `vrihi_grain.glb` (`1,872 / 4,000` tris, exact linear vertical UV mapping)
    - `kshira_santana.glb` (`6,888 / 8,000` tris, *kadhai* vessel + milk + 3 *santanika* sheets)
- **HarfBuzz Devanagari Shaping & Reusable UI/3D Components (M1):**
  - Bundled **8 SIL OFL Noto TTFs** (`NotoSerifDevanagari`, `NotoSansDevanagariUI`, `NotoSerif`, `NotoSans` in Regular/Bold) in `assests/fonts/` for deterministic cross-platform `FontVariation` fallback chains.
  - `ShlokaScrollPanel` (`scenes/components/shloka_scroll_panel.tscn`, `scripts/shloka_scroll_panel.gd`): opaque `SubViewport` + HarfBuzz rendering eliminating `Label3D` shirorekha splits in compact card and wide scroll modes.
  - `SkinLayerBlock` (`scenes/components/skin_layer_block.tscn`, `scripts/skin_layer_block.gd`) + `VrihiDisplay` (`scenes/components/vrihi_display.tscn`, `scripts/vrihi_display.gd`) + Mobile Vulkan shaders (`skin_layer_focus.gdshader`, `skin_layer_opaque.gdshader`, `vrihi_division.gdshader` with `1.0 - UV.y` glTF V-flip handling).
  - `DiseaseGalleryPanel` (`scenes/components/disease_gallery_panel.tscn`, `scripts/disease_gallery_panel.gd`): immediate unblurred display of 1–6 clinical photos per chapter with aspect-preserving framing and click-to-zoom modal.
  - `ChapterControls` (`scenes/components/chapter_controls.tscn`, `scripts/chapter_controls.gd`): VR layer-5 (`"ui"`) dock (`‹ Prev`, `Hub`, `Next ›`, `Explode`/`Assemble`, slider, `Rot -`/`+`, `Replay`, `Audio ON`/`MUTED`) and desktop shortcuts (`P/H/N/E/M/Space/[/]`).
  - `SummaryTablePanel` (`scenes/components/summary_table_panel.tscn`, `scripts/summary_table_panel.gd`): opaque `1440×820` `SubViewport` table with all 7 verbatim rows, glowing active-row sync, and click-to-jump hitboxes.
- **Replaceable Shloka Audio & Reactive AudioDirector (M1):**
  - Authored `tools/audio/generate_audio.py` generating **33 OGG Vorbis clips (`3.777 MB`, `480.69 s`)** and `data/audio_manifest.json`: 9 replaceable Sanskrit shlokas (`hi-IN-MadhurNeural`), 12 verbatim English narrations (`en-IN-NeerjaExpressiveNeural`), 8 reactive cues, 3 UI SFX, and 1 looping 12 s ambience bed. All 29 voice clips mastered via two-pass FFmpeg EBU R128 `loudnorm` (`-14.45` to `-13.96 LUFS`, `-2.25` to `-1.13 dBTP`).
  - Added `default_bus_layout.tres` (`Master` hard limiter `-1.0 dB`, `Ambience` sidechain-ducked by `Voice`, `SFX`, `Voice`) and `scripts/audio_director.gd` (`.ogg`/`.wav` drop-in replacement, shloka protection, narration pause/resume, cooldown gating).
- **All 12 Scenes Wired Inside Persistent Main Scene (M2):**
  - Scenes `01`–`04`: `FloatingBody` hub with emerald visited dots, `KshiraSantanaProp` animation, wide `ShlokaScrollPanel` + `StationTextBoard` (`1..7` strip & `Vrihi = Rice Grain` vector arrow flow card), `SubtitleBar3D`, and `--chapter=` / `--near` CLI flags.
  - Scenes `05`–`08`: `Avabhasini` (`1/18`, forceps peel, verbatim `Next Laye`), `Lohita` (`1/16`), `Shweta` (`1/12`, verbatim `one-twelveth` / `Mashak`), `Tamra` (`1/8`, copper highlight, verbatim `नामS`), with 15 immediate clinical photos.
  - Scenes `09`–`12`: `Vedini` (`1/5`, nerve shimmer), `Rohini` (`1 Vrihi`, forceps peel, verbatim animation note card), `Mamsadhara` (`2 Vrihi`, stacked dual grains), and `Summary` (7-layer looping sequential gold light-up + clickable `SummaryTablePanel`).
- **Full 12-Scene E2E Suite & Slim Quest 3 Export (M3):**
  - Added `tests/test_twacha_all_scenes.gd` (`443 passed, 0 failed`, exit code `0`, zero `ObjectDB`/resource leaks) alongside component tests `tests/test_task{4..10}_*.gd`.
  - Updated `export_presets.cfg` (`versionName="1.0.0"`, `versionCode=5`, `exclude_filter` stripping `.agent/*`, `docs/*`, `tools/*`, `tests/*`, `*.blend*`, 22 unused `pdf_refs/`, and unused raw models while keeping `scene03_sanskrit_scroll.png`).
  - Built and verified `build/android/twacha-shareera-quest3-v1.0.0.apk` (gitignored, not pushed): `138M` (`144,009,579 bytes`), `com.twachashareera.vr`, `arm64-v8a`, `minSdkVersion=29`, `targetSdkVersion=36`, APK Signature Scheme v2 `Verifies` (cert SHA-256 `fc129bf496600e76f40090c4afcc7388cdc40e6851a17d97396381d2821f4cb7`, matching `v0.4.0`), file SHA-256 `a9484a32f02045b9730168e12d30f59387532fa2e28a2124cca946a10f56626d`, `858` `assets/` entries, zero forbidden files.

### Changed
- Reconciled `KEY_M` (Mute audio) vs `Tab` / `I` (Info panel toggle) in `scripts/vr_rig.gd` and `scripts/main_scene.gd`; kept `v0.4.0` room/obstacle/body-keepout collision bounds intact.
- Tuned `project.godot` defaults to `1280×720`, `msaa_3d=1`, `import_etc2_astc=true`, `foveation_level=3`, `foveation_dynamic=true`, and registered `default_bus_layout.tres`.
- Updated `README.md` with all 12 scenes, drop-in shloka audio replacement guide, Blender rebuild commands, SIL OFL font credits, Quest 3 QA checklist, and verbatim PDF discrepancy notes.

---

## [0.4.0] - 2026-12-24

### Added
- **Enclosed 3D Anatomy Lab Environment** (`scenes/components/lab_environment.tscn`, `scripts/lab_environment.gd`):
  - Full `10.0 × 9.6 × 3.8 m` lab interior with dado wainscoting, stainless rails, pilasters, cyan ceiling cove lighting, upper wall cabinets, three bay-centered wall plaques (`ANATOMY SUITE 01`, `SAPTA TWACHA`, `CLINICAL STATION`), and a rear airlock double door behind spawn.
  - Furnished tables and props across three walls: L-shaped chemistry bench (`ChemBench_L`), rolling whiteboard with a *Sapta Twacha* (*Vrihi Pramana*) chart, solid enclosed double-basin sink counter (`SinkCounter_BackRight`), skeleton display on a glowing pedestal (`optimized/skeleton_opt.glb`), autopsy dissection bay (`autopsy_lab_-_assets.glb`), green rolling privacy screen, and side tables with microscopes, glassware, bunsen burners, metal trays, syringes, folders, organizers, and clipboards (`optimized/clipboard_opt.glb`).
- **Open Experiment Chamber (No Glass Cylinder)**:
  - Custom shaders `shaders/chamber_ring.gdshader` and `shaders/chamber_beam.gdshader` render glowing circular emitter rings at bottom and top paired with soft translucent vertical light curtains that pulse with body choreography.
  - Custom `shaders/lab_floor.gdshader` adds a tiled dark slate floor with cyan seams, reactive chamber pool, and player proximity halo.
- **Full-Lab Walkable Space & Obstacle Collision** (`scripts/vr_rig.gd`):
  - Replaced the old circular invisible boundary with room-perimeter clamping and 2-pass circle-vs-AABB push-out across `9` furniture obstacle boxes (`head_collision_radius = 0.28 m`) plus a `0.78 m` inner body keepout circle.
- **Optimized Decimated Copies**: Added `assests/models/optimized/skeleton_opt.glb` (`21,980` tris, down from `401k`) and `assests/models/optimized/clipboard_opt.glb` (`4,997` tris, down from `62k`) while leaving originals untouched.

### Changed
- Upgraded `scripts/floating_body.gd` choreography (`enter_radius = 2.55 m`, `exit_radius = 3.35 m`): multi-harmonic organic bob, subtle breathing scale, quintic smootherstep turn with `+0.042 m` mid-turn anticipation lift and subtle Z banking (`±2.4°`), 3-part descend overshoot curve (`0.56 s`), critically damped angular tracking spring (`follow_spring_omega = 6.8`), and `energy_pulse_changed` driving chamber rings and floor light.
- Tuned PBR metallic/roughness overrides on `DissectionTable_2048` / `MedicalLight_1024`, `chemistry_lab_table.glb`, and `lab_glassware.glb` (plus hid its stray wood floor plane `Plane_1`), self-lit the matte whiteboard face, and balanced 7 lights (`CeilingAmbientLight`, `BackBenchWash`, `RearRoomFill`, `BottomRingLight`, and 3-point body spotlights) for clean Quest 3 Mobile rendering without glare.
- Updated `export_presets.cfg` to `0.4.0` (`versionCode 4`) and excluded unused raw `skeleton.glb`, `document_clipboard_with_pen.glb` (+ extracted PNGs), `Medical table.fbx`, and `Op.fbx` from the APK.
- Updated `README.md` with lab documentation and CC-BY-4.0 Sketchfab attribution for all 15 models.

---

## [0.3.0] - 2026-12-23

### Added
- **Cinematic 2-Stage Body Choreography** (`scripts/floating_body.gd`): Implemented a 5-state proximity machine (`FAR`, `TURN_TO_PLAYER`, `DESCEND`, `NEAR_STUDY`, `ASCEND`) with hysteresis (`enter_radius = 2.45 m`, `exit_radius = 3.25 m`).
  - When the player is far and walks around to a different side, the body holds its facing direction until the player approaches.
  - On approach while facing away (`> 6°`), the body **turns smoothly first** (smootherstep curve, `0.24–0.56 s` scaled by angle) while staying elevated at showcase height (`0.68 m`, `1.18×` scale).
  - Once facing the player, the body executes a **fast cinematic descent** (`0.40 s`, ease-out quart curve `1 - (1 - u)^4`) down to study height (`0.14 m`, `1.00×` adult scale).
  - On exit beyond `3.25 m`, the body waits briefly (`0.14 s`) for labels to collapse, then ascends smoothly (`0.65 s`, smootherstep) back to showcase pose.
- **Proximity-Gated, Orbiting Chapter Labels** (`scripts/body_labels.gd`, `scripts/main_scene.gd`):
  - Labels and the `"TWACHA SHARIR"` header are now **completely hidden and non-clickable** (`collision_layer = 0`, `monitorable = false`) when far away or during turn/descent.
  - After `FloatingBody.settled_near` fires, labels reveal with a staggered outward slide, scale, and fade-in (`0.30 s` ease-out quart, `28 ms` row stagger from top to bottom) and re-enable layer `5` (`"ui"`) hit areas.
  - Leaving close range disables hit areas immediately and collapses/fades the labels in `0.18 s` (ease-in cubic).
- **360° Player Tracking (Body + Labels + Lighting)**:
  - In `NEAR_STUDY`, the body's face, the entire curved 12-label arc, the connector lines, and the 3-point spotlight rig smoothly orbit together on the Y axis to face the player from any angle while keeping sculpted warm key / cool fill / cyan rim lighting consistent.

### Changed
- Pulled initial spawn distance back to `z = 4.05 m` (`desktop_start_pitch_deg = 1.5°`) so the elevated showcase body fills the frame cleanly at launch with no labels until the player steps closer.
- Pulled the curved label arc slightly closer (`column_offset_x = 1.12 m`, `arc_forward_z = 0.36 m`, `row_top_y = 2.04 m`, `row_bottom_y = 0.74 m`) for better peripheral readability while staying `> 20 cm` clear of the outstretched fingertips.
- Updated Quest 3 APK version metadata to `0.3.0` (`versionCode 3`).

---

## [0.2.0] - 2026-12-23

### Added
- **Proximity Vertical Floating Body** (`scripts/floating_body.gd`): Locked all body rotation so the model always faces `+Z` and floats strictly vertically. Walking away smoothly raises the body (`0.65 m` height) and scales it slightly larger (`1.18×`); walking closer brings it down (`0.14 m` height) to true 1:1 adult human scale (`1.00×`).
- **Scene Catalog** (`scripts/scene_catalog.gd`): Shared data source listing all 12 *Twacha Sharir* chapters (`Welcome`, `Introduction to Twacha`, `Seven Layers`, `Vrihi Pramana`, `Avabhasini`, `Lohita`, `Shweta`, `Tamra`, `Vedini`, `Rohini`, `Mamsadhara`, `Summary`) with subtitles, summaries, and `scene_path` entries for level switching.
- **Interactive Chapter Labels Beside Body** (`scenes/components/body_labels.tscn`, `scripts/body_labels.gd`): Added 12 MSDF `Label3D` chapter panels arranged in two gentle curved columns (6 left, 6 right) with a `"TWACHA SHARIR / Seven Layers of Skin"` header, single-draw-call `ArrayMesh` connector lines, gold active indicator, and `"Coming soon"` styling for upcoming chapters. Labels sit on physics layer `5` (`"ui"`, bit `16`) and support VR laser hover/trigger selection as well as desktop mouse ray selection.
- **Left-Controller Scene Info Panel** (`scenes/components/controller_info_panel.tscn`, `scripts/controller_info_panel.gd`): Mounted a wrist-angled 3D `Label3D` information panel on `LeftController` showing the currently active or previewed scene's status, number, title, subtitle, and summary. Press the left controller **Menu** button (`menu_button`) to smoothly open or close it with haptic feedback. Added a matching desktop HUD card mirror (toggled with `Tab`, `I`, or `M`).
- **VR Pointer Raycasting & Haptics** (`scripts/vr_rig.gd`, `scenes/components/vr_rig.tscn`): Added `RayCast3D` UI pointers on both controllers (dynamic visual ray length synced to hit distance), hover haptics, confirm haptics, and dynamic spotlight aiming that tracks the body's vertical height and scale.
- **Physics Layer Name** (`project.godot`): Named 3D physics layer 5 as `"ui"`.
- **Android Quest 3 Export Preset** (`export_presets.cfg`): Committed the Meta Quest 3 Android Gradle export preset (`arm64-v8a`, OpenXR + Meta plugin, `com.twachashareera.vr`).

### Changed
- Removed body auto-rotation, manual Grip rotation, `A`/`X` rotate toggle, and `B` body reset bindings so the body remains purely vertical and stationary in facing direction.
- Replaced per-label SubViewport-style UI overhead with shared panel/accent/border meshes and MSDF `Label3D`s for sharp Quest 3 readability and low draw calls.
- Updated `blue_mesh_floor.gdshader` `ShaderMaterial` `render_priority` to `-10` and made `ControllerInfoPanel` background opaque with explicit `render_priority` ordering so the glowing floor grid never bleeds over labels and panel text stays sharp from every angle.

### Fixed
- Prevented Godot's scanner from registering a duplicate `plugin.gdextension` or importing `android/build/res/*.webp` files inside `android/build/` (added `android/build/.gdignore` and removed generated `.import`/`.uid` files inside `android/build/`), resolving duplicate-registration errors and exit crashes on desktop/headless runs.
- Updated Quest 3 APK version metadata to `0.2.0` (`versionCode 2`).

---

## [0.1.0] - 2026-12-23

### Added
- Initial floating human anatomy scene (`scenes/main.tscn`, `scenes/components/floating_body.tscn`) using `res://assests/models/human.glb` normalized to `1.80 m` (`0.01` scale) with 3-point spotlighting and dark void `WorldEnvironment` (AgX tonemapping, subtle HDR glow).
- Anti-aliased (`fwidth()`) electric-blue mesh floor shader (`shaders/blue_mesh_floor.gdshader`) with radial darkness fade (`10.0 m` visible radius / `314.16 m²`) and reactive cyan walkable boundary ring (`7.071 m` walk radius / `157.08 m²`, exact `2:1` mesh:playable area ratio).
- Dual-mode OpenXR VR rig (`scenes/components/vr_rig.tscn`, `scripts/vr_rig.gd`, `openxr_action_map.tres`) with head-clamped left-stick locomotion, head-pivoted `30°` right-stick snap turn, recenter, and automatic desktop fallback.
- Built and published first Quest 3 APK release (`v0.1.0`, `com.twachashareera.vr`, `arm64-v8a`, `minSdk 29`, `targetSdk 36`).
