"""Motion Forge silence trimmer: compresses long pauses and remaps word/segment timestamps."""

from __future__ import annotations

import argparse
import array
import json
import math
import os
import shutil
import subprocess
import sys
import tempfile
import wave
from pathlib import Path


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Detect and compress silences above --max-silence-ms and remap *_timestamps.json."
    )
    parser.add_argument("--audio", required=True, help="Input audio file (.wav or ffmpeg-supported)")
    parser.add_argument(
        "--out",
        default="",
        help="Output audio path (default: <audio_stem>_trimmed<ext>)",
    )
    parser.add_argument(
        "--max-silence-ms",
        type=float,
        default=350.0,
        help="Maximum allowed pause duration in ms before compression (default: 350)",
    )
    parser.add_argument(
        "--keep-silence-ms",
        type=float,
        default=160.0,
        help="Target pause duration in ms to retain when compressing (default: 160)",
    )
    parser.add_argument(
        "--threshold-db",
        type=float,
        default=-40.0,
        help="RMS silence threshold in dBFS (default: -40.0)",
    )
    parser.add_argument(
        "--timestamps",
        default="",
        help="Optional input *_timestamps.json to remap",
    )
    parser.add_argument(
        "--timestamps-out",
        default="",
        help="Optional output JSON path for remapped timestamps",
    )
    parser.add_argument(
        "--ffmpeg",
        default="",
        help="Optional path to ffmpeg executable (needed only for non-PCM WAV formats)",
    )
    return parser.parse_args()


def find_ffmpeg(explicit: str) -> str | None:
    if explicit:
        p = Path(explicit)
        return str(p) if p.is_file() else None
    return shutil.which("ffmpeg")


def read_pcm16_wav(wav_path: Path) -> tuple[int, int, array.array]:
    with wave.open(str(wav_path), "rb") as wf:
        channels = wf.getnchannels()
        sampwidth = wf.getsampwidth()
        framerate = wf.getframerate()
        comptype = wf.getcomptype()
        if comptype != "NONE" or sampwidth != 2:
            raise ValueError(f"Unsupported WAV format (comptype={comptype}, sampwidth={sampwidth})")
        raw = wf.readframes(wf.getnframes())
    samples = array.array("h")
    samples.frombytes(raw)
    if sys.byteorder != "little":
        samples.byteswap()
    return framerate, channels, samples


def write_pcm16_wav(wav_path: Path, framerate: int, channels: int, samples: array.array) -> None:
    out = array.array("h", samples)
    if sys.byteorder != "little":
        out.byteswap()
    wav_path.parent.mkdir(parents=True, exist_ok=True)
    tmp_path = wav_path.with_name(f".{wav_path.name}.tmp")
    with wave.open(str(tmp_path), "wb") as wf:
        wf.setnchannels(channels)
        wf.setsampwidth(2)
        wf.setframerate(framerate)
        wf.writeframes(out.tobytes())
    os.replace(tmp_path, wav_path)


def detect_silence_intervals(
    samples: array.array,
    framerate: int,
    channels: int,
    threshold_db: float,
    window_ms: float = 10.0,
) -> list[tuple[int, int]]:
    total_frames = len(samples) // channels
    win_frames = max(1, int(round(framerate * (window_ms / 1000.0))))
    threshold_amp = 32768.0 * (10.0 ** (threshold_db / 20.0))
    threshold_sq = threshold_amp * threshold_amp

    silent_windows: list[tuple[int, int, bool]] = []
    for f0 in range(0, total_frames, win_frames):
        f1 = min(total_frames, f0 + win_frames)
        s0 = f0 * channels
        s1 = f1 * channels
        count = s1 - s0
        if count <= 0:
            continue
        sum_sq = 0.0
        for idx in range(s0, s1):
            v = samples[idx]
            sum_sq += v * v
        mean_sq = sum_sq / count
        silent_windows.append((f0, f1, mean_sq < threshold_sq))

    intervals: list[tuple[int, int]] = []
    cur_start: int | None = None
    cur_end: int = 0
    for f0, f1, is_silent in silent_windows:
        if is_silent:
            if cur_start is None:
                cur_start = f0
            cur_end = f1
        elif cur_start is not None:
            intervals.append((cur_start, cur_end))
            cur_start = None
    if cur_start is not None:
        intervals.append((cur_start, cur_end))
    return intervals


def apply_edge_fade(buf: array.array, channels: int, start_frame: int, fade_frames: int, fade_in: bool) -> None:
    if fade_frames <= 1:
        return
    total_frames = len(buf) // channels
    for i in range(fade_frames):
        f = start_frame + i
        if f < 0 or f >= total_frames:
            continue
        gain = (i / fade_frames) if fade_in else (1.0 - (i / fade_frames))
        base = f * channels
        for ch in range(channels):
            buf[base + ch] = int(round(buf[base + ch] * gain))


