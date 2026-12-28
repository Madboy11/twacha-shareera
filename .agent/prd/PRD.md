# PRD — Twacha-Shareera Complete 12-Scene VR Module (v1.0.0)

## Goal

Finish **Twacha-Shareera** (Godot `4.7.2.stable.mono`, Mobile Vulkan, OpenXR Meta Quest 3 + automatic desktop fallback) so all **12 scenes** from `docs/VR Script 17- NOV-2026.pdf` run interactively inside the persistent `v0.4.0` 3D anatomy lab, complete with:

- Custom Blender 3D hero assets (`skin_layers_block.glb`, `surgical_forceps.glb`, `vrihi_grain.glb`, `kshira_santana.glb`) — **no AssetForge**.
- Properly shaped Devanagari **Sanskrit shlokas** (verbatim from PDF, no silent text edits) + Scene 3 full Sanskrit scroll.
- **Immediate display** of all embedded clinical disease photos from the PDF (no confirmation / click-to-reveal gate), with disease name captions only below each photo and raycast zoom-on-select.
- **Placeholder Sanskrit shloka + English narration audio** generated via `edge-tts` + `ffmpeg` (`-14 LUFS`, `-1.0 dBTP`) in replaceable `assests/audio/shlokas/` slots so the user can swap in real recordings later.
- **Reactive scene- & movement-based explanations** triggered when moving near/far, exploding/peeling layers, isolating a layer, rotating/inspecting, or slicing the `Vrihi` grain.
- **Scene 12 Summary** with sequential layer light-up animation and crisp in-engine table matching the PDF rows (`1/18` → `2 Vrihi`).

## Key Decisions (Confirmed by User)

1. **Immediate disease photos:** Display all extracted PDF disease photos directly; zero confirmation prompt.
2. **Audio:** Generate placeholder Sanskrit shloka + English narration/explanation audio now (`edge-tts`), structured so real Sanskrit shloka audio files drop in later without code edits.
3. **Reactive explanations:** Explanations and short cues respond to player proximity and part movement (approach, back away, peel/explode, isolate layer, Vrihi slice, rotate/inspect).
4. **Verbatim PDF content:** Keep all PDF shlokas, spellings, captions, and animation descriptions **as written** in `docs/VR Script 17- NOV-2026.pdf` (`चतुर्थी ताम्रा नामS`, `one-twelveth`, `Vidhradi`, `Mashak`, Scene 10 `animation` text, etc.). Do not silently alter them; log discrepancies in `README.md` only.
5. **All 12 scenes:** Build Scenes `01` through `12`, including Scene `12` (`Summary`).
6. **Architecture:** Persistent lab shell (`scenes/main.tscn`) + `ChapterData` `.tres` resources + `ChapterDirector` (zero VR black-screen reload between scenes).
7. **Tools:** Blender MCP (`blender-mcp`, headless Blender `5.3.1` fallback if port `9876` closed) + Godot MCP (`godot-ai`). **Zero AssetForge usage.**

## Functional Flows

- **FLOW-1 — Assets & Devanagari Foundation (`M1`):** PDF images extracted & mapped verbatim, Noto Devanagari fonts bundled & shaping-verified, 3D Blender hero props built/validated/exported to `assests/models/generated/`.
- **FLOW-2 — Core Interactive Architecture (`M1`):** `ChapterData` `.tres` resources (`01`–`12`), persistent `ChapterDirector`, `ProgressStore` (`user://progress.cfg`), interactive `SkinLayerBlock` (7 separable layers + forceps peel + ghosting + leaders), `VrihiDisplay` (18/16/12/8/5/1/2 shader), `ShlokaScrollPanel`, immediate `DiseaseGalleryPanel`, `ChapterControls`, and `AudioDirector` + generated audio.
- **FLOW-3 — All 12 Scenes Wired (`M2`):**
  - Ch. 01 `Welcome` (`FloatingBody` + orbiting labels + progress dots)
  - Ch. 02 `Introduction to Twacha` (`FloatingBody` highlight + `kshira_santana.glb` milk-cream prop + Scene 2 shloka)
  - Ch. 03 `Seven Layers` (`SkinLayerBlock` staged lift + Scene 3 Sanskrit scroll + 1–7 list)
  - Ch. 04 `Vrihi Pramana` (`vrihi_grain.glb` rotating + 18-part animated division, 1/18 glow)
  - Ch. 05 `Avabhasini` (Layer 1 peel + forceps, 1/18 Vrihi, `Sidhma`, `Padmakantaka`)
  - Ch. 06 `Lohita` (Layer 2 highlight, 1/16 Vrihi, `Tilakalaka`, `Nyaccha`, `Vyanga`)
  - Ch. 07 `Shweta` (Layer 3 peel/highlight, 1/12 Vrihi, `Charmadala`, `Ajagallika`, `Mashak`)
  - Ch. 08 `Tamra` (Layer 4 copper glow, 1/8 Vrihi, `Kilasa Kushtha`)
  - Ch. 09 `Vedini` (Layer 5 sensory pulse, 1/5 Vrihi, `Kushtha`, `Visarpa`)
  - Ch. 10 `Rohini` (Layer 6 highlight, PDF-verbatim text & Vrihi note, `Granthi`, `Apachi`, `Arbuda -Neoplasm`, `Shlipada – Filariasis`, `Galaganda – Goitre`)
  - Ch. 11 `Mamsadhara` (Layer 7 muscle fascia highlight, 2 stacked Vrihi grains, `Bhagandara`, `Vidhradi`, `Arsha`)
  - Ch. 12 `Summary` (all 7 layers assemble + sequential light-up + crisp table `1/18 … 2 Vrihi`)
- **FLOW-4 — QA, Quest 3 Build & Docs (`M3`):** Headless automated suite covering all 12 scenes/assets/audio/persistence, Vulkan Mobile frame captures inspected, `export_presets.cfg` hygiene + `v1.0.0` APK built & verified, `README.md` (audio-swap guide + verbatim PDF errata list) & `CHANGELOG.md` updated.

## Non-Functional Requirements

- **Quest 3 Mobile Vulkan budget:** Keep active triangles reasonable (`skin_layers_block.glb <= 25k`, `surgical_forceps.glb <= 3k`, `vrihi_grain.glb <= 4k`, `kshira_santana.glb <= 8k`), ETC2/ASTC texture compression enabled, no heavy dynamic shadow casters added beyond the existing 7-light rig.
- **No regressions:** Preserve existing `v0.4.0` room/obstacle clamping, proximity choreography, orbiting `BodyLabels`, left-controller info panel, and desktop fallback controls.
- **Exclusion hygiene:** `export_presets.cfg` excludes `.agent/`, `docs/`, `tools/`, `tests/`, `*.blend`, and unused raw GLBs/FBXs.

## Backlog / Deferred (Only When User Requests Later)

- Applying typo fixes for the PDF errata list (`चतुर्थी ताम्रा नामS`, `one-twelveth`, `Vidhradi`, Scene 10 `5 equal parts` graphic, Scene 12 stock graphic `1 1/2`).
- Swapping placeholder `edge-tts` Sanskrit shloka audio for the user's real recorded shlokas.
- Optional Chapter 12 self-check MCQ quiz.
