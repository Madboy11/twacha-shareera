#!/usr/bin/env python3
"""Generate Godot 4.7 ChapterData .tres resources from verbatim PDF JSON."""

from __future__ import annotations

import json
from pathlib import Path
from typing import Any

ROOT = Path(__file__).resolve().parent.parent
VERBATIM_JSON = ROOT / "data" / "chapters_source_verbatim.json"
DISEASE_JSON = ROOT / "data" / "disease_media.json"
OUT_DIR = ROOT / "data" / "chapters"

CHAPTER_FILES = {
    1: "01_welcome.tres",
    2: "02_intro_twacha.tres",
    3: "03_seven_layers.tres",
    4: "04_vrihi_pramana.tres",
    5: "05_avabhasini.tres",
    6: "06_lohita.tres",
    7: "07_shweta.tres",
    8: "08_tamra.tres",
    9: "09_vedini.tres",
    10: "10_rohini.tres",
    11: "11_mamsadhara.tres",
    12: "12_summary.tres",
}

LAYER_KEY_BY_SCENE = {
    5: "avabhasini",
    6: "lohita",
    7: "shweta",
    8: "tamra",
    9: "vedini",
    10: "rohini",
    11: "mamsadhara",
}

STATION_BY_SCENE = {
    1: "body_hub",
    2: "intro_milk",
    3: "scroll_layers",
    4: "vrihi_intro",
    5: "layer_focus",
    6: "layer_focus",
    7: "layer_focus",
    8: "layer_focus",
    9: "layer_focus",
    10: "layer_focus",
    11: "layer_focus",
    12: "summary",
}

EXPLODE_BY_SCENE = {
    1: 0.0,
    2: 0.35,
    3: 0.60,
    4: 0.0,
    5: 0.55,
    6: 0.55,
    7: 0.55,
    8: 0.55,
    9: 0.55,
    10: 0.55,
    11: 0.55,
    12: 0.0,
}

VRIHI_BY_SCENE = {
    1: (0, 1, 0),
    2: (0, 1, 0),
    3: (0, 1, 0),
    4: (1, 18, 1),
    5: (1, 18, 1),
    6: (1, 16, 1),
    7: (1, 12, 1),
    8: (1, 8, 1),
    9: (1, 5, 1),
    10: (1, 1, 1),
    11: (2, 1, 2),
    12: (0, 1, 0),
}


def gd_str(value: str) -> str:
    """Serialize a Python string to a valid Godot 4.7 text resource string."""
    return json.dumps(value, ensure_ascii=False)


def gd_packed_strings(values: list[str]) -> str:
    if not values:
        return "PackedStringArray()"
    inner = ", ".join(gd_str(v) for v in values)
    return f"PackedStringArray({inner})"


def gd_dict(values: dict[str, str]) -> str:
    lines = ["{"]
    items = list(values.items())
    for idx, (k, v) in enumerate(items):
        suffix = "," if idx < len(items) - 1 else ""
        lines.append(f"{gd_str(k)}: {gd_str(v)}{suffix}")
    lines.append("}")
    return "\n".join(lines)


def build_subtitle(scene: dict[str, Any]) -> str:
    num = int(scene["number"])
    if num == 1:
        return str(scene["subtitle"])
    if num == 2:
        return f"Formation of Twacha • {scene['citation']}"
    if num == 3:
        return " • ".join(scene.get("layer_list", []))
    if num == 4:
        return f"Vrihi = Rice Grain • First Layer = {scene['vrihi_note']}"
    if 5 <= num <= 11:
        layer_num = num - 4
        return f"Layer {layer_num} • {scene['vrihi_note']}"
    return "Seven Layers Recap & Reference Table"


def build_summary(scene: dict[str, Any]) -> str:
    num = int(scene["number"])
    if num == 1:
        return (
            f"{scene['screen_title']} — {scene['subtitle']}. "
            "Walk closer to inspect and select any of the 12 chapters."
        )
    if num == 4:
        return str(scene.get("on_screen_text", ""))
    if num == 12:
        rows = scene.get("summary_table", [])
        return "\n".join(
            f"{r['layer']} | {r['thickness']} | {r['diseases']}" for r in rows
        )
    narration = str(scene.get("narration", "")).strip()
    if not narration:
        return ""
    first_lines = narration.splitlines()
    if len(first_lines) <= 2:
        return narration
    return " ".join(line.strip() for line in first_lines[:2])


