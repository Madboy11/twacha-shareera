#!/usr/bin/env python3
"""Generate normalized OGG Vorbis audio assets for Twacha-Shareera (TASK-7).

Generates:
- assests/audio/shlokas/chXX_shloka.ogg   (9 placeholder Sanskrit chants, hi-IN-MadhurNeural -8%)
- assests/audio/narration/chXX_narration.ogg (12 verbatim English narrations, en-IN-NeerjaExpressiveNeural -2%)
- assests/audio/cues/*.ogg                (8 reactive spatial/interaction cues + 3 synthesized UI SFX)
- assests/audio/ambience/lab_ambience.ogg (12s seamless low-volume chamber drone bed)
- data/audio_manifest.json                (complete inventory, verbatim text, LUFS/dBTP audit, swap guide)

All voice clips are mastered via two-pass FFmpeg EBU R128 loudnorm targeting
-14.0 LUFS and <= -1.0 dBTP (targeting -1.2 dBTP pre-Vorbis for lossy headroom),
encoded as lean mono 24 kHz OGG Vorbis q=4 for Meta Quest 3 APK size efficiency.
NO AssetForge outputs are used.
"""

from __future__ import annotations

import argparse
from concurrent.futures import ThreadPoolExecutor, as_completed
import json
import math
from pathlib import Path
import re
import subprocess
import sys
import tempfile
import time
from typing import Any
import wave

import numpy as np

ROOT = Path(__file__).resolve().parent.parent.parent
VERBATIM_JSON = ROOT / "data" / "chapters_source_verbatim.json"
OUT_AUDIO = ROOT / "assests" / "audio"
SHLOKAS_DIR = OUT_AUDIO / "shlokas"
NARRATION_DIR = OUT_AUDIO / "narration"
CUES_DIR = OUT_AUDIO / "cues"
AMBIENCE_DIR = OUT_AUDIO / "ambience"
MANIFEST_PATH = ROOT / "data" / "audio_manifest.json"

EDGE_TTS = "/home/mbg/.local/bin/edge-tts"
FFMPEG = "/usr/bin/ffmpeg"
FFPROBE = "/usr/bin/ffprobe"

SHLOKA_VOICE = "hi-IN-MadhurNeural"
SHLOKA_RATE = "-8%"
NARRATION_VOICE = "en-IN-NeerjaExpressiveNeural"
NARRATION_RATE = "-2%"
CUE_VOICE = "en-IN-NeerjaExpressiveNeural"
CUE_RATE = "+0%"

TARGET_LUFS = -14.0
TARGET_TP_EXPORT = -1.8  # Leave lossy Vorbis encode headroom so final OGG stays <= -1.0 dBTP
TARGET_TP_LIMIT = -1.0
TARGET_LRA = 7.0
VOICE_SAMPLE_RATE = 32000
VOICE_VORBIS_QUALITY = 5.0

REACTIVE_CUES: list[dict[str, Any]] = [
    {
        "event_id": "approach_body",
        "aliases": ["enter_near"],
        "filename": "approach_body.ogg",
        "text": "Moving closer into study scale. Inspect the skin layer structure and clinical cards around you.",
    },
    {
        "event_id": "step_back",
        "aliases": ["leave_near"],
        "filename": "step_back.ogg",
        "text": "Stepping back to overview scale. Return closer whenever you want to inspect finer details.",
    },
    {
        "event_id": "layer_exploded",
        "aliases": ["explode_open"],
        "filename": "layer_exploded.ogg",
        "text": "Skin layers separated outward, from Avabhasini on the surface down to Mamsadhara at the base.",
    },
    {
        "event_id": "layer_assembled",
        "aliases": ["explode_close"],
        "filename": "layer_assembled.ogg",
        "text": "All seven skin layers are now assembled together into one anatomical block.",
    },
    {
        "event_id": "forceps_peel",
        "aliases": ["layer_isolated"],
        "filename": "forceps_peel.ogg",
        "text": "Surgical forceps lifting the highlighted layer so you can examine its thickness and underlying structure.",
    },
    {
        "event_id": "vrihi_sliced",
        "aliases": [],
        "filename": "vrihi_sliced.ogg",
        "text": "Vrihi grain divided into equal parts. Observe the glowing section representing this layer's classical thickness.",
    },
    {
        "event_id": "rotate_inspect",
        "aliases": [],
        "filename": "rotate_inspect.ogg",
        "text": "Rotating the anatomical model so you can inspect the skin layers from another angle.",
    },
    {
        "event_id": "photo_zoomed",
        "aliases": [],
        "filename": "photo_zoomed.ogg",
        "text": "Enlarging the clinical reference photograph. Select it again or close it to return to the gallery.",
    },
]

