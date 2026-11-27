"""Motion Forge pitch-contour analyzer: detects rising, flat, or falling intonation at segment endings."""

from __future__ import annotations

import argparse
import array
import json
import math
import os
import shutil
import statistics
import subprocess
import sys
import tempfile
import wave
from pathlib import Path

try:
    import numpy as np  # type: ignore
except ImportError:
    np = None


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Measure F0 intonation contour (rising | flat | falling) at the end of each speech segment."
    )
    parser.add_argument("--audio", required=True, help="Input audio file (.wav or ffmpeg-supported)")
    parser.add_argument(
        "--timestamps",
        default="",
        help="Optional *_timestamps.json with 'segments' (or 'words'); analyzes full audio if omitted",
    )
    parser.add_argument("--out", default="", help="Optional output JSON file path")
    parser.add_argument(
        "--tail-seconds",
        type=float,
        default=0.45,
        help="Duration at the end of each segment to inspect for F0 contour (default: 0.45)",
    )
    parser.add_argument(
        "--threshold-semitones",
        type=float,
        default=1.0,
        help="Minimum +/- semitone shift to classify as rising or falling (default: 1.0)",
    )
    parser.add_argument("--f0-min", type=float, default=65.0, help="Minimum pitch F0 in Hz (default: 65)")
    parser.add_argument("--f0-max", type=float, default=400.0, help="Maximum pitch F0 in Hz (default: 400)")
    parser.add_argument("--ffmpeg", default="", help="Optional path to ffmpeg for non-WAV audio")
    return parser.parse_args()


def load_mono_pcm16(audio_path: Path, explicit_ffmpeg: str) -> tuple[int, list[float]]:
    tmp_dir: Path | None = None
    wav_path = audio_path
    try:
        need_convert = audio_path.suffix.lower() != ".wav"
        if not need_convert:
            try:
                with wave.open(str(audio_path), "rb") as wf:
                    if wf.getcomptype() != "NONE" or wf.getsampwidth() != 2:
                        need_convert = True
            except Exception:
                need_convert = True

        if need_convert:
            ffmpeg_bin = explicit_ffmpeg if (explicit_ffmpeg and Path(explicit_ffmpeg).is_file()) else shutil.which("ffmpeg")
            if not ffmpeg_bin:
                raise RuntimeError("Non-PCM WAV or compressed audio requires ffmpeg in PATH or --ffmpeg.")
            tmp_dir = Path(tempfile.mkdtemp(prefix="mf_pitch_"))
            wav_path = tmp_dir / "mono16k.wav"
            res = subprocess.run(
                [ffmpeg_bin, "-v", "error", "-y", "-i", str(audio_path), "-ac", "1", "-ar", "16000", "-acodec", "pcm_s16le", str(wav_path)],
                capture_output=True,
                text=True,
            )
            if res.returncode != 0:
                raise RuntimeError(f"ffmpeg decode failed: {res.stderr}")

        with wave.open(str(wav_path), "rb") as wf:
            channels = wf.getnchannels()
            framerate = wf.getframerate()
            raw = wf.readframes(wf.getnframes())

        pcm = array.array("h")
        pcm.frombytes(raw)
        if sys.byteorder != "little":
            pcm.byteswap()

        if channels == 1:
            mono = [s / 32768.0 for s in pcm]
        else:
            total_frames = len(pcm) // channels
            mono = [0.0] * total_frames
            inv = 1.0 / (32768.0 * channels)
            for f in range(total_frames):
                base = f * channels
                acc = 0
                for ch in range(channels):
                    acc += pcm[base + ch]
                mono[f] = acc * inv
        return framerate, mono
    finally:
        if tmp_dir is not None and tmp_dir.exists():
            shutil.rmtree(tmp_dir, ignore_errors=True)


def estimate_f0_frame(
    frame: list[float] | "np.ndarray",
    sr: int,
    min_lag: int,
    max_lag: int,
) -> tuple[float | None, float]:
    """Return (f0_hz, normalized_correlation) for a single audio frame."""
    n = len(frame)
    if n <= max_lag + 2:
        return None, 0.0

    if np is not None:
        arr = frame if isinstance(frame, np.ndarray) else np.asarray(frame, dtype=np.float64)
        rms = float(np.sqrt(np.mean(arr * arr)))
        if rms < 0.012:
            return None, 0.0
        arr = arr - np.mean(arr)
        energy = float(np.dot(arr, arr))
        if energy <= 1e-12:
            return None, 0.0

        corr = np.correlate(arr, arr, mode="full")[n - 1 :]
        best_lag = -1
        best_r = -1.0
        for lag in range(min_lag, min(max_lag + 1, n - 1)):
            a = arr[: n - lag]
            b = arr[lag:]
            denom = float(np.sqrt(np.dot(a, a) * np.dot(b, b)))
            if denom <= 1e-12:
                continue
            r = float(corr[lag] / denom)
            if r > best_r:
                best_r = r
                best_lag = lag
        if best_lag <= 0 or best_r < 0.45:
            return None, max(0.0, best_r)
        return sr / best_lag, best_r

    # Pure Python stdlib fallback
    mean = sum(frame) / n
    centered = [x - mean for x in frame]
    rms = math.sqrt(sum(x * x for x in centered) / n)
    if rms < 0.012:
        return None, 0.0

    best_lag = -1
    best_r = -1.0
    for lag in range(min_lag, min(max_lag + 1, n - 1)):
        limit = n - lag
        num = 0.0
        ea = 0.0
        eb = 0.0
        for i in range(limit):
            a = centered[i]
            b = centered[i + lag]
            num += a * b
            ea += a * a
            eb += b * b
        denom = math.sqrt(ea * eb)
        if denom <= 1e-12:
            continue
        r = num / denom
        if r > best_r:
            best_r = r
            best_lag = lag

    if best_lag <= 0 or best_r < 0.45:
        return None, max(0.0, best_r)
    return sr / best_lag, best_r