def build_cue_texts(scene: dict[str, Any], disease_labels: list[str]) -> dict[str, str]:
    num = int(scene["number"])
    title = str(scene["title"])
    vrihi_note = str(scene.get("vrihi_note", "")).strip()
    unique_diseases = list(dict.fromkeys(disease_labels))
    disease_summary = ", ".join(unique_diseases)

    if num == 1:
        return {
            "enter_far": "TWACHA SHARIR — walk closer to bring the anatomy chamber into study scale.",
            "enter_near": "Now in near study mode. Select any chapter panel around the body to explore the seven layers.",
            "leave_near": "Stepping back to overview scale. Return closer whenever you want to inspect details.",
            "explode_open": "Layers separated outward from Avabhasini to Mamsadhara.",
            "explode_close": "Skin layers assembled together into a single block.",
            "layer_isolated": "Layer isolated while surrounding layers dim for clarity.",
            "rotate_inspect": "Rotating the anatomical model for 360-degree inspection.",
            "vrihi_sliced": "Vrihi Pramana divides a rice grain to compare skin layer thicknesses.",
        }
    if num == 2:
        return {
            "enter_far": "Introduction to Twacha — observe the boiling milk analogy (Kshira-Santana).",
            "enter_near": "Move closer to inspect how seven distinct skin layers form sequentially.",
            "leave_near": "Returning to chamber view of Twacha formation.",
            "explode_open": "Peeling skin layers apart, just like cream layers over boiling milk.",
            "explode_close": "Folding the Twacha layers back together.",
            "layer_isolated": "Highlighting one developing Twacha layer in focus.",
            "rotate_inspect": "Rotating the skin formation model to inspect depth.",
            "vrihi_sliced": "Each layer will next be measured as a fraction of a Vrihi rice grain.",
        }
    if num == 3:
        return {
            "enter_far": "Complete Sanskrit description of the seven layers of Twacha on the scroll.",
            "enter_near": "Reading range reached. Scroll through the full verse listing all seven layers.",
            "leave_near": "Stepping back from the Sanskrit scroll to view the full chamber.",
            "explode_open": "All seven layers separated in order from 1.Avabhasini to 7.Mamsadhara.",
            "explode_close": "All seven layers stacked back together.",
            "layer_isolated": "Isolating the selected layer from the seven-layer sequence.",
            "rotate_inspect": "Rotating the seven-layer skin stack for cross-section comparison.",
            "vrihi_sliced": "The verse compares each layer thickness to a fraction of a Vrihi grain.",
        }
    if num == 4:
        return {
            "enter_far": "Vrihi Pramana — traditional unit of measurement based on a rice grain.",
            "enter_near": "Inspect the rice grain scale: 1 Rice Grain divided into 18 parts equals 1/18 Vrihi.",
            "leave_near": "Stepping back from the Vrihi scale.",
            "explode_open": "Separating the seven layers beside the Vrihi reference grain.",
            "explode_close": "Closing the reference stack back to assembled form.",
            "layer_isolated": "Comparing the active layer against the Vrihi rice grain.",
            "rotate_inspect": "Rotating the Vrihi rice grain to inspect the division scale.",
            "vrihi_sliced": "1 Rice Grain divided into 18 equal parts — one part glows as 1/18 Vrihi.",
        }
    if 5 <= num <= 11:
        layer_num = num - 4
        layer_name = str(scene["title"]).replace(f"SCENE {num} – ", "")
        return {
            "enter_far": f"Layer {layer_num}: {layer_name} — thickness {vrihi_note}.",
            "enter_near": f"Inspecting {layer_name} up close. Associated diseases: {disease_summary}.",
            "leave_near": f"Stepping back from {layer_name} to view surrounding layers.",
            "explode_open": f"Layers separated to reveal {layer_name} clearly.",
            "explode_close": f"Skin layers closed back together around {layer_name}.",
            "layer_isolated": f"Isolating {layer_name} ({vrihi_note}). Surrounding layers are translucent.",
            "rotate_inspect": f"Rotating {layer_name} to inspect thickness and depth.",
            "vrihi_sliced": f"Vrihi scale active for {layer_name}: {vrihi_note}.",
        }
    return {
        "enter_far": f"{title} — all seven layers of Twacha assembled together.",
        "enter_near": "Watch each layer light up sequentially from Avabhasini to Mamsadhara.",
        "leave_near": "Stepping back to view the complete summary chamber.",
        "explode_open": "Expanding all seven layers to review thicknesses from 1/18 to 2 Vrihi.",
        "explode_close": "Assembling all seven layers together for the final summary.",
        "layer_isolated": "Highlighting a single layer from the summary table.",
        "rotate_inspect": "Rotating the assembled skin block for final review.",
        "vrihi_sliced": "Comparing relative thicknesses from 1/18 Vrihi up to 2 Vrihi.",
    }


