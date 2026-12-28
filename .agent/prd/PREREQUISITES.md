# Prerequisites Ledger — Twacha-Shareera

| ID | Requirement | Owner | Tier | Status | How to Verify | Notes |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| P-1 | Godot `4.7.2.stable.mono` editor + CLI | user | required | provided | `/home/mbg/.local/bin/godot --version` | Verified `4.7.2.stable.mono.official.ed1daf0bf` |
| P-2 | Godot MCP (`godot-ai` `4.6.6`) | user | preferred | provided | `editor_state` returns `readiness: "ready"` | Verified live in Godot editor |
| P-3 | Blender `5.3.1` CLI | user | required | provided | `/usr/bin/blender --version` | Verified `Blender 5.3.1` |
| P-4 | Blender MCP (`localhost:9876`) | user | optional | approved-gap | `nc -z 127.0.0.1 9876` | Currently closed; tasks use `blender-mcp` when open, else headless `bpy` scripts |
| P-5 | Source PDF `docs/VR Script 17- NOV-2026.pdf` | user | required | provided | `pdfinfo "docs/VR Script 17- NOV-2026.pdf"` | Verified 24 pages, 48 embedded images |
| P-6 | PDF tools (`pdfimages`, `pdftotext`, `pdftoppm`) | user | required | provided | `which pdfimages pdftotext pdftoppm` | Verified under `/usr/bin/` |
| P-7 | Host Devanagari fonts (SIL OFL) | user | required | provided | `fc-list :lang=hi file \| head` | `NotoSerifDevanagari` & `NotoSansDevanagariUI` in `/usr/share/fonts/noto/` |
| P-8 | Placeholder TTS (`edge-tts`) + `ffmpeg` / `ffprobe` | user | required | provided | `which edge-tts ffmpeg ffprobe` | `hi-IN-MadhurNeural` & `en-IN-NeerjaExpressiveNeural` available |
| P-9 | Quest 3 Android export templates + OpenXR vendors `5.2.1` | user | required | provided | `ls ~/.local/share/godot/export_templates/4.7.2.stable.mono/` | Already used to ship `v0.4.0` APK |
| P-10 | Real Sanskrit shloka voice recordings | user | optional | approved-gap | `ls assests/audio/shlokas/` | Placeholder `edge-tts` audio generated in `TASK-7`; user drops real recordings later |
| P-11 | AssetForge (`assetforge-studio`) | — | excluded | banned | Never call `af_*` tools | Explicitly excluded by user |