def analyze_segment_tail(
    samples: list[float] | "np.ndarray",
    sr: int,
    seg_start: float,
    seg_end: float,
    tail_seconds: float,
    threshold_st: float,
    f0_min: float,
    f0_max: float,
) -> dict:
    win_start = max(seg_start, seg_end - tail_seconds)
    s0 = max(0, int(round(win_start * sr)))
    s1 = min(len(samples), int(round(seg_end * sr)))

    frame_len = max(64, int(round(0.032 * sr)))
    hop_len = max(32, int(round(0.010 * sr)))
    min_lag = max(2, int(sr / f0_max))
    max_lag = max(min_lag + 1, int(sr / f0_min))

    f0_values: list[float] = []
    confs: list[float] = []
    for pos in range(s0, max(s0, s1 - frame_len + 1), hop_len):
        f0, conf = estimate_f0_frame(samples[pos : pos + frame_len], sr, min_lag, max_lag)
        if f0 is not None:
            f0_values.append(f0)
            confs.append(conf)

    if len(f0_values) < 4:
        return {
            "contour": "flat",
            "delta_semitones": 0.0,
            "f0_start_hz": round(f0_values[0], 1) if f0_values else None,
            "f0_end_hz": round(f0_values[-1], 1) if f0_values else None,
            "voiced_frames": len(f0_values),
            "confidence": round(sum(confs) / len(confs), 3) if confs else 0.0,
        }

    # Light 3-point median smoothing to suppress single-frame octave jumps
    smoothed = list(f0_values)
    for i in range(1, len(f0_values) - 1):
        smoothed[i] = statistics.median(f0_values[i - 1 : i + 2])

    mid = len(smoothed) // 2
    f0_first = statistics.median(smoothed[:mid])
    f0_second = statistics.median(smoothed[mid:])
    delta_st = 12.0 * math.log2(f0_second / f0_first) if f0_first > 0 and f0_second > 0 else 0.0

    if delta_st >= threshold_st:
        contour = "rising"
    elif delta_st <= -threshold_st:
        contour = "falling"
    else:
        contour = "flat"

    return {
        "contour": contour,
        "delta_semitones": round(delta_st, 2),
        "f0_start_hz": round(f0_first, 1),
        "f0_end_hz": round(f0_second, 1),
        "voiced_frames": len(f0_values),
        "confidence": round(sum(confs) / len(confs), 3),
    }


def extract_segments(ts_path: str, total_dur: float) -> list[dict]:
    if not ts_path:
        return [{"index": 0, "start": 0.0, "end": round(total_dur, 3), "text": ""}]

    with open(ts_path, "r", encoding="utf-8") as fh:
        data = json.load(fh)

    if isinstance(data.get("segments"), list) and data["segments"]:
        return [
            {
                "index": seg.get("index", idx),
                "start": float(seg["start"]),
                "end": float(seg["end"]),
                "text": seg.get("text", ""),
            }
            for idx, seg in enumerate(data["segments"])
        ]

    if isinstance(data.get("words"), list) and data["words"]:
        words = data["words"]
        return [
            {
                "index": 0,
                "start": float(words[0]["start"]),
                "end": float(words[-1]["end"]),
                "text": " ".join(str(w.get("word", "")) for w in words).strip(),
            }
        ]

    return [{"index": 0, "start": 0.0, "end": round(total_dur, 3), "text": ""}]


def main() -> int:
    args = parse_args()
    audio_path = Path(args.audio).resolve()
    if not audio_path.is_file():
        print(f"Error: audio file not found: {audio_path}", file=sys.stderr)
        return 1

    try:
        sr, mono_list = load_mono_pcm16(audio_path, args.ffmpeg)
    except Exception as exc:
        print(f"Error loading audio: {exc}", file=sys.stderr)
        return 2

    total_dur = len(mono_list) / sr if sr > 0 else 0.0
    samples = np.asarray(mono_list, dtype=np.float64) if np is not None else mono_list

    segments = extract_segments(args.timestamps, total_dur)
    results = []
    for seg in segments:
        metrics = analyze_segment_tail(
            samples=samples,
            sr=sr,
            seg_start=seg["start"],
            seg_end=seg["end"],
            tail_seconds=args.tail_seconds,
            threshold_st=args.threshold_semitones,
            f0_min=args.f0_min,
            f0_max=args.f0_max,
        )
        results.append(
            {
                "index": seg["index"],
                "start": round(seg["start"], 3),
                "end": round(seg["end"], 3),
                "text": seg["text"],
                **metrics,
            }
        )

    payload = {
        "audio": audio_path.name,
        "sample_rate": sr,
        "duration": round(total_dur, 3),
        "threshold_semitones": args.threshold_semitones,
        "segments": results,
    }

    if args.out:
        out_path = Path(args.out).resolve()
        out_path.parent.mkdir(parents=True, exist_ok=True)
        tmp_path = out_path.with_name(f".{out_path.name}.tmp")
        with open(tmp_path, "w", encoding="utf-8") as fh:
            json.dump(payload, fh, ensure_ascii=False, indent=2)
        os.replace(tmp_path, out_path)

    print(json.dumps(payload, ensure_ascii=False, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