# Pronunciation-only cleanup notes (NEVER alters verbatim text in JSON/UI/manifest)
def prepare_shloka_tts(verbatim: str) -> tuple[str, str]:
    text = verbatim.strip()
    notes: list[str] = []
    if "नामS" in text:
        text = text.replace("नामS", "नाम,")
        notes.append(
            "Replaced PDF artifact 'नामS' with 'नाम,' in TTS pronunciation input only; verbatim_text preserved."
        )
    text = text.replace(";", ",")
    text = re.sub(r"\s*\n+\s*", " ", text)
    text = re.sub(r"\s+", " ", text).strip()
    return text, " ".join(notes)


def prepare_english_tts(verbatim: str) -> tuple[str, str]:
    lines = [ln.strip() for ln in verbatim.strip().splitlines() if ln.strip()]
    joined_parts: list[str] = []
    for ln in lines:
        if ln[-1] in ".?!:;":
            joined_parts.append(ln)
        else:
            joined_parts.append(ln + ".")
    text = " ".join(joined_parts)
    return text, ""


def run_cmd(cmd: list[str], capture_stderr: bool = True) -> subprocess.CompletedProcess[str]:
    return subprocess.run(
        cmd,
        check=True,
        text=True,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE if capture_stderr else None,
    )


def synth_edge_tts(text: str, voice: str, rate: str, out_mp3: Path, max_attempts: int = 4) -> None:
    last_err: Exception | None = None
    for attempt in range(1, max_attempts + 1):
        try:
            cmd = [
                EDGE_TTS,
                "--voice",
                voice,
                f"--rate={rate}",
                "--text",
                text,
                "--write-media",
                str(out_mp3),
            ]
            subprocess.run(cmd, check=True, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)
            if out_mp3.exists() and out_mp3.stat().st_size > 256:
                return
            raise RuntimeError(f"edge-tts produced empty file: {out_mp3}")
        except Exception as exc:
            last_err = exc
            if attempt < max_attempts:
                delay = 1.5 * (2 ** (attempt - 1))
                print(f"  [retry {attempt}/{max_attempts}] edge-tts error for {out_mp3.name}: {exc} (wait {delay:.1f}s)", file=sys.stderr)
                time.sleep(delay)
    raise RuntimeError(f"edge-tts failed after {max_attempts} attempts for {out_mp3.name}: {last_err}")


def parse_loudnorm_json(stderr: str) -> dict[str, str]:
    matches = re.findall(r"\{[^{}]*\"input_i\"[^{}]*\}", stderr, flags=re.DOTALL)
    if not matches:
        raise RuntimeError(f"Could not find loudnorm JSON in ffmpeg stderr:\n{stderr[-600:]}")
    return json.loads(matches[-1])