def generate() -> None:
    verbatim = json.loads(VERBATIM_JSON.read_text(encoding="utf-8"))
    diseases = json.loads(DISEASE_JSON.read_text(encoding="utf-8"))
    OUT_DIR.mkdir(parents=True, exist_ok=True)

    scenes: list[dict[str, Any]] = verbatim["scenes"]
    if len(scenes) != 12:
        raise ValueError(f"Expected 12 scenes, found {len(scenes)}")

    for scene in scenes:
        num = int(scene["number"])
        out_path = OUT_DIR / CHAPTER_FILES[num]
        station_type = STATION_BY_SCENE[num]
        focus_layer_index = (num - 5) if 5 <= num <= 11 else -1
        default_explode = EXPLODE_BY_SCENE[num]
        v_num, v_den, v_grains = VRIHI_BY_SCENE[num]

        disease_labels: list[str] = []
        disease_paths: list[str] = []
        if num in LAYER_KEY_BY_SCENE:
            for item in diseases[LAYER_KEY_BY_SCENE[num]]:
                disease_labels.append(str(item["label"]))
                disease_paths.append(str(item["path"]))

        shloka_text = str(scene.get("shloka", ""))
        shloka_audio_path = (
            f"res://assests/audio/shlokas/ch{num:02d}_shloka.ogg"
            if shloka_text.strip()
            else ""
        )
        narration_audio_path = f"res://assests/audio/narration/ch{num:02d}_narration.ogg"

        cue_texts = build_cue_texts(scene, disease_labels)

        lines = [
            '[gd_resource type="Resource" script_class="ChapterData" format=3]',
            "",
            '[ext_resource type="Script" path="res://scripts/data/chapter_data.gd" id="1_chapter"]',
            "",
            "[resource]",
            'script = ExtResource("1_chapter")',
            f"id = {gd_str(str(scene['id']))}",
            f"number = {num}",
            f"title = {gd_str(str(scene['title']))}",
            f"subtitle = {gd_str(build_subtitle(scene))}",
            f"station_type = {gd_str(station_type)}",
            f"focus_layer_index = {focus_layer_index}",
            f"default_explode = {default_explode}",
            f"shloka_text = {gd_str(shloka_text)}",
            f"citation = {gd_str(str(scene.get('citation', '')))}",
            f"narration_text = {gd_str(str(scene.get('narration', '')))}",
            f"summary = {gd_str(build_summary(scene))}",
            f"animation_note = {gd_str(str(scene.get('animation_note', '')))}",
            f"vrihi_numerator = {v_num}",
            f"vrihi_denominator = {v_den}",
            f"vrihi_grain_count = {v_grains}",
            f"vrihi_note = {gd_str(str(scene.get('vrihi_note', '')))}",
            f"disease_labels = {gd_packed_strings(disease_labels)}",
            f"disease_texture_paths = {gd_packed_strings(disease_paths)}",
            f"shloka_audio_path = {gd_str(shloka_audio_path)}",
            f"narration_audio_path = {gd_str(narration_audio_path)}",
            f"cue_texts = {gd_dict(cue_texts)}",
            "",
        ]
        out_path.write_text("\n".join(lines), encoding="utf-8")
        print(f"Wrote {out_path.relative_to(ROOT)} ({len(disease_paths)} disease photos)")


if __name__ == "__main__":
    generate()
