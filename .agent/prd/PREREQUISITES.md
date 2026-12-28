# Prerequisites Ledger — Twacha-Shareera (`v1.1.0`)

| ID | Requirement | Owner | Tier | Status | How to Verify | Notes |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| P-1 | Godot `4.7.2.stable.mono` editor + CLI | user | required | provided | `/home/mbg/.local/bin/godot --version` | Verified `4.7.2.stable.mono.official.ed1daf0bf` |
| P-2 | Godot MCP (`godot-ai` `4.6.6`) | user | required | provided | `editor_state` returns `readiness: "ready"` | Verified live (`res://scenes/main.tscn`) |
| P-3 | Blender `5.3.1` GUI + CLI | user | required | provided | `/usr/bin/blender --version` | Verified `Blender 5.3.1` running |
| P-4 | Blender MCP (`localhost:9876`, addon `2.11`) | user | required | provided | `get_addon_status` returns `protocol_version: 23` | Verified live (`polyhaven: on`, `up_to_date: true`) |
| P-5 | Source PDF `docs/VR Script 17- NOV-2026.pdf` | user | required | provided | `pdfinfo "docs/VR Script 17- NOV-2026.pdf"` | 24 pages, verbatim assets already extracted in `v1.0.0` |
| P-6 | Host tools (`ffmpeg`, `ffprobe`, `edge-tts`, `gh`, `adb`, `ralph-local`, `agy-cli-manager`) | user | required | provided | `which ffmpeg ffprobe edge-tts gh adb ralph-local agy-cli-manager` | All verified on host (`174G` disk free) |
| P-7 | Quest 3 templates + `godotopenxrvendors` `5.2.1` + `android/build/` | user | required | provided | `ls ~/.local/share/godot/export_templates/4.7.2.stable.mono/ addons/godotopenxrvendors/ android/build/` | Hand-tracking wrappers present (`OpenXRFbHandTrackingMesh`, `XR_FB_hand_tracking_aim`) |
| P-8 | AssetForge (`assetforge-studio`) | — | excluded | banned | Never call `af_*` tools | Explicitly excluded by user |