def compress_silences(
    samples: array.array,
    framerate: int,
    channels: int,
    max_silence_ms: float,
    keep_silence_ms: float,
    threshold_db: float,
) -> tuple[array.array, list[tuple[float, float]]]:
    total_frames = len(samples) // channels
    max_frames = max(1, int(round(framerate * (max_silence_ms / 1000.0))))
    keep_ms = min(max_silence_ms, max(0.0, keep_silence_ms))
    keep_frames = int(round(framerate * (keep_ms / 1000.0)))
    head_keep = keep_frames // 2
    tail_keep = keep_frames - head_keep
    fade_frames = min(int(round(framerate * 0.005)), max(1, head_keep // 2), max(1, tail_keep // 2))

    silences = detect_silence_intervals(samples, framerate, channels, threshold_db)
    removed_frames: list[tuple[int, int]] = []
    for s_start, s_end in silences:
        if (s_end - s_start) > max_frames:
            cut_start = s_start + head_keep
            cut_end = s_end - tail_keep
            if cut_end > cut_start:
                removed_frames.append((cut_start, cut_end))

    if not removed_frames:
        return samples, []

    out = array.array("h")
    cursor = 0
    for cut_start, cut_end in removed_frames:
        if cut_start > cursor:
            seg = array.array("h", samples[cursor * channels : cut_start * channels])
            if cursor > 0 and tail_keep > 0 and fade_frames > 1:
                apply_edge_fade(seg, channels, 0, fade_frames, fade_in=True)
            if head_keep > 0 and fade_frames > 1:
                seg_frames = len(seg) // channels
                apply_edge_fade(seg, channels, max(0, seg_frames - fade_frames), fade_frames, fade_in=False)
            out.extend(seg)
        cursor = cut_end

    if cursor < total_frames:
        tail = array.array("h", samples[cursor * channels : total_frames * channels])
        if tail_keep > 0 and fade_frames > 1:
            apply_edge_fade(tail, channels, 0, fade_frames, fade_in=True)
        out.extend(tail)

    removed_sec = [(s / framerate, e / framerate) for s, e in removed_frames]
    return out, removed_sec


def remap_time(t: float, removed_sec: list[tuple[float, float]]) -> float:
    shift = 0.0
    for c_start, c_end in removed_sec:
        if t <= c_start:
            break
        if t >= c_end:
            shift += c_end - c_start
        else:
            shift += t - c_start
            break
    return round(max(0.0, t - shift), 3)


def remap_timestamps_data(data: dict, removed_sec: list[tuple[float, float]], new_duration: float) -> dict:
    remapped = dict(data)
    remapped["duration"] = round(new_duration, 3)

    if isinstance(remapped.get("words"), list):
        new_words = []
        for w in remapped["words"]:
            item = dict(w)
            if "start" in item:
                item["start"] = remap_time(float(item["start"]), removed_sec)
            if "end" in item:
                item["end"] = max(item.get("start", 0.0), remap_time(float(item["end"]), removed_sec))
            new_words.append(item)
        remapped["words"] = new_words

    if isinstance(remapped.get("segments"), list):
        new_segments = []
        for seg in remapped["segments"]:
            s_item = dict(seg)
            if "start" in s_item:
                s_item["start"] = remap_time(float(s_item["start"]), removed_sec)
            if "end" in s_item:
                s_item["end"] = max(s_item.get("start", 0.0), remap_time(float(s_item["end"]), removed_sec))
            if isinstance(s_item.get("words"), list):
                seg_words = []
                for w in s_item["words"]:
                    w_item = dict(w)
                    if "start" in w_item:
                        w_item["start"] = remap_time(float(w_item["start"]), removed_sec)
                    if "end" in w_item:
                        w_item["end"] = max(
                            w_item.get("start", 0.0), remap_time(float(w_item["end"]), removed_sec)
                        )
                    seg_words.append(w_item)
                s_item["words"] = seg_words
            new_segments.append(s_item)
        remapped["segments"] = new_segments

    remapped["silence_cuts"] = [
        {"start": round(s, 3), "end": round(e, 3), "removed": round(e - s, 3)}
        for s, e in removed_sec
    ]
    return remapped


def main() -> int:
    args = parse_args()
    audio_path = Path(args.audio).resolve()
    if not audio_path.is_file():
        print(f"Error: audio file not found: {audio_path}", file=sys.stderr)
        return 1

    out_path = (
        Path(args.out).resolve()
        if args.out
        else audio_path.with_name(f"{audio_path.stem}_trimmed{audio_path.suffix}")
    )

    ffmpeg_bin = find_ffmpeg(args.ffmpeg)
    tmp_dir: Path | None = None
    try:
        use_direct_wav = False
        if audio_path.suffix.lower() == ".wav":
            try:
                framerate, channels, samples = read_pcm16_wav(audio_path)
                use_direct_wav = True
            except Exception:
                use_direct_wav = False

        if not use_direct_wav:
            if not ffmpeg_bin:
                print(
                    "Error: non-PCM WAV or compressed audio requires ffmpeg in PATH or via --ffmpeg.",
                    file=sys.stderr,
                )
                return 2
            tmp_dir = Path(tempfile.mkdtemp(prefix="mf_trim_"))
            decoded_wav = tmp_dir / "input.wav"
            res = subprocess.run(
                [ffmpeg_bin, "-v", "error", "-y", "-i", str(audio_path), "-acodec", "pcm_s16le", str(decoded_wav)],
                capture_output=True,
                text=True,
            )
            if res.returncode != 0:
                print(f"Error decoding audio via ffmpeg: {res.stderr}", file=sys.stderr)
                return 2
            framerate, channels, samples = read_pcm16_wav(decoded_wav)

        orig_frames = len(samples) // channels
        orig_dur = orig_frames / framerate

        trimmed_samples, removed_sec = compress_silences(
            samples=samples,
            framerate=framerate,
            channels=channels,
            max_silence_ms=args.max_silence_ms,
            keep_silence_ms=args.keep_silence_ms,
            threshold_db=args.threshold_db,
        )
        new_frames = len(trimmed_samples) // channels
        new_dur = new_frames / framerate

        if out_path.suffix.lower() == ".wav":
            write_pcm16_wav(out_path, framerate, channels, trimmed_samples)
        else:
            if not ffmpeg_bin:
                print(
                    "Error: encoding non-WAV output requires ffmpeg in PATH or via --ffmpeg.",
                    file=sys.stderr,
                )
                return 2
            if tmp_dir is None:
                tmp_dir = Path(tempfile.mkdtemp(prefix="mf_trim_"))
            trimmed_wav = tmp_dir / "trimmed.wav"
            write_pcm16_wav(trimmed_wav, framerate, channels, trimmed_samples)
            out_path.parent.mkdir(parents=True, exist_ok=True)
            tmp_encoded = out_path.with_name(f".tmp_{out_path.name}")
            res = subprocess.run(
                [ffmpeg_bin, "-v", "error", "-y", "-i", str(trimmed_wav), str(tmp_encoded)],
                capture_output=True,
                text=True,
            )
            if res.returncode != 0:
                if tmp_encoded.exists():
                    tmp_encoded.unlink()
                print(f"Error encoding output via ffmpeg: {res.stderr}", file=sys.stderr)
                return 2
            os.replace(tmp_encoded, out_path)

        ts_out_path = ""
        if args.timestamps:
            ts_in = Path(args.timestamps).resolve()
            if not ts_in.is_file():
                print(f"Error: timestamps file not found: {ts_in}", file=sys.stderr)
                return 1
            with open(ts_in, "r", encoding="utf-8") as fh:
                ts_data = json.load(fh)
            remapped_ts = remap_timestamps_data(ts_data, removed_sec, new_dur)
            ts_target = (
                Path(args.timestamps_out).resolve()
                if args.timestamps_out
                else out_path.with_name(f"{out_path.stem}_timestamps.json")
            )
            ts_target.parent.mkdir(parents=True, exist_ok=True)
            tmp_json = ts_target.with_name(f".{ts_target.name}.tmp")
            with open(tmp_json, "w", encoding="utf-8") as fh:
                json.dump(remapped_ts, fh, ensure_ascii=False, indent=2)
            os.replace(tmp_json, ts_target)
            ts_out_path = str(ts_target)

        print(
            json.dumps(
                {
                    "ok": True,
                    "out": str(out_path),
                    "timestamps_out": ts_out_path or None,
                    "original_duration": round(orig_dur, 3),
                    "new_duration": round(new_dur, 3),
                    "saved_seconds": round(orig_dur - new_dur, 3),
                    "cuts_count": len(removed_sec),
                },
                ensure_ascii=False,
            )
        )
        return 0
    finally:
        if tmp_dir is not None and tmp_dir.exists():
            shutil.rmtree(tmp_dir, ignore_errors=True)


if __name__ == "__main__":
    raise SystemExit(main())
