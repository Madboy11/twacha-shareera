# Changelog

All notable changes to **Twacha-Shareera** are documented in this file.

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
