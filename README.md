<div align="center">

<img src="docs/media/twacha-hero.svg" alt="Twacha-Shareera — Interactive Meta Quest 3 VR Anatomy Experience" width="100%" />

[![Godot](https://img.shields.io/badge/Godot-4.7_OpenXR-22B8CF?style=for-the-badge&logo=godotengine&logoColor=white)](./project.godot)
[![Quest 3](https://img.shields.io/badge/Platform-Meta_Quest_3_%2B_Desktop-0B1B28?style=for-the-badge)](https://github.com/Madboy11/twacha-shareera/releases)
[![Chapters](https://img.shields.io/badge/Chapters-12_Interactive-E59F3E?style=for-the-badge)](./docs/media)

</div>

> **Educational Visualization Disclaimer:** *Twacha-Shareera* is an educational 3D/VR module illustrating Acharya Sushruta's seven layers of skin. It is **not** a medical device or clinical diagnostic tool. See [PRIVACY.md](./PRIVACY.md), [SECURITY.md](./SECURITY.md), and [CONTRIBUTING.md](./CONTRIBUTING.md).

## Visual Gallery (Real Godot Captures)

<table>
  <tr>
    <td><img src="docs/media/ch01-welcome.png" alt="Chapter 01 Welcome Lab" width="100%" /><br/><sub><b>Ch 01 — Persistent Anatomy Lab</b></sub></td>
    <td><img src="docs/media/ch03-skin-layers.png" alt="Chapter 03 Seven Skin Layers" width="100%" /><br/><sub><b>Ch 03 — 7-Layer Skin Block & Sanskrit Scroll</b></sub></td>
  </tr>
  <tr>
    <td><img src="docs/media/ch05-locked-kala.png" alt="Chapter 05 Locked Kala Focus" width="100%" /><br/><sub><b>Ch 05 — Locked <i>Kala</i> Layer Focus</b></sub></td>
    <td><img src="docs/media/vr-hands-info.png" alt="VR Hands & Wrist Slate" width="100%" /><br/><sub><b>VR Hands &amp; Live Transcript Slate</b></sub></td>
  </tr>
  <tr>
    <td><img src="docs/media/vr-grab-inspect.png" alt="360 Degree Side-Trigger Grab" width="100%" /><br/><sub><b>0.50 m Side-Trigger 360° Grab &amp; Inspect</b></sub></td>
    <td><img src="docs/media/ch12-summary.png" alt="Chapter 12 Summary" width="100%" /><br/><sub><b>Ch 12 — Full 7-Layer Summary</b></sub></td>
  </tr>
</table>

A Godot `4.7.2.stable.mono` VR anatomy exploration module built for **Meta Quest 3** (OpenXR, Mobile Vulkan renderer) with automatic desktop fallback controls. The experience teaches *Twacha Sharir* (the seven layers of skin described by Acharya Sushruta) across all **12 interactive chapters** inside an enclosed 3D anatomy lab featuring an open circular-light experiment chamber.

See [CHANGELOG.md](CHANGELOG.md) for version history and release notes. Published APK downloads (when pushed/released) appear on the [GitHub Releases](https://github.com/Madboy11/twacha-shareera/releases) page.

> **Latest Release (`v1.1.0`):** `build/android/twacha-shareera-quest3-v1.1.0.apk` (`versionCode=6`, `arm64-v8a`) — realistic v2 skin block, sculpted 3D VR hands + optional bare-hand tracking, `0.50 m` side-trigger 360° grab (active-layer-only on Scenes `05`–`11`), expanded narration pause/resume distance, locked *Kala* picking, and scrollable live-highlighted transcript with seek bar.

## Features (v1.1.0)

- **All 12 *Twacha Sharir* Scenes Inside a Persistent Anatomy Lab** ([main.tscn](scenes/main.tscn), [main_scene.gd](scripts/main_scene.gd), [chapter_director.gd](scripts/chapter_director.gd))
  - Zero-reload chapter switching across Scenes `01`–`12` backed by custom `ChapterData` `.tres` resources (`data/chapters/01_welcome.tres` .. `12_summary.tres`) and atomic `user://progress.cfg` persistence ([progress_store.gd](scripts/progress_store.gd)) with `.bak` recovery.
  - Enclosed `10.0 × 9.6 × 3.8 m` lab with dado wainscoting, pilasters, cyan ceiling cove lighting, upper cabinets, wall plaques, rear airlock door, L-shaped chemistry bench, rolling whiteboard, sink counter, skeleton pedestal (`skeleton_opt.glb`), autopsy bay, privacy screen, and lab props.
  - Open experiment chamber with no glass cylinder: reactive light rings ([chamber_ring.gdshader](shaders/chamber_ring.gdshader)), translucent vertical curtains ([chamber_beam.gdshader](shaders/chamber_beam.gdshader)), and tiled slate floor ([lab_floor.gdshader](shaders/lab_floor.gdshader)).
- **Blender 5.3.1 High-Detail 3D Hero Assets (Zero AssetForge)** ([tools/blender/](tools/blender/), `assests/models/generated/`)
  - **`skin_layers_block.glb` v2 (`37,664 / 42,000` tris, `19` materials, `14.9 MB`):** Rounded-corner slabs with undulating dermal papillae/rete-ridge interlocking (`Avabhasini <-> Lohita <-> Shweta`), epidermal pore dimples, 18 curved surface hairs + 6 open-cutaway follicles/sheaths/arrector pili, multi-lobed sebaceous acini, knotted eccrine sweat glands + helical ducts, arterial/venous trunks + hairpin capillary loops, myelinated nerve plexus + Meissner/Pacinian corpuscles, packed multi-scale adipose lobules + fibrous septa, rounded muscle fascicles + fascia, and packed `1024×1024` PBR albedo/normal/roughness/AO maps (`512×512` adipose/muscle).
  - **`vr_hand_left.glb` & `vr_hand_right.glb` (`3,192 / 4,000` tris each):** Sculpted articulated VR hands with cyan optical wrist cuff, palm arches/tendons, 15 finger joint pivots (`Thumb_CMC/MCP/IP`, `Index/Middle/Ring/Pinky_MCP/PIP/DIP`), nails, tactile pads, and `512×512` PBR maps — replacing boxy `BoxMesh` controllers. Optional Meta Quest 3 bare-hand tracking enabled (`meta_xr_features/hand_tracking=1`, controllers + hands via `OpenXRFbHandTrackingMesh`).
  - `surgical_forceps.glb` (`792 / 3,000` tris): brushed stainless-steel forceps pivoted at the pinch tip for peeling Layers `1`, `3`, and `6`.
  - `vrihi_grain.glb` (`1,872 / 4,000` tris): golden-ivory rice grain (`0.55 m` tall) with linear vertical UV mapping for `1/18` → `2 Vrihi` visual divisions.
  - `kshira_santana.glb` (`6,888 / 8,000` tris): hammered iron/copper *kadhai* vessel, milk surface, and 3 animated *santanika* cream sheets illustrating Scene 2's metaphor.
- **Interactive Layer Anatomy, Locked *Kala* Picking, `0.50 m` Grab & Smooth Lerp**
  - [SkinLayerBlock](scripts/skin_layer_block.gd) supports staged explode/assemble, layer focus/isolation, translucent ghosting ([skin_layer_focus.gdshader](shaders/skin_layer_focus.gdshader)), strictly opaque wrap-diffuse/SSS-sheen rendering with AO ([skin_layer_opaque.gdshader](shaders/skin_layer_opaque.gdshader)), warm clinical inspection lighting (`<= 7` lights), copper highlight on `Tamra`, nerve pulse on `Vedini`, forceps pinch/peel on Layers `1`, `3`, and `6`, left-side tags + ribbon leader lines, and sequential summary light-up.
  - **Locked *Kala* Selection (Scenes `05`–`11`):** Only the active chapter's `focus_layer_index` slab and tag highlight and accept selection (`collision_layer = 16`); the other 6 slabs/tags are muted and non-interactive (`collision_layer = 0`). Full 7-layer picking and the floating `HoverInfoPill` (`"Layer N/7 • Vrihi • N diseases"`) are active on Scenes `03` and `12`.
  - **`0.50 m` Side-Trigger Grab + 360° Inspect + Lerp Return** ([grab_halo.gdshader](shaders/grab_halo.gdshader)): Hold either side trigger (`grip`/`grip_click`, or bare-hand pinch) within **`0.50 m`** (cyan proximity halo / emerald held halo) to move/rotate freely **360°** and two-hand scale (`0.55×`–`2.40×`). On unlocked Scenes `03` and `12`, grabbing moves the whole block; on locked Scenes `05`–`11`, grabbing moves/rotates/scales **only the active *Kala* layer** (hiding its forceps cleanly and tracking its leader line) while the other 6 ghosted layers stay stationary. Release (or `Reset [0]`) smoothly lerps position, slerps quaternion rotation, and lerps scale back home — immediately cancelable on re-grab.
  - **Frame-Rate-Independent Smoothing:** Exponential lerp (`1.0 - exp(-k * delta)`) across explode/focus, forceps, tags, hover pill, panels, zoom, hand finger curls, audio fades, chamber lights, and grab return.
  - [VrihiDisplay](scripts/vrihi_display.gd) + [vrihi_division.gdshader](shaders/vrihi_division.gdshader) (accounting for Godot glTF V-flip with `1.0 - UV.y`) render anti-aliased dividers and golden slice glow across `1/18`, `1/16`, `1/12`, `1/8`, `1/5`, `1 Vrihi`, and stacked `2 Vrihi`.
- **Scrollable Info Panel, Live Transcript & Seekable Audio Transport**
  - Shared [TranscriptSlateView](scripts/transcript_slate_view.gd) powers both the opaque `920×680` VR wrist slate ([controller_info_panel.gd](scripts/controller_info_panel.gd)) and the docked/expandable desktop `HUD/InfoCard` ([desktop_info_card.gd](scripts/desktop_info_card.gd)): Summary + Shloka (verbatim Devanagari) + **FULL verbatim narrator speech**, live-highlighted & auto-scrolling active transcript lines, calm distance-pause badge, seekable `HSlider`, `-5s` / `Play-Pause` / `+5s`, and `Shloka | Narration` jump chips.
- **HarfBuzz-Shaped Devanagari & Immediate Clinical Photos**
  - [ShlokaScrollPanel](scripts/shloka_scroll_panel.gd) uses opaque `SubViewport`-backed `RichTextLabel` rendering (`NotoSerifDevanagari` + `NotoSerif` Latin fallback) so Devanagari shirorekha bars and conjuncts (`श्ली`, `र्बु`, `र्ध्र`, `शोऽ`) render cleanly without `Label3D` artifacts, in both compact card mode (Ch 02, 05–11) and wide aged-parchment scroll mode (Ch 03, with `scene03_sanskrit_scroll.png`).
  - [DiseaseGalleryPanel](scripts/disease_gallery_panel.gd) displays all **30 embedded clinical photos** immediately on scene entry (visible by default, zero blur or confirmation gate), with adaptive `1×1`–`3×2` framing, exact aspect preservation, verbatim captions, and click-to-zoom modal.
- **Interactive Summary Table (Scene 12)** ([summary_table_panel.tscn](scenes/components/summary_table_panel.tscn), [summary_table_panel.gd](scripts/summary_table_panel.gd))
  - Displays all 7 verbatim rows (`1/18` → `2 Vrihi`), color swatches, synchronized glowing active row synced to `SkinLayerBlock.summary_layer_lit`, and click-any-row / click-any-slab jump back to Scenes `05`–`11`.
- **Pause-on-Far / Resume-on-Near Audio & Anti-Spam Cues** ([audio_director.gd](scripts/audio_director.gd), [default_bus_layout.tres](default_bus_layout.tres))
  - **33 OGG Vorbis clips (`3.777 MB`, `480.69 s`)**: 9 placeholder Sanskrit shlokas (`hi-IN-MadhurNeural`), 12 verbatim English narrations (`en-IN-NeerjaExpressiveNeural`), 8 reactive spatial/interaction cues, 3 synthesized UI SFX, and 1 looping 12 s chamber ambience bed.
  - Dedicated `Master` (hard limiter `-1.0 dB`), `Ambience` (sidechain-ducked by `Voice`), `SFX`, and `Voice` buses with expanded `+1.0 m` narration play/stop radii (`2.65 / 3.05 m` on `SkinLayerBlock`, `3.55 / 4.35 m` on `FloatingBody` hub/intro while preserving body descent choreography at `2.55 / 3.35 m`). Walking far fades and pauses active shloka/narration with zero repeating `step_back` / `leave_near` voice prompts; returning near resumes from the exact stopped position (`approach_body` plays at most once per session).
- **Cinematic Proximity Body, Full-Lab Collision & OpenXR Rig**
  - Five-state floating human choreography (`FAR`, `TURN_TO_PLAYER`, `DESCEND`, `NEAR_STUDY`, `ASCEND`, `enter_radius = 2.55 m`, `exit_radius = 3.35 m`) with orbiting 3-point lighting, proximity-gated chapter hub labels (showing visited emerald dots), sculpted 3D hands + wrist slate, and 2-pass circle-vs-AABB collision across the room perimeter, `9` furniture obstacles (`0.28 m` radius), and `0.78 m` inner body keepout.

## All 12 Scenes

| # | Chapter ID | Title | Key Visual / Interaction | Vrihi Scale | Verbatim Diseases (Immediate Gallery) |
| :--- | :--- | :--- | :--- | :--- | :--- |
| 01 | `ch01_welcome` | `SCENE 1 – WELCOME SCREEN` | Floating human body hub, 12 clickable orbiting chapter labels | — | — |
| 02 | `ch02_intro_twacha` | `SCENE 2 – INTRODUCTION TO TWACHA` | Animated *Kshira-Santana* boiling-milk cream peel + compact shloka card | — | — |
| 03 | `ch03_seven_layers` | `SCENE 3 – INTRODUCTION OF SEVEN LAYERS` | Wide Sanskrit scroll (`scene03_sanskrit_scroll.png` + full 8-line HarfBuzz shloka) & `1..7` layer strip | — | — |
| 04 | `ch04_vrihi_pramana` | `SCENE 4 – VRIHI PRAMANA` | Animated `Vrihi = Rice Grain` flow card + `1/18` grain slice reveal | `1/18` | — |
| 05 | `ch05_avabhasini` | `SCENE 5 – AVABHASINI TWACHA` | Layer 1 focus, forceps peel, `Next Laye` button label (verbatim) | `1/18` | `Sidhma` (×3), `Padmakantaka` |
| 06 | `ch06_lohita` | `SCENE 6 – LOHITA TWACHA` | Layer 2 focus, exploded stack, shloka card | `1/16` | `Tilakalaka` (×2), `Nyaccha`, `Vyanga` |
| 07 | `ch07_shweta` | `SCENE 7 – SHWETA TWACHA` | Layer 3 focus, forceps peel, verbatim `one-twelveth` copy | `1/12` | `Charmadala` (×2), `Ajagallika` (×2), `Mashak` |
| 08 | `ch08_tamra` | `SCENE 8 – TAMRA TWACHA` | Layer 4 copper highlight palette, verbatim `नामS` shloka | `1/8` | `Kilasa Kushtha` (×2) |
| 09 | `ch09_vedini` | `SCENE 9 – VEDINI TWACHA` | Layer 5 sensory nerve shimmer & gold pulse | `1/5` | `Kushtha` (×2), `Visarpa` (×3) |
| 10 | `ch10_rohini` | `SCENE 10 – ROHINI TWACHA` | Layer 6 focus, forceps peel, whole glowing grain + verbatim PDF animation note card | `1 Vrihi` | `Granthi` (×2), `Apachi`, `Arbuda -Neoplasm`, `Shlipada – Filariasis`, `Galaganda – Goitre` |
| 11 | `ch11_mamsadhara` | `SCENE 11 – MAMSADHARA TWACHA` | Layer 7 muscle/adipose focus, stacked dual grains | `2 Vrihi` | `Bhagandara` (×2), `Vidhradi`, `Arsha` |
| 12 | `ch12_summary` | `SCENE 12 – SUMMARY` | All 7 layers assembled with looping sequential gold light-up + clickable `SummaryTablePanel` | `1/18` → `2 Vrihi` | All 7 rows matching PDF table (click any row/slab to jump to Ch `05`–`11`) |

## Controls

| Action | VR (OpenXR / Quest Touch) | Desktop Fallback |
| :--- | :--- | :--- |
| Move (room/furniture clamped) | Left thumbstick (edge haptic) | `WASD` / Arrow keys |
| Turn | Right thumbstick X (`30°` snap turn) | Click empty space or right-drag mouse (`Esc` releases) |
| Grab / 360° Rotate / Move (within `0.50 m`) | Either **Side Trigger** (`grip` / `grip_click`) or bare-hand pinch — whole block on Ch `03`/`12`, **active *Kala* layer only** on Ch `05`–`11`, smooth lerp return on release | `Shift + Left-Drag` (free 360° rotate), `Shift + Ctrl + Left-Drag` (translate) over target |
| Scale (`0.55×`–`2.40×`) | Two-hand side-trigger grab & spread/pinch | Mouse wheel over target |
| Reset Pose (smooth lerp return) | `ChapterControls` dock (`Reset`) | `0` (`KEY_0`) |
| Point & select UI / labels / layers / table rows / photos | Either laser ray + **Trigger** (`trigger_click`) | Mouse cursor + left-click |
| Open / close scrollable info panel + transcript | Left controller **Menu** (`menu_button`) | `Tab` / `I` |
| Scroll transcript / seek audio | Right thumbstick Y, `Up`/`Dn`, `-5s` / `Play-Pause` / `+5s`, slider drag, `Shloka \| Narration` chips | Scroll wheel, `More`/`Less` expand, `-5s` / `Play-Pause` / `+5s`, slider, chips |
| Recenter to spawn facing body | Right thumbstick click (`primary_click`) | `R` |
| Previous / Next / Hub chapter | `ChapterControls` dock (`‹ Prev`, `Next ›`, `Hub`) | `P` / `N` / `H` (works on Scene 01 too) |
| Toggle explode / assemble skin block | `ChapterControls` dock (`Explode` / `Assemble` + slider) | `E` |
| Rotate skin block left / right | `ChapterControls` dock (`Rot -` / `Rot +`) | `[` / `]` |
| Replay chapter audio | `ChapterControls` dock (`Replay`) | `Space` |
| Mute / unmute audio | `ChapterControls` dock (`Audio ON` / `MUTED`) | `M` |

Useful launch flags for preview/testing (also accepted after `--`):
- `--chapter=<1..12|chapter_id>` — boot directly into a specific scene (e.g., `--chapter=8` or `--chapter=ch12_summary`).
- `--near` (or env `TWACHA_NEAR=1`) — snap proximity and animations into near-study state.

## Replaceable Sanskrit Shloka Audio Guide

All 9 shloka recordings currently ship with normalized `edge-tts` (`hi-IN-MadhurNeural`, `-8%`) placeholders so you can swap in real studio/reciter recordings with **zero code changes**.

### Swap Procedure
1. Prepare each recording as **mono or stereo, `24`–`48 kHz`**, normalized near **`-14.0 LUFS`** integrated loudness and **`-1.0 dBTP`** true peak ceiling (matching `data/audio_manifest.json`).
   Example FFmpeg mastering command:
   ```bash
   ffmpeg -i raw_recording.wav -ac 1 -ar 32000 \
     -af "loudnorm=I=-14.0:TP=-1.8:LRA=7.0,alimiter=limit=0.81" \
     -c:a libvorbis -q:a 5 ch02_shloka.ogg
   ```
2. Overwrite the exact filename under `assests/audio/shlokas/` (note the project spelling `assests/`).
   - **Using `.wav` instead of `.ogg`:** [AudioDirector](scripts/audio_director.gd) automatically checks `.ogg` first, then falls back to the same basename with `.wav`. To use `.wav`, **delete the matching `.ogg` (and `.ogg.import`)** before placing `chXX_shloka.wav`.
3. Re-import in Godot (`godot --headless --path . --import --quit` or open the editor) and re-export the Quest 3 APK so the new audio is packed inside the APK.

### Exact Shloka Filenames

| Chapter | Resource Path | Current Placeholder Duration | Current LUFS / dBTP |
| :--- | :--- | :--- | :--- |
| Ch 02 — Intro to Twacha | `res://assests/audio/shlokas/ch02_shloka.ogg` | `8.5 s` | `-14.41 / -1.31` |
| Ch 03 — Seven Layers (Full Shloka) | `res://assests/audio/shlokas/ch03_shloka.ogg` | `56.6 s` | `-14.34 / -1.16` |
| Ch 05 — Avabhasini | `res://assests/audio/shlokas/ch05_shloka.ogg` | `12.4 s` | `-14.25 / -1.48` |
| Ch 06 — Lohita | `res://assests/audio/shlokas/ch06_shloka.ogg` | `6.9 s` | `-14.37 / -1.98` |
| Ch 07 — Shweta | `res://assests/audio/shlokas/ch07_shloka.ogg` | `6.9 s` | `-14.24 / -2.03` |
| Ch 08 — Tamra | `res://assests/audio/shlokas/ch08_shloka.ogg` | `6.4 s` | `-14.28 / -2.00` |
| Ch 09 — Vedini | `res://assests/audio/shlokas/ch09_shloka.ogg` | `6.0 s` | `-14.38 / -2.05` |
| Ch 10 — Rohini | `res://assests/audio/shlokas/ch10_shloka.ogg` | `6.7 s` | `-14.41 / -1.87` |
| Ch 11 — Mamsadhara | `res://assests/audio/shlokas/ch11_shloka.ogg` | `6.2 s` | `-14.20 / -2.05` |

Other generated audio folders (also reproducible via `python3 tools/audio/generate_audio.py`, supporting `--skip-existing` and `--workers N`):
- `assests/audio/narration/ch01_narration.ogg` .. `ch12_narration.ogg` (`en-IN-NeerjaExpressiveNeural`, `-2%`)
- `assests/audio/cues/{approach_body,step_back,layer_exploded,layer_assembled,forceps_peel,vrihi_sliced,rotate_inspect,photo_zoomed}.ogg`
- `assests/audio/cues/{sfx_hover_tick,sfx_select_chime,sfx_layer_slide}.ogg`
- `assests/audio/ambience/lab_ambience.ogg` (`12.0 s` loop, sidechain-ducked under `Voice`)

## Blender 3D Asset Rebuild Pipeline

All 4 custom hero assets are authored procedurally with reproducible Python scripts for **Blender `5.3.1`** (`tools/blender/`), using packed `numpy`/`PIL` PBR textures wired directly to `Principled BSDF` (zero Blender-only procedural nodes and **no AssetForge**). `tools/.gdignore` keeps `.blend` sources out of Godot imports.

```bash
# Full clean rebuild + QA audit + GLB exports + Cycles preview PNGs
/usr/bin/blender -b --factory-startup --disable-autoexec --python-exit-code 1 \
  -P tools/blender/qa_audit_and_export.py

# v1.1.0 high-detail 7-layer skin block (37,664 tris, 1024 PBR + AO)
/usr/bin/blender -b --factory-startup --disable-autoexec --python-exit-code 1 \
  -P tools/blender/build_skin_layers_block_v2.py

# v1.1.0 sculpted left/right 3D VR hands (3,192 tris each, 15 pivots)
/usr/bin/blender -b --factory-startup --disable-autoexec --python-exit-code 1 \
  -P tools/blender/build_vr_hands.py

# Re-import generated GLBs into Godot
/home/mbg/.local/bin/godot --headless --path . --import --quit
```

Individual build modules under `tools/blender/`: `build_skin_layers_block_v2.py`, `build_vr_hands.py`, `build_skin_layers_block.py` (v1), `build_surgical_forceps.py`, `build_vrihi_grain.py`, `build_kshira_santana.py`, `qa_audit_and_export.py`, and `common_utils.py`.

Outputs:
- `.blend` sources → `tools/blender_src/` (`skin_layers_block.blend`, `vr_hands.blend`, etc.)
- `+Y Up` GLBs → `assests/models/generated/` (`skin_layers_block.glb`, `vr_hand_left.glb`, `vr_hand_right.glb`, `surgical_forceps.glb`, `vrihi_grain.glb`, `kshira_santana.glb`)
- Metrics & budgets → `tools/blender/qa_report.json` (`all_passed=true`)
- **glTF UV note:** Godot `4.7.2` imports `vrihi_grain.glb` V-flipped (`y_min=0.0 → UV.y=1.0`, `y_max=0.55 → UV.y=0.0`), so [vrihi_division.gdshader](shaders/vrihi_division.gdshader) computes `1.0 - UV.y`.

## Verbatim PDF Notes (Untouched Source Items for Future Review)

All Sanskrit shlokas, titles, narration, disease captions, table rows, and animation notes are kept **strictly verbatim** from `docs/VR Script 17- NOV-2026.pdf` with zero silent typo fixes. The items below are documented for optional future edits if requested:

1. **Scene 3 & Scene 8 — `चतुर्थी ताम्रा नामS`:** Trailing Latin `S` artifact appears in the PDF shloka. Preserved verbatim in UI text, `.tres` chapters, and `data/audio_manifest.json`. Only the TTS pronunciation string passed to `edge-tts` substitutes `नाम,` so synthesis pronounces it naturally.
2. **Scene 3 — AI scroll image (`scene03_sanskrit_scroll.png`):** Extracted from PDF page 4; contains minor Devanagari glyph artifacts inherent to the source image. The VR scroll panel displays the image alongside clean HarfBuzz-rendered Sanskrit assembled verbatim from PDF Scene 2 + Scenes 5–11.
3. **Scene 5 — `Buttons- Next Laye`:** Missing final `r`; Scene 5 renders the button label verbatim as `Next Laye`.
4. **Scene 5 — Duplicate embedded photo object:** PDF `img-011` and `img-013` share the same PDF object ID (`36`, identical MD5 `8cd263dd`).
5. **Scene 7 — `one-twelveth` & `Mashak`:** Spelled `one-twelveth` (standard: *one-twelfth*) and `Mashak` (Scene 12 summary table spells it `Mashaka`). Both forms remain verbatim in their respective chapters.
6. **Scene 9 — `Kushtha` (`img-032`):** PDF page 17 displays only the bottom hand photo (`Fig. 14.24`); cropped to match the visible PDF page.
7. **Scene 10 — `Divides into 5 equal parts / One part glow` vs `1 Vrihi`:** The PDF animation note repeats `5 equal parts` / `One part glow` for Scene 10 (*Rohini*), whose actual thickness is `1 Vrihi` (whole grain). The VR station displays a single glowing whole grain (`1 Vrihi`) alongside the verbatim PDF animation note card beneath it (`Rice grain ↓ Divides into 5 equal parts ↓ One part glow`).
8. **Scene 11 — `Vidhradi`:** Spelled `Vidhradi` in Scene 11 (Scene 12 summary table spells it `Vidradhi`). Preserved verbatim in both places.
9. **Scene 12 — Stock graphic (`img-047`, showing `1 1/2`):** Excluded from VR and the APK because its stylized stock graphic conflicts with the PDF table (`1/18` → `2 Vrihi`). Replaced by the in-engine interactive `SummaryTablePanel`.

## Project Structure

```text
├── assests/                                # Original directory spelling (NOT assets/)
│   ├── audio/{shlokas,narration,cues,ambience}/ # 33 normalized OGG Vorbis clips
│   ├── fonts/                              # 8 SIL OFL Noto Devanagari + Latin TTFs
│   ├── models/                             # Sketchfab GLBs + optimized/ + generated/
│   └── textures/{diseases,pdf_refs}/       # 30 clinical PNGs + reference PNGs
├── build/android/                          # Exported Quest 3 APKs (gitignored)
├── data/
│   ├── audio_manifest.json                 # Clip metrics, LUFS/dBTP audit, swap guide
│   ├── chapters/01_welcome.tres .. 12_summary.tres
│   ├── chapters_source_verbatim.json       # Verbatim PDF text extraction
│   └── disease_media.json                  # Ordered layer-to-disease image manifest
├── docs/VR Script 17- NOV-2026.pdf         # Source reference PDF (untouched)
├── scenes/
│   ├── main.tscn                           # Persistent lab + all 12 stations
│   └── components/                         # FloatingBody, BodyLabels, SkinLayerBlock, VrihiDisplay,
│                                           # ShlokaScrollPanel, DiseaseGalleryPanel, ChapterControls,
│                                           # SummaryTablePanel, LabEnvironment, VRRig, ControllerInfoPanel
├── scripts/                                # Typed GDScript 2.0 + data/chapter_data.gd
├── shaders/                                # Mobile Vulkan shaders (8 .gdshader files, incl. grab_halo.gdshader)
├── tests/                                  # Headless GDScript tests (incl. test_twacha_all_scenes.gd, test_v110_features.gd)
├── tools/                                  # Blender scripts, blender_src/, audio/, chapter generator (.gdignore)
├── default_bus_layout.tres                 # Master limiter + Ambience ducking + SFX + Voice
├── export_presets.cfg                      # Meta Quest 3 v1.1.0 preset + slim exclude_filter + optional hand_tracking=1
└── project.godot                           # Godot 4.7.2, Mobile Vulkan, Jolt, OpenXR, ETC2/ASTC
```

## Running Locally, Testing & Exporting for Quest 3

### Desktop Preview & Automated E2E Tests
```bash
# Headless import & compile smoke check
/home/mbg/.local/bin/godot --headless --path . --import --quit
/home/mbg/.local/bin/godot --headless --path . --quit-after 3

# Full 12-scene E2E verification suite (444 passed, 0 failed)
/home/mbg/.local/bin/godot --headless --path . --script res://tests/test_twacha_all_scenes.gd

# v1.1.0 features, steering contracts & active-layer grab suite (348 passed, 0 failed)
/home/mbg/.local/bin/godot --headless --path . --script res://tests/test_v110_features.gd

# Focused v1.1.0 grab/return and audio pause/resume suites
/home/mbg/.local/bin/godot --headless --path . --script res://tests/test_task18_grab_and_return.gd
/home/mbg/.local/bin/godot --headless --path . --script res://tests/test_task15_audio_v110.gd

# Launch interactive desktop fallback preview
/home/mbg/.local/bin/godot --path .
```

### Building the Meta Quest 3 APK
1. Install **Godot `4.7.2.stable.mono` export templates**.
2. Extract **`godotopenxrvendorsaddon.zip` (`5.2.1-stable`)** into `addons/godotopenxrvendors/` (gitignored).
3. Install the Android build template into `android/build/` and keep `android/build/.gdignore` in place.
4. Configure Android SDK, JDK 17/21 LTS, and keystore in **Editor Settings → Export → Android**.
5. Export the **`Meta Quest 3`** preset from [export_presets.cfg](export_presets.cfg) (when exporting from an alternate CLI profile, set `HOME=/home/mbg XDG_CONFIG_HOME=/home/mbg/.config XDG_DATA_HOME=/home/mbg/.local/share XDG_CACHE_HOME=/home/mbg/.cache XDG_STATE_HOME=/home/mbg/.local/state`).

Verified `v1.1.0` build metadata:
- File: `build/android/twacha-shareera-quest3-v1.1.0.apk` (`150M` / `156,902,110 bytes`, gitignored)
- Package: `com.twachashareera.vr`, `versionCode=6`, `versionName="1.1.0"`, `arm64-v8a`, `minSdkVersion=29`, `targetSdkVersion=36`
- Optional Quest 3 hand tracking enabled (`meta_xr_features/hand_tracking=1`, `HAND_TRACKING` permission)
- APK Signature Scheme v2: `Verifies` (cert SHA-256 `fc129bf496600e76f40090c4afcc7388cdc40e6851a17d97396381d2821f4cb7`, matching `v1.0.0` & `v0.4.0`)
- File SHA-256: `3227f24b4d25af1f58dd111fb084290c56230df5f524542174c9fb8ec6aa7f79`
- Packaged `assets/` count: `951` entries (`110` v2 skin entries, `16` left + `16` right VR hand entries, `30` disease textures, `scene03_sanskrit_scroll.png`, `9` shlokas, `12` narrations, `11` cues/SFX, `1` ambience, `12` chapters, `8` shaders; zero `.agent/`, `docs/`, `tools/`, `tests/`, `*.blend`, or unused raw models).

### Quest 3 On-Device Verification Checklist
Install with `adb install -r build/android/twacha-shareera-quest3-v1.1.0.apk`, then verify on headset:
- [ ] **Launch & Comfort:** OpenXR initializes in `Stage` space without crashes or black frames; steady framerate (`72`/`90 Hz` target) across the full room and all 12 stations.
- [ ] **3D Hands & Optional Hand Tracking:** Sculpted left/right hands animate analog trigger/grip finger curls smoothly (no boxy controllers); setting controllers down switches cleanly to Quest 3 bare-hand mesh tracking (pinch grab works).
- [ ] **`0.50 m` Grab & Return:** Within `0.50 m` cyan halo appears; side trigger moves/rotates **360°** (two-hand scales `0.55×`–`2.40×`); Ch `05`–`11` grabs **only the active *Kala* layer** (other 6 ghosted layers stationary, forceps hide cleanly); Ch `03`/`12` grabs whole block; release and `Reset` smoothly lerp/slerp back home.
- [ ] **Locked *Kala* Picking:** Ch `05`–`11` only highlight/pick the active layer; Ch `03`/`12` allow full 7-layer picking with the floating `HoverInfoPill`.
- [ ] **Scrollable Info Panel & Audio Pause/Resume:** Wrist slate & desktop card show full verbatim narration, live highlight + auto-scroll, and working `-5s` / `Play-Pause` / `+5s` / seek / `Shloka | Narration` chips. Walking past `3.05 m` (layers) / `4.35 m` (hub/intro) fades & pauses audio with zero repeating `step_back` prompts; walking inside `2.65 m` / `3.55 m` resumes from the exact stopped position.
- [ ] **Room Boundaries & Collision:** Walking and left-thumbstick locomotion clamp cleanly at walls, `9` furniture boxes, and the `0.78 m` body keepout with edge haptics; right-thumbstick `30°` snap turn pivots cleanly around head position.
- [ ] **Scene 01 Proximity Flow:** Body floats high beyond `3.35 m`; walking inside `2.55 m` turns the body toward you first, descends smoothly, blooms all 12 chapter labels, and plays the `approach_body` spatial cue.
- [ ] **Scene 02–04 Narrative Props:** *Kshira-Santana* cream peel animates smoothly; Scene 3 scroll Devanagari conjuncts and shirorekha lines are razor-sharp at reading distance (no broken matras or floor bleed); Scene 4 `1/18` grain divider glow is crisp.
- [ ] **Scenes 05–11 Layer Study:** Layer explode/assemble slider works with controller trigger; forceps peel plays on Layers `1`, `3`, `6`; `Tamra` glows copper; `Vedini` nerves shimmer gold; all `30` clinical disease photos appear immediately without blur/prompts and enlarge cleanly on click.
- [ ] **Scene 12 Summary:** All 7 layers assemble and light up sequentially in sync with `SummaryTablePanel`; pointing and clicking any row or 3D slab jumps directly to the matching chapter (`05`–`11`).
- [ ] **Audio Mix & Persistence:** Shloka plays before English narration; ambience ducks cleanly under voice; reactive cues pause/resume narration without overlapping shlokas; mute toggle silences audio; visited emerald dots persist across app restarts.
- [ ] **Left Controller Menu Panel:** Left **Menu** button toggles the wrist info slate cleanly without clipping the floor or blocking lasers.

## Credits

### Fonts (SIL Open Font License 1.1)
Bundled under `assests/fonts/` from Noto Fonts (`/usr/share/fonts/noto/`):
- **Noto Serif Devanagari** (`Regular`, `Bold`) — Sanskrit shlokas
- **Noto Sans Devanagari UI** (`Regular`, `Bold`) — Devanagari UI captions & labels
- **Noto Serif** (`Regular`, `Bold`) — Latin serif fallback companion
- **Noto Sans** (`Regular`, `Bold`) — Latin sans UI fallback companion

### 3D Models (Sketchfab, CC-BY-4.0)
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
