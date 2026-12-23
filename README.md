# Twacha-Shareera

A Godot 4.7 VR anatomy exploration experience built for **Meta Quest 3** (OpenXR, Mobile renderer) with automatic desktop fallback controls. The project focuses on studying *Twacha Sharir* (the layers of skin) in a calm, distraction-free dark chamber with a floating illuminated human model.

## Current Features

- **Floating Illuminated Human Body** ([floating_body.tscn](scenes/components/floating_body.tscn), [floating_body.gd](scripts/floating_body.gd))
  - Uses `res://assests/models/human.glb` normalized to real-world adult scale (`1.80 m` tall, scaled by `0.01` to compensate for the model's `100×` FBX-to-glTF transform).
  - Gentle vertical hover bobbing, optional slow Y rotation, and runtime material roughness/eye tuning (leaves the source `.glb` unmodified).
  - Sculpted 3-point `SpotLight3D` rig (warm key, subtle cool fill, cyan-blue rim) against a near-black void `WorldEnvironment` with AgX tonemapping and subtle HDR glow.
- **Radially Fading Blue Mesh Floor** ([blue_mesh_floor.gdshader](shaders/blue_mesh_floor.gdshader))
  - Unshaded, Mobile-friendly anti-aliased (`fwidth()`) electric-blue grid (`1.0 m` major lines, `0.25 m` minor lines, node dots, subtle center pool).
  - Fades smoothly into darkness at `visible_mesh_radius = 10.0 m` (fade starts at `0.72 * R`, keeping the entire playable area crisp).
  - Draws a glowing cyan boundary ring at `walk_radius = 7.071 m` (`1 / √2 × R`) that brightens locally when the user approaches the edge.
  - Exact **`2 : 1` area ratio** between visible mesh area (`314.16 m²`) and playable area (`157.08 m²`).
- **OpenXR VR Rig + Desktop Fallback** ([vr_rig.tscn](scenes/components/vr_rig.tscn), [vr_rig.gd](scripts/vr_rig.gd))
  - Configured with Godot 4.7 OpenXR (`openxr_action_map.tres`, Stage reference space, High dynamic foveation, multiview shaders, ETC2/ASTC texture compression).
  - Roomscale and thumbstick locomotion clamp the **head (`XRCamera3D`) XZ position** inside `[0.75 m, 7.071 m]` so users cannot step outside the playable ring or clip into the body.
  - Automatically falls back to keyboard/mouse desktop mode when no OpenXR runtime is detected (`startup_alert = false`).

## Controls

| Action | VR (OpenXR / Quest Touch) | Desktop Fallback |
| :--- | :--- | :--- |
| Move (head-relative, clamped to `7.071 m` / `0.75 m` keepout) | Left thumbstick (with edge haptic) | `WASD` / Arrow keys |
| Turn | Right thumbstick X (`30°` snap turn around head position) | Click-capture or right-drag mouse (`Esc` releases) |
| Rotate body manually | Hold either **Grip** + sweep horizontally | — |
| Toggle body auto-rotation | **A** / **X** (`ax_button`) | `Space` |
| Reset body orientation & height | **B** (`by_button`) | `Shift + R` |
| Recenter to spawn facing body | Right thumbstick click (`primary_click`) | `R` |
| Pointer trigger hook (`primary_trigger_pressed` + haptic) | Either **Trigger** (`trigger_click`) | — |

## Project Structure

```text
├── assests/models/human.glb          # Source rigged human 3D model (kept at original folder spelling)
├── openxr_action_map.tres            # Default Godot 4.7 OpenXR action map (includes Oculus/Meta Touch)
├── project.godot                     # Godot 4.7 project config (Mobile renderer, Jolt Physics, OpenXR)
├── scenes/
│   ├── main.tscn                     # Main scene (environment, lighting, floor, body, VR rig, hint HUD)
│   └── components/
│       ├── floating_body.tscn        # Scale-normalized wrapper for human.glb
│       └── vr_rig.tscn               # XROrigin3D rig with XRCamera3D and left/right controllers
├── scripts/
│   ├── main_scene.gd                 # Syncs zone radius, shader uniforms, collider, rig bounds & signals
│   ├── floating_body.gd              # Bobbing, rotation, pose reset, runtime material tuning
│   └── vr_rig.gd                     # OpenXR init, controller input, haptics, desktop fallback
├── shaders/
│   └── blue_mesh_floor.gdshader      # Radial-faded blue grid mesh with reactive boundary ring
└── addons/godot_ai/                  # Godot AI editor plugin (enabled in project.godot)
```

## Tech Stack

- **Engine:** Godot `4.7.2.stable.mono` (typed GDScript 2.0)
- **Renderer:** Mobile (`Vulkan`), AgX tonemapper, subtle HDR glow
- **Physics:** Jolt Physics
- **XR:** OpenXR (Meta Quest 3 target, `Stage` reference space, High dynamic foveation)

## Running Locally

### Desktop Preview
1. Open the project in **Godot 4.7.2**.
2. Press **Play** (or run `godot --path .`).
3. If no OpenXR runtime is active on your machine, Godot starts silently in desktop fallback mode.

### Deploying to Meta Quest 3 (Android APK)
1. Enable **Developer Mode** on your Quest 3 via the **Meta Horizon** phone app (requires a free Meta Developer Organization at `developers.meta.com`), reboot the headset, and approve **Allow USB debugging?** over USB (`adb devices` should show `device`).
2. Install **Godot 4.7.2 export templates** (matching your editor build: `4.7.2.stable` or `4.7.2.stable.mono`).
3. Install the **Godot OpenXR Vendors** addon for Meta Quest loader/manifest support.
4. Configure Android SDK, JDK (17/21 LTS), and a debug keystore in **Editor → Editor Settings → Export → Android**.
5. Create an **Android** export preset (`arm64-v8a`, Gradle build, OpenXR enabled), export the APK, and install via `adb install -r <path-to-apk>`.

## Development Notes

- **Asset directory spelling:** The model currently lives at `res://assests/models/human.glb` (`assests`, not `assets`) and is referenced directly as-is.
- **Model triangle budget:** `human.glb` contains **79,716 triangles** (`50,568` body + `29,148` eyes/teeth). It runs easily on desktop GPUs, and decimating to ~15k–35k triangles is recommended before shipping full scenes on standalone Quest 3.
- **Zone ratio:** Adjust `visible_mesh_radius`, `walk_radius_ratio` (`0.70710678` for `2:1` area ratio), and `fade_start_ratio` on `Main` in the Inspector; the floor mesh, collider, shader, and player bounds all update from that single source of truth.

## Credits

- **Human 3D Model (`assests/models/human.glb`):** *human* by [kaytech429](https://sketchfab.com/kaytech429) on [Sketchfab](https://sketchfab.com/3d-models/human-437f3f1507fd45c39492d39d2a44f010), licensed under **CC-BY-4.0** (http://creativecommons.org/licenses/by/4.0/).
