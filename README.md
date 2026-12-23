# Twacha-Shareera

A Godot 4.7 VR anatomy exploration experience built for **Meta Quest 3** (OpenXR, Mobile renderer) with automatic desktop fallback controls. The project focuses on studying *Twacha Sharir* (the seven layers of skin) in a calm, distraction-free dark chamber with a floating illuminated human model.

See [CHANGELOG.md](CHANGELOG.md) for version history and release notes. Latest APK downloads are on the [GitHub Releases](https://github.com/Madboy11/twacha-shareera/releases) page.

## Current Features (v0.3.0)

- **Cinematic Proximity Floating Body** ([floating_body.tscn](scenes/components/floating_body.tscn), [floating_body.gd](scripts/floating_body.gd))
  - Uses `res://assests/models/human.glb` normalized to real-world adult scale (`1.80 m` tall, scaled by `0.01`).
  - Five-state choreography (`FAR`, `TURN_TO_PLAYER`, `DESCEND`, `NEAR_STUDY`, `ASCEND`) with hysteresis (`enter_radius = 2.45 m`, `exit_radius = 3.25 m`):
    - **Far (`> 3.25 m`):** Floats high (`0.68 m`) at `1.18×` showcase scale, holding its last facing direction. No labels visible.
    - **Approaching from another angle:** Rotates smoothly on Y **first** (smootherstep, `0.24–0.56 s`) to face the player while staying high.
    - **Descent:** Drops briskly (`0.40 s`, ease-out quart) down to `0.14 m` / `1.00×` adult study scale.
    - **Near study:** Smoothly turns its face to follow the player as they orbit 360° around the body.
    - **Leaving (`> 3.25 m`):** Collapses labels immediately, pauses `0.14 s`, then rises smoothly (`0.65 s`, smootherstep) back to showcase height.
  - Sculpted 3-point `SpotLight3D` rig (warm key, cool fill, cyan-blue rim) that orbits with the body so lighting stays consistent from every angle.
- **Proximity-Gated, Orbiting Chapter Labels** ([body_labels.tscn](scenes/components/body_labels.tscn), [body_labels.gd](scripts/body_labels.gd), [scene_catalog.gd](scripts/scene_catalog.gd))
  - 12 *Twacha Sharir* chapters in two curved columns (6 left, 6 right) with `"TWACHA SHARIR / Seven Layers of Skin"` header, single-draw-call connector lines, and gold active indicator.
  - Hidden and non-clickable until `FloatingBody` finishes descending (`settled_near`), then bloom open with staggered outward slide + fade (`0.30 s` ease-out quart, `28 ms` row stagger). Both labels and connector lines orbit cleanly with the body so chapters 1–6 stay on your left and 7–12 on your right.
  - Point with a VR controller laser and pull **Trigger** (or click with the mouse on desktop) to switch to available scenes or preview upcoming chapters on the info panel.
- **Left-Controller Scene Info Panel** ([controller_info_panel.tscn](scenes/components/controller_info_panel.tscn), [controller_info_panel.gd](scripts/controller_info_panel.gd))
  - Angled 3D slate mounted on `LeftController` displaying the active/previewed scene's status, number, title, subtitle, and summary.
  - Toggle open/closed anytime with the left controller **Menu** button (`menu_button`). Desktop fallback displays a matching bottom-right card toggled with `Tab`, `I`, or `M`.
- **Radially Fading Blue Mesh Floor** ([blue_mesh_floor.gdshader](shaders/blue_mesh_floor.gdshader))
  - Unshaded, Mobile-friendly anti-aliased (`fwidth()`) electric-blue grid (`1.0 m` major lines, `0.25 m` minor lines, node dots, subtle center pool) fading smoothly into darkness at `10.0 m`.
  - Reactive cyan boundary ring at `walk_radius = 7.071 m` (`1 / √2 × R`), maintaining an exact **`2 : 1` area ratio** (`314.16 m²` visible mesh : `157.08 m²` playable area).
- **OpenXR VR Rig + Desktop Fallback** ([vr_rig.tscn](scenes/components/vr_rig.tscn), [vr_rig.gd](scripts/vr_rig.gd))
  - Head (`XRCamera3D`) XZ clamping inside `[0.75 m, 7.071 m]`, Stage reference space, High dynamic foveation, multiview shaders, ETC2/ASTC texture compression, and silent desktop fallback (`startup_alert = false`).

## Controls

| Action | VR (OpenXR / Quest Touch) | Desktop Fallback |
| :--- | :--- | :--- |
| Move (head-relative, clamped to `7.071 m` / `0.75 m` keepout) | Left thumbstick (with edge haptic) | `WASD` / Arrow keys |
| Turn | Right thumbstick X (`30°` snap turn around head position) | Click empty space or right-drag mouse (`Esc` releases) |
| Point at chapter label | Either controller laser ray (hover haptic) | Mouse cursor (or center reticle when captured) |
| Select chapter label | Either **Trigger** (`trigger_click`) | Left-click while hovering label |
| Open / close scene info panel | Left controller **Menu** button (`menu_button`) | `Tab` / `I` / `M` |
| Recenter to spawn facing body | Right thumbstick click (`primary_click`) | `R` |

## Project Structure

```text
├── assests/models/human.glb                # Source rigged human 3D model (original folder spelling)
├── CHANGELOG.md                            # Release history and changes catalog
├── export_presets.cfg                      # Meta Quest 3 Android Gradle export preset
├── openxr_action_map.tres                  # Godot 4.7 OpenXR action map (includes Meta Touch)
├── project.godot                           # Godot 4.7 config (Mobile renderer, Jolt, OpenXR, layer 5 "ui")
├── scenes/
│   ├── main.tscn                           # Main chamber scene
│   └── components/
│       ├── floating_body.tscn              # Scale-normalized wrapper for human.glb
│       ├── body_labels.tscn                # 12 curved chapter selector labels + header + connectors
│       ├── controller_info_panel.tscn      # Left-controller 3D scene info panel
│       └── vr_rig.tscn                     # XROrigin3D rig with controllers, rays, and panel mount
├── scripts/
│   ├── main_scene.gd                       # Syncs floor, rig, lights, labels, and info panel state
│   ├── scene_catalog.gd                    # Shared catalog of the 12 Twacha Sharir chapters/scenes
│   ├── floating_body.gd                    # Vertical-only float + proximity height/scale response
│   ├── body_labels.gd                      # Dynamic label layout, billboards, connectors, states
│   ├── controller_info_panel.gd            # 3D info panel data binding & animated toggle
│   └── vr_rig.gd                           # OpenXR init, locomotion, snap turn, rays, Menu toggle, fallback
├── shaders/
│   └── blue_mesh_floor.gdshader            # Radial-faded blue grid mesh with reactive boundary ring
└── addons/godot_ai/                        # Godot AI editor plugin (enabled in project.godot)
```

## Tech Stack

- **Engine:** Godot `4.7.2.stable.mono` (typed GDScript 2.0)
- **Renderer:** Mobile (`Vulkan`), AgX tonemapper, subtle HDR glow
- **Physics:** Jolt Physics
- **XR:** OpenXR + `godot_openxr_vendors` `5.2.1-stable` (Meta Quest 3 target, `Stage` space, High dynamic foveation)

## Running Locally & Exporting for Quest 3

### Desktop Preview
1. Open the project in **Godot 4.7.2** and press **Play** (or run `godot --path .`).
2. Without an OpenXR runtime, Godot starts silently in desktop fallback mode.

### Building the Meta Quest 3 APK
1. Install **Godot 4.7.2 export templates** matching your editor build (`4.7.2.stable.mono`).
2. Download and extract **`godotopenxrvendorsaddon.zip` (`5.2.1-stable`)** from [GodotVR/godot_openxr_vendors](https://github.com/GodotVR/godot_openxr_vendors/releases) into `addons/godotopenxrvendors/` (ignored by Git to keep the repo small).
3. Install the Android build template into `android/build/` and ensure `android/build/.gdignore` exists so Godot does not scan duplicate `plugin.gdextension` files or `res/` assets.
4. Configure Android SDK, JDK 17/21 LTS, and debug keystore in **Editor Settings → Export → Android**.
5. Export the **`Meta Quest 3`** preset from [export_presets.cfg](export_presets.cfg).

## Development Notes

- **Asset directory spelling:** The model lives at `res://assests/models/human.glb` (`assests`, not `assets`) and is referenced directly as-is.
- **Model triangle budget:** `human.glb` contains **79,716 triangles** (`50,568` body + `29,148` eyes/teeth). Decimating closer to 15k–35k tris is recommended before shipping full scenes on standalone Quest 3.
- **Zone ratio:** Controlled from `Main` (`visible_mesh_radius = 10.0`, `walk_radius_ratio = 0.70710678`, `fade_start_ratio = 0.72`).

## Credits

- **Human 3D Model (`assests/models/human.glb`):** *human* by [kaytech429](https://sketchfab.com/kaytech429) on [Sketchfab](https://sketchfab.com/3d-models/human-437f3f1507fd45c39492d39d2a44f010), licensed under **CC-BY-4.0** (http://creativecommons.org/licenses/by/4.0/).
