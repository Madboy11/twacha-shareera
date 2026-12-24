# Changelog

All notable changes to **Twacha-Shareera** are documented in this file.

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