def master_voice_to_ogg(
    in_mp3: Path,
    out_ogg: Path,
    sample_rate: int = VOICE_SAMPLE_RATE,
    quality: float = VOICE_VORBIS_QUALITY,
) -> dict[str, Any]:
    """Two-pass EBU R128 loudnorm + pre-encode true-peak limiter + mono OGG Vorbis export + final audit."""
    out_ogg.parent.mkdir(parents=True, exist_ok=True)
    speech_chain = "highpass=f=80,acompressor=threshold=-18dB:ratio=3:attack=10:release=120"

    # Pass 1: Measure input loudness after gentle cleanup (at same target_i as Pass 2 so target_offset matches).
    target_i = TARGET_LUFS + 0.2
    p1_filter = (
        f"{speech_chain},"
        f"loudnorm=I={target_i:.2f}:TP={TARGET_TP_EXPORT}:LRA={TARGET_LRA}:print_format=json"
    )
    p1 = run_cmd([FFMPEG, "-hide_banner", "-y", "-i", str(in_mp3), "-af", p1_filter, "-f", "null", "-"])
    stats = parse_loudnorm_json(p1.stderr)

    # Pass 2: Export normalized mono OGG Vorbis with pre-encode limiter (stepped down if Vorbis rings above -1.0 dBTP).
    tmp_ogg = out_ogg.with_suffix(".tmp.ogg")
    metrics: dict[str, Any] = {}
    makeup_db: float = 0.0
    for _pass_idx in range(3):
        lim_hit = False
        for lim_db in (-2.4, -2.8, -3.2, -3.6, -4.0):
            gain_stage = f",volume={makeup_db:.2f}dB" if abs(makeup_db) > 0.05 else ""
            p2_filter = (
                f"{speech_chain},"
                f"loudnorm=I={target_i:.2f}:TP={TARGET_TP_EXPORT}:LRA={TARGET_LRA}"
                f":measured_I={stats['input_i']}"
                f":measured_TP={stats['input_tp']}"
                f":measured_LRA={stats['input_lra']}"
                f":measured_thresh={stats['input_thresh']}"
                f":offset={stats['target_offset']}"
                f":linear=true,"
                f"aresample={sample_rate}"
                f"{gain_stage},"
                f"alimiter=limit={lim_db:.1f}dB:attack=2:release=40:level=0"
            )
            if tmp_ogg.exists():
                tmp_ogg.unlink()
            run_cmd([
                FFMPEG, "-hide_banner", "-y", "-i", str(in_mp3),
                "-af", p2_filter,
                "-ac", "1", "-ar", str(sample_rate),
                "-c:a", "libvorbis", "-q:a", str(quality),
                str(tmp_ogg),
            ])
            metrics = measure_ogg(tmp_ogg)
            if metrics["true_peak_dbtp"] <= TARGET_TP_LIMIT:
                lim_hit = True
                break
        if lim_hit and abs(metrics["integrated_lufs"] - TARGET_LUFS) <= 0.45:
            break
        delta = TARGET_LUFS - metrics["integrated_lufs"]
        # Apply gentle makeup gain from source MP3 (avoids double Vorbis encoding)
        makeup_db = max(-3.0, min(4.0, makeup_db + delta))

    tmp_ogg.replace(out_ogg)
    metrics["size_bytes"] = out_ogg.stat().st_size
    return metrics


def measure_ogg(ogg_path: Path) -> dict[str, Any]:
    probe = run_cmd([
        FFPROBE, "-v", "error",
        "-select_streams", "a:0",
        "-show_entries", "stream=codec_name,sample_rate,channels:format=duration,size",
        "-of", "json",
        str(ogg_path),
    ])
    pdata = json.loads(probe.stdout)
    stream = pdata["streams"][0]
    fmt = pdata["format"]

    loud = run_cmd([
        FFMPEG, "-hide_banner", "-i", str(ogg_path),
        "-af", f"loudnorm=I={TARGET_LUFS}:TP={TARGET_TP_LIMIT}:LRA={TARGET_LRA}:print_format=json",
        "-f", "null", "-",
    ])
    lstats = parse_loudnorm_json(loud.stderr)
    def finite_or_none(val: str) -> float | None:
        num = float(val)
        return round(num, 2) if math.isfinite(num) else None

    lufs_val = finite_or_none(lstats["input_i"])
    tp_val = finite_or_none(lstats["input_tp"])
    lra_val = finite_or_none(lstats["input_lra"])
    return {
        "codec": str(stream.get("codec_name", "")),
        "sample_rate": int(stream.get("sample_rate", 0)),
        "channels": int(stream.get("channels", 0)),
        "duration_sec": round(float(fmt.get("duration", 0.0)), 3),
        "size_bytes": int(fmt.get("size", ogg_path.stat().st_size)),
        "integrated_lufs": lufs_val,
        "true_peak_dbtp": tp_val,
        "lra_lu": lra_val,
    }


