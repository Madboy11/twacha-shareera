# Twacha-Shareera

A Godot 4.7 VR anatomy exploration experience built for **Meta Quest 3** (OpenXR, Mobile renderer) with automatic desktop fallback controls. The project focuses on studying *Twacha Sharir* (the seven layers of skin) inside an enclosed 3D anatomy lab featuring an open circular-light experiment chamber around the floating human model.

See [CHANGELOG.md](CHANGELOG.md) for version history and release notes. Latest APK downloads are on the [GitHub Releases](https://github.com/Madboy11/twacha-shareera/releases) page.

## Current Features (v0.4.0)

- **Enclosed 3D Anatomy Lab & Open Experiment Chamber** ([lab_environment.tscn](scenes/components/lab_environment.tscn), [lab_environment.gd](scripts/lab_environment.gd))
  - Full `10.0 × 9.6 × 3.8 m` room enclosed on all four sides with dado wainscoting, pilasters, cyan ceiling cove lighting, upper cabinets, wall plaques, and a rear airlock double door.
  - Three furnished lab walls featuring an L-shaped chemistry bench (`ChemBench_L`), rolling whiteboard with a *Sapta Twacha* (*Vrihi Pramana*) chart, recessed double-basin sink counter, skeleton display on a glowing pedestal (`skeleton_opt.glb`), autopsy dissection bay (`autopsy_lab_-_assets.glb`), green rolling privacy screen, and tabletop microscopes, glassware, bunsen burners, metal trays, syringes, folders, organizers, and clipboards (`clipboard_opt.glb`).
  - Open experiment chamber with **no glass cylinder**: circular glowing light rings at bottom and top ([chamber_ring.gdshader](shaders/chamber_ring.gdshader)) paired with soft translucent vertical light curtains ([chamber_beam.gdshader](shaders/chamber_beam.gdshader)) over a custom tiled floor ([lab_floor.gdshader](shaders/lab_floor.gdshader)).
- **Cinematic Proximity Floating Body** ([floating_body.tscn](scenes/components/floating_body.tscn), [floating_body.gd](scripts/floating_body.gd))
  - Uses `res://assests/models/human.glb` normalized to real-world adult scale (`1.80 m` tall, scaled by `0.01`).
  - Five-state choreography (`FAR`, `TURN_TO_PLAYER`, `DESCEND`, `NEAR_STUDY`, `ASCEND`) with hysteresis (`enter_radius = 2.55 m`, `exit_radius = 3.35 m`):
    - **Far (`> 3.35 m`):** Floats high (`0.68 m`) at `1.16×` showcase scale with gentle multi-harmonic bob and subtle breathing scale. No labels visible.
    - **Approaching from another angle:** Rotates smoothly on Y **first** (quintic smootherstep, `0.28–0.62 s`) with `+0.042 m` mid-turn anticipation lift and subtle banking (`±2.4°`).
    - **Descent:** 3-part cinematic curve (micro-anticipation lift → brisk drop → soft cushion overshoot settle in `0.56 s`) to `0.14 m` / `1.00×` adult study scale, pulsing the chamber rings and bottom light via `energy_pulse_changed`.
    - **Near study:** Tracks the player 360° using a critically damped analytical angular spring (`follow_spring_omega = 6.8`).
    - **Leaving (`> 3.35 m`):** Collapses labels immediately, pauses `0.16 s`, then rises smoothly (`0.72 s`, smootherstep) back to showcase height.
  - Sculpted 3-point `SpotLight3D` rig (warm key, cool fill, cyan-blue rim) orbiting with the body.
- **Proximity-Gated, Orbiting Chapter Labels** ([body_labels.tscn](scenes/components/body_labels.tscn), [body_labels.gd](scripts/body_labels.gd), [scene_catalog.gd](scripts/scene_catalog.gd))
  - 12 *Twacha Sharir* chapters in two curved columns (6 left, 6 right) with `"TWACHA SHARIR / Seven Layers of Skin"` header, single-draw-call connector lines, and gold active indicator.
  - Hidden and non-clickable until `FloatingBody` finishes descending (`settled_near`), then bloom open with staggered outward slide + fade (`0.30 s` ease-out quart, `28 ms` row stagger). Both labels and connector lines orbit cleanly with the body so chapters 1–6 stay on your left and 7–12 on your right.
  - Point with a VR controller laser and pull **Trigger** (or click with the mouse on desktop) to switch to available scenes or preview upcoming chapters on the info panel.
- **Left-Controller Scene Info Panel** ([controller_info_panel.tscn](scenes/components/controller_info_panel.tscn), [controller_info_panel.gd](scripts/controller_info_panel.gd))
  - Angled 3D slate mounted on `LeftController` displaying the active/previewed scene's status, number, title, subtitle, and summary.
  - Toggle open/closed anytime with the left controller **Menu** button (`menu_button`). Desktop fallback displays a matching bottom-right card toggled with `Tab`, `I`, or `M`.
- **Full-Lab Walkable Space & OpenXR VR Rig** ([vr_rig.tscn](scenes/components/vr_rig.tscn), [vr_rig.gd](scripts/vr_rig.gd))
  - Head (`XRCamera3D`) XZ clamping across the full `10.0 × 9.6 m` lab interior with 2-pass circle-vs-AABB push-out against `9` furniture obstacle rects (`head_collision_radius = 0.28 m`) and a `0.78 m` inner keepout around the body. Stage reference space, High dynamic foveation, multiview shaders, ETC2/ASTC texture compression, and silent desktop fallback (`startup_alert = false`).

## Controls

| Action | VR (OpenXR / Quest Touch) | Desktop Fallback |
| :--- | :--- | :--- |
| Move (head-relative across full lab, wall/table clamped) | Left thumbstick (with edge haptic) | `WASD` / Arrow keys |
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

- **Asset directory spelling:** Models live under `res://assests/models/` (`assests`, not `assets`) and are referenced directly as-is.
- **Optimized copies:** High-poly uploads keep untouched originals in `assests/models/`, while the lab scene uses decimated copies in `assests/models/optimized/` (`skeleton_opt.glb`: `21,980` tris, `clipboard_opt.glb`: `4,997` tris).
- **Model triangle budget:** `human.glb` contains **79,716 triangles** (`50,568` body + `29,148` eyes/teeth). Consider excluding raw `skeleton.glb` and `document_clipboard_with_pen.glb` in `export_presets.cfg` when building the next Quest 3 APK.

## Credits

All 3D models below are licensed under **CC-BY-4.0** (http://creativecommons.org/licenses/by/4.0/):

- **`human.glb`:** *human* by [kaytech429](https://sketchfab.com/kaytech429) — [Sketchfab](https://sketchfab.com/3d-models/human-437f3f1507fd45c39492d39d2a44f010)
- **`autopsy_lab_-_assets.glb`:** *Autopsy Lab - Assets* by [SeverDoes3D](https://sketchfab.com/SeverDoes3D) — [Sketchfab](https://sketchfab.com/3d-models/autopsy-lab-assets-5ceaaa4482a84774b9922366cfb228e7)
- **`bunsen_burner.glb`:** *Bunsen Burner* by [Dreamsoft Innovations Private Limited](https://sketchfab.com/dreamsoftin) — [Sketchfab](https://sketchfab.com/3d-models/bunsen-burner-5185e41b2beb48fa8f15ca3707f43e10)
- **`chemistry_lab_table.glb`:** *Chemistry Lab Table* by [Jawahar Yokesh](https://sketchfab.com/Jawahar_Yokesh) — [Sketchfab](https://sketchfab.com/3d-models/chemistry-lab-table-fc5951d8af674da4bf55aef0693ff1d0)
- **`document_clipboard_with_pen.glb` (`optimized/clipboard_opt.glb`):** *Document Clipboard with Pen* by [Kami Rapacz](https://sketchfab.com/kuroderuta) — [Sketchfab](https://sketchfab.com/3d-models/document-clipboard-with-pen-8650234a2e7949ca9fe9b4124e000d97)
- **`document_file_folder.glb`:** *Document File Folder* by [Kami Rapacz](https://sketchfab.com/kuroderuta) — [Sketchfab](https://sketchfab.com/3d-models/document-file-folder-11390179bba7462484d344e2fe22c703)
- **`document_letter_tray__documents_organizer.glb`:** *Document Letter Tray , Documents Organizer* by [YouniqueĪdeaStudio](https://sketchfab.com/sinnervoncrawsz) — [Sketchfab](https://sketchfab.com/3d-models/document-letter-tray-documents-organizer-f5c4c6638ea844fa936d43e60b83073f)
- **`kitchen_sink.glb`:** *Kitchen Sink* by [HippoStance](https://sketchfab.com/hippostance) — [Sketchfab](https://sketchfab.com/3d-models/kitchen-sink-504248ed68e3480a807aced6f002b2d5)
- **`lab_glassware.glb`:** *Lab Glassware* by [thelegokid4455](https://sketchfab.com/thelegokid4455) — [Sketchfab](https://sketchfab.com/3d-models/lab-glassware-18910c5df5134de784ed6811407e2a05)
- **`low_poly_whiteboard.glb`:** *Low Poly Whiteboard* by [tankop1](https://sketchfab.com/tankop1) — [Sketchfab](https://sketchfab.com/3d-models/low-poly-whiteboard-1cbf089ec4b741ad9d092d15db6d55ba)
- **`medical_syringe.glb`:** *Medical Syringe* by [Alexander Troianovskyi](https://sketchfab.com/AlexOlTroi) — [Sketchfab](https://sketchfab.com/3d-models/medical-syringe-22e711221a094a48a6ffe826d3fd6185)
- **`metal_tray.glb`:** *Metal Tray* by [Silver Shield](https://sketchfab.com/silvershieldassets) — [Sketchfab](https://sketchfab.com/3d-models/metal-tray-baf3242c524f4e4483d7f6df5f0d9848)
- **`microscope.glb`:** *Microscope* by [Eugen Vahrushin](https://sketchfab.com/eugen_vahrushin) — [Sketchfab](https://sketchfab.com/3d-models/microscope-9562226299a045bab13c3d66f8593208)
- **`skeleton.glb` (`optimized/skeleton_opt.glb`):** *Skeleton* by [Diego Luján García](https://sketchfab.com/diegoluga) — [Sketchfab](https://sketchfab.com/3d-models/skeleton-4de7b96a351a4a35b1b6e5415277ff07)
- **`the_screen_is_medical.glb`:** *The screen is medical* by [JSlyin](https://sketchfab.com/popovich.stanislav.01) — [Sketchfab](https://sketchfab.com/3d-models/the-screen-is-medical-0412d1af80ea40daaf465d9f47e19c32)