def write_wav_mono(path: Path, samples: np.ndarray, sample_rate: int) -> None:
    clipped = np.clip(samples, -1.0, 1.0)
    pcm16 = (clipped * 32767.0).astype(np.int16)
    with wave.open(str(path), "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(sample_rate)
        wf.writeframes(pcm16.tobytes())


def encode_wav_to_ogg(wav_path: Path, out_ogg: Path, sample_rate: int, quality: float, af: str = "") -> dict[str, Any]:
    out_ogg.parent.mkdir(parents=True, exist_ok=True)
    tmp_ogg = out_ogg.with_suffix(".tmp.ogg")
    cmd = [FFMPEG, "-hide_banner", "-y", "-i", str(wav_path)]
    if af:
        cmd += ["-af", af]
    cmd += [
        "-ac", "1", "-ar", str(sample_rate),
        "-c:a", "libvorbis", "-q:a", str(quality),
        str(tmp_ogg),
    ]
    run_cmd(cmd)
    tmp_ogg.replace(out_ogg)
    return measure_ogg(out_ogg)


def generate_sfx_and_ambience(tmp_dir: Path) -> tuple[list[dict[str, Any]], list[dict[str, Any]]]:
    """Synthesize subtle UI SFX and seamless lab ambience purely via numpy + wave + ffmpeg."""
    sr = 32000
    rng = np.random.default_rng(20261228)
    sfx_entries: list[dict[str, Any]] = []

    # 1. Hover tick: crisp 48ms tactile tick
    dur = 0.048
    t = np.linspace(0.0, dur, int(sr * dur), endpoint=False)
    freq = np.linspace(1520.0, 880.0, t.size)
    phase = 2.0 * np.pi * np.cumsum(freq) / sr
    env = np.sin(np.pi * np.clip(t / 0.004, 0.0, 1.0) * 0.5) * np.exp(-t * 95.0)
    air = rng.normal(0.0, 0.12, t.size) * np.exp(-t * 220.0)
    sig = 0.36 * (np.sin(phase) * env + air)
    wav_hover = tmp_dir / "sfx_hover_tick.wav"
    out_hover = CUES_DIR / "sfx_hover_tick.ogg"
    write_wav_mono(wav_hover, sig, sr)
    m_hover = encode_wav_to_ogg(wav_hover, out_hover, sr, 4.0, "highpass=f=220,alimiter=limit=0.7:level=0")
    sfx_entries.append({
        "sfx_id": "hover",
        "filename": out_hover.name,
        "res_path": f"res://assests/audio/cues/{out_hover.name}",
        "description": "Subtle tactile hover tick for VR/desktop UI controls",
        **m_hover,
    })

    # 2. Select chime: warm 260ms soft C5 + G5 + C6 harmonic bell
    dur = 0.26
    t = np.linspace(0.0, dur, int(sr * dur), endpoint=False)
    attack = np.clip(t / 0.006, 0.0, 1.0)
    bell = (
        0.58 * np.sin(2.0 * np.pi * 523.25 * t) * np.exp(-t * 14.0)
        + 0.28 * np.sin(2.0 * np.pi * 783.99 * t) * np.exp(-t * 19.0)
        + 0.14 * np.sin(2.0 * np.pi * 1046.50 * t) * np.exp(-t * 26.0)
    )
    sig = 0.42 * attack * bell
    wav_sel = tmp_dir / "sfx_select_chime.wav"
    out_sel = CUES_DIR / "sfx_select_chime.ogg"
    write_wav_mono(wav_sel, sig, sr)
    m_sel = encode_wav_to_ogg(wav_sel, out_sel, sr, 4.0, "alimiter=limit=0.75:level=0")
    sfx_entries.append({
        "sfx_id": "select",
        "filename": out_sel.name,
        "res_path": f"res://assests/audio/cues/{out_sel.name}",
        "description": "Soft dual-harmonic confirmation chime on button/layer selection",
        **m_sel,
    })

    # 3. Layer slide: smooth 380ms soft air sweep + gentle sine glide
    dur = 0.38
    t = np.linspace(0.0, dur, int(sr * dur), endpoint=False)
    noise = rng.normal(0.0, 1.0, t.size)
    # Gentle moving average smoothing for soft velvet air texture
    kernel = np.hanning(31)
    kernel /= kernel.sum()
    smooth_noise = np.convolve(noise, kernel, mode="same")
    env = np.sin(np.pi * (t / dur)) ** 1.6
    glide_freq = np.linspace(210.0, 340.0, t.size)
    glide = np.sin(2.0 * np.pi * np.cumsum(glide_freq) / sr)
    sig = 0.30 * env * (0.65 * smooth_noise + 0.35 * glide)
    wav_slide = tmp_dir / "sfx_layer_slide.wav"
    out_slide = CUES_DIR / "sfx_layer_slide.ogg"
    write_wav_mono(wav_slide, sig, sr)
    m_slide = encode_wav_to_ogg(wav_slide, out_slide, sr, 4.0, "bandpass=f=480:width_type=h:w=520,alimiter=limit=0.75:level=0")
    sfx_entries.append({
        "sfx_id": "slide",
        "filename": out_slide.name,
        "res_path": f"res://assests/audio/cues/{out_slide.name}",
        "description": "Airy layer-separation slide cue for explode/assemble transitions",
        **m_slide,
    })

    # 4. Seamless 12.0s warm chamber ambience bed (tanpura-inspired A2 + E3 + A3 soft drone)
    dur_amb = 12.0
    n_amb = int(sr * dur_amb)
    t_amb = np.linspace(0.0, dur_amb, n_amb, endpoint=False)
    # Exact integer cycles in 12.0s so loop wraps with zero discontinuity
    f_root = 108.0      # 1296 cycles in 12s
    f_fifth = 162.0     # 1944 cycles in 12s
    f_oct = 216.0       # 2592 cycles in 12s
    lfo1 = 0.72 + 0.28 * np.sin(2.0 * np.pi * (2.0 / dur_amb) * t_amb)
    lfo2 = 0.65 + 0.35 * np.sin(2.0 * np.pi * (3.0 / dur_amb) * t_amb + 1.1)
    drone = (
        0.55 * np.sin(2.0 * np.pi * f_root * t_amb) * lfo1
        + 0.30 * np.sin(2.0 * np.pi * f_fifth * t_amb) * lfo2
        + 0.12 * np.sin(2.0 * np.pi * f_oct * t_amb) * (0.7 + 0.3 * np.sin(2.0 * np.pi * (1.0 / dur_amb) * t_amb + 2.2))
    )
    # Subtle periodic room air shimmer
    air_raw = rng.normal(0.0, 0.04, n_amb)
    k_amb = np.hanning(129)
    k_amb /= k_amb.sum()
    air_smooth = np.convolve(np.tile(air_raw, 2), k_amb, mode="same")[:n_amb]
    amb_sig = 0.10 * (drone + air_smooth)
    wav_amb = tmp_dir / "lab_ambience.wav"
    out_amb = AMBIENCE_DIR / "lab_ambience.ogg"
    write_wav_mono(wav_amb, amb_sig, sr)
    m_amb = encode_wav_to_ogg(wav_amb, out_amb, sr, 3.0, "lowpass=f=900,volume=-4dB")
    ambience_entries = [{
        "id": "lab_ambience",
        "filename": out_amb.name,
        "res_path": f"res://assests/audio/ambience/{out_amb.name}",
        "loop": True,
        "description": "Seamless 12s warm chamber ambience bed (ducks automatically under Voice bus)",
        **m_amb,
    }]

    return sfx_entries, ambience_entries


def process_voice_job(job: dict[str, Any], tmp_dir: Path, skip_existing: bool) -> dict[str, Any]:
    out_ogg: Path = job["out_path"]
    if skip_existing and out_ogg.exists() and out_ogg.stat().st_size > 1024:
        metrics = measure_ogg(out_ogg)
    else:
        tmp_mp3 = tmp_dir / f"{out_ogg.stem}.mp3"
        synth_edge_tts(job["tts_text"], job["voice"], job["rate"], tmp_mp3)
        metrics = master_voice_to_ogg(tmp_mp3, out_ogg, sample_rate=VOICE_SAMPLE_RATE, quality=VOICE_VORBIS_QUALITY)
        if tmp_mp3.exists():
            tmp_mp3.unlink()

    record = {k: v for k, v in job.items() if k not in {"out_path"}}
    record.update(metrics)
    return record


def main() -> int:
    parser = argparse.ArgumentParser(description="Generate Twacha-Shareera audio assets.")
    parser.add_argument("--skip-existing", action="store_true", help="Keep already-generated OGG files and re-measure them.")
    parser.add_argument("--workers", type=int, default=3, help="Concurrent edge-tts workers.")
    args = parser.parse_args()

    verbatim_data = json.loads(VERBATIM_JSON.read_text(encoding="utf-8"))
    scenes: list[dict[str, Any]] = verbatim_data["scenes"]
    if len(scenes) != 12:
        raise ValueError(f"Expected 12 scenes in verbatim JSON, got {len(scenes)}")

    for d in (SHLOKAS_DIR, NARRATION_DIR, CUES_DIR, AMBIENCE_DIR):
        d.mkdir(parents=True, exist_ok=True)

    jobs: list[dict[str, Any]] = []

    for scene in scenes:
        num = int(scene["number"])
        cid = str(scene["id"])
        shloka_verbatim = str(scene.get("shloka", "")).strip()
        if shloka_verbatim:
            tts_text, note = prepare_shloka_tts(shloka_verbatim)
            fname = f"ch{num:02d}_shloka.ogg"
            jobs.append({
                "kind": "shlokas",
                "chapter_id": cid,
                "number": num,
                "filename": fname,
                "res_path": f"res://assests/audio/shlokas/{fname}",
                "out_path": SHLOKAS_DIR / fname,
                "replaceable": True,
                "voice": SHLOKA_VOICE,
                "rate": SHLOKA_RATE,
                "verbatim_text": shloka_verbatim,
                "tts_text": tts_text,
                "pronunciation_note": note,
            })

        narration_verbatim = str(scene.get("narration", "")).strip()
        if narration_verbatim:
            tts_text, note = prepare_english_tts(narration_verbatim)
            fname = f"ch{num:02d}_narration.ogg"
            jobs.append({
                "kind": "narration",
                "chapter_id": cid,
                "number": num,
                "filename": fname,
                "res_path": f"res://assests/audio/narration/{fname}",
                "out_path": NARRATION_DIR / fname,
                "replaceable": True,
                "voice": NARRATION_VOICE,
                "rate": NARRATION_RATE,
                "verbatim_text": narration_verbatim,
                "tts_text": tts_text,
                "pronunciation_note": note,
            })

    for cue in REACTIVE_CUES:
        fname = str(cue["filename"])
        jobs.append({
            "kind": "cues",
            "event_id": str(cue["event_id"]),
            "aliases": list(cue["aliases"]),
            "filename": fname,
            "res_path": f"res://assests/audio/cues/{fname}",
            "out_path": CUES_DIR / fname,
            "replaceable": True,
            "voice": CUE_VOICE,
            "rate": CUE_RATE,
            "verbatim_text": str(cue["text"]),
            "tts_text": str(cue["text"]),
            "pronunciation_note": "",
        })

    print(f"Generating {len(jobs)} voice clips with edge-tts + two-pass loudnorm ({TARGET_LUFS} LUFS, <= {TARGET_TP_LIMIT} dBTP)...")
    results_by_kind: dict[str, list[dict[str, Any]]] = {
        "shlokas": [],
        "narration": [],
        "cues": [],
    }

    with tempfile.TemporaryDirectory(prefix="twacha_audio_") as tmp_str:
        tmp_dir = Path(tmp_str)
        with ThreadPoolExecutor(max_workers=max(1, args.workers)) as pool:
            futs = {pool.submit(process_voice_job, job, tmp_dir, args.skip_existing): job for job in jobs}
            for fut in as_completed(futs):
                rec = fut.result()
                kind = str(rec.pop("kind"))
                results_by_kind[kind].append(rec)
                lufs_s = f"{rec['integrated_lufs']:.2f} LUFS" if rec["integrated_lufs"] is not None else "n/a LUFS"
                tp_s = f"{rec['true_peak_dbtp']:.2f} dBTP" if rec["true_peak_dbtp"] is not None else "n/a dBTP"
                print(
                    f"  [{kind}] {rec['filename']}: "
                    f"{rec['duration_sec']:.2f}s | {rec['size_bytes']/1024:.1f} KB | "
                    f"{lufs_s} | {tp_s}"
                )

        print("Synthesizing UI SFX and lab ambience (numpy + wave + ffmpeg)...")
        sfx_entries, ambience_entries = generate_sfx_and_ambience(tmp_dir)
        for item in sfx_entries + ambience_entries:
            lufs_s = f"{item['integrated_lufs']:.2f} LUFS" if item["integrated_lufs"] is not None else "n/a (sub-400ms)"
            tp_s = f"{item['true_peak_dbtp']:.2f} dBTP" if item["true_peak_dbtp"] is not None else "n/a"
            print(
                f"  [synth] {item['filename']}: "
                f"{item['duration_sec']:.2f}s | {item['size_bytes']/1024:.1f} KB | "
                f"{lufs_s} | {tp_s}"
            )

    results_by_kind["shlokas"].sort(key=lambda r: int(r["number"]))
    results_by_kind["narration"].sort(key=lambda r: int(r["number"]))
    cue_order = {c["event_id"]: i for i, c in enumerate(REACTIVE_CUES)}
    results_by_kind["cues"].sort(key=lambda r: cue_order.get(str(r["event_id"]), 999))

    all_entries = (
        results_by_kind["shlokas"]
        + results_by_kind["narration"]
        + results_by_kind["cues"]
        + sfx_entries
        + ambience_entries
    )
    total_bytes = sum(int(r["size_bytes"]) for r in all_entries)
    total_dur = round(sum(float(r["duration_sec"]) for r in all_entries), 2)

    manifest = {
        "schema_version": 1,
        "source_verbatim_json": "data/chapters_source_verbatim.json",
        "generator": "tools/audio/generate_audio.py",
        "normalization": {
            "method": "two-pass ffmpeg EBU R128 loudnorm",
            "target_integrated_lufs": TARGET_LUFS,
            "target_true_peak_dbtp": TARGET_TP_LIMIT,
            "export_true_peak_dbtp_pre_vorbis": TARGET_TP_EXPORT,
            "target_lra_lu": TARGET_LRA,
            "voice_format": "OGG Vorbis mono 32000 Hz q=5",
            "synth_format": "OGG Vorbis mono 32000 Hz q=4/3",
        },
        "voices": {
            "shlokas": {"voice": SHLOKA_VOICE, "rate": SHLOKA_RATE},
            "narration": {"voice": NARRATION_VOICE, "rate": NARRATION_RATE},
            "cues": {"voice": CUE_VOICE, "rate": CUE_RATE},
        },
        "replacement_guide": (
            "To replace placeholder Sanskrit shlokas with real studio recordings with zero code changes, "
            "overwrite assests/audio/shlokas/chXX_shloka.ogg (or place chXX_shloka.wav after removing the .ogg), "
            "keeping mono/stereo 24-48 kHz normalized near -14 LUFS / -1.0 dBTP, then re-import in Godot."
        ),
        "shlokas": results_by_kind["shlokas"],
        "narration": results_by_kind["narration"],
        "cues": results_by_kind["cues"],
        "sfx": sfx_entries,
        "ambience": ambience_entries,
        "totals": {
            "clip_count": len(all_entries),
            "shloka_count": len(results_by_kind["shlokas"]),
            "narration_count": len(results_by_kind["narration"]),
            "cue_count": len(results_by_kind["cues"]),
            "sfx_count": len(sfx_entries),
            "ambience_count": len(ambience_entries),
            "total_bytes": total_bytes,
            "total_mb": round(total_bytes / (1024.0 * 1024.0), 3),
            "total_duration_sec": total_dur,
        },
    }
    MANIFEST_PATH.write_text(json.dumps(manifest, indent=2, ensure_ascii=False, allow_nan=False) + "\n", encoding="utf-8")

    # Report any voice clip drifting outside +/- 0.5 LU or > -1.0 dBTP
    warnings: list[str] = []
    for group in ("shlokas", "narration", "cues"):
        for r in results_by_kind[group]:
            if r["integrated_lufs"] is None or abs(float(r["integrated_lufs"]) - TARGET_LUFS) > 0.5:
                warnings.append(f"{r['filename']}: LUFS {r['integrated_lufs']} (outside +/-0.5 of {TARGET_LUFS})")
            if r["true_peak_dbtp"] is None or float(r["true_peak_dbtp"]) > TARGET_TP_LIMIT:
                warnings.append(f"{r['filename']}: TP {r['true_peak_dbtp']} dBTP (> {TARGET_TP_LIMIT})")

    print(
        f"\nDONE: {manifest['totals']['clip_count']} clips, "
        f"{manifest['totals']['total_mb']:.3f} MB total, "
        f"{total_dur:.1f}s total duration -> {MANIFEST_PATH.relative_to(ROOT)}"
    )
    if warnings:
        print("LOUDNESS WARNINGS:")
        for w in warnings:
            print("  - " + w)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
