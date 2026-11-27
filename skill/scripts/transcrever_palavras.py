"""Motion Forge word-level transcription CLI powered by faster-whisper."""

from __future__ import annotations

import argparse
import json
import os
import sys
from pathlib import Path


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Transcribe an audio file into word-level *_timestamps.json using faster-whisper."
    )
    parser.add_argument("--audio", required=True, help="Input audio/video file path")
    parser.add_argument(
        "--out",
        default="",
        help="Output JSON file path (default: <audio_stem>_timestamps.json)",
    )
    parser.add_argument("--model", default="small", help="Whisper model size or local path (default: small)")
    parser.add_argument("--language", default=None, help="ISO language code, e.g. pt, en (default: auto-detect)")
    parser.add_argument("--device", default="auto", choices=["auto", "cpu", "cuda"], help="Inference device")
    parser.add_argument(
        "--compute-type",
        default="default",
        help="CTranslate2 compute type: default, int8, float16, float32",
    )
    parser.add_argument("--beam-size", type=int, default=5, help="Beam size for decoding (default: 5)")
    parser.add_argument(
        "--no-vad-filter",
        action="store_true",
        help="Disable Silero VAD filter (enabled by default to suppress silence hallucinations)",
    )
    return parser.parse_args()


def main() -> int:
    args = parse_args()
    audio_path = Path(args.audio).resolve()
    if not audio_path.is_file():
        print(f"Error: audio file not found: {audio_path}", file=sys.stderr)
        return 1

    out_path = (
        Path(args.out).resolve()
        if args.out
        else audio_path.with_name(f"{audio_path.stem}_timestamps.json")
    )

    try:
        from faster_whisper import WhisperModel
    except ImportError:
        print(
            "Error: faster-whisper is not installed. Install with: pip install faster-whisper",
            file=sys.stderr,
        )
        return 2

    compute_type = args.compute_type
    if compute_type == "default" and args.device == "cpu":
        compute_type = "int8"

    model = WhisperModel(args.model, device=args.device, compute_type=compute_type)
    segments_iter, info = model.transcribe(
        str(audio_path),
        language=args.language,
        beam_size=args.beam_size,
        word_timestamps=True,
        vad_filter=not args.no_vad_filter,
    )

    words_flat: list[dict] = []
    segments_out: list[dict] = []
    full_text_parts: list[str] = []

    for seg_idx, seg in enumerate(segments_iter):
        seg_text = (seg.text or "").strip()
        if seg_text:
            full_text_parts.append(seg_text)

        seg_words: list[dict] = []
        for w in seg.words or []:
            token = (w.word or "").strip()
            if not token:
                continue
            item = {
                "word": token,
                "start": round(float(w.start), 3),
                "end": round(float(w.end), 3),
                "probability": round(float(getattr(w, "probability", 1.0)), 4),
                "segment_index": seg_idx,
            }
            seg_words.append(item)
            words_flat.append(item)

        segments_out.append(
            {
                "index": seg_idx,
                "start": round(float(seg.start), 3),
                "end": round(float(seg.end), 3),
                "text": seg_text,
                "words": seg_words,
            }
        )

    payload = {
        "audio": audio_path.name,
        "language": getattr(info, "language", args.language),
        "language_probability": round(float(getattr(info, "language_probability", 0.0)), 4),
        "duration": round(float(getattr(info, "duration", 0.0)), 3),
        "text": " ".join(full_text_parts),
        "words": words_flat,
        "segments": segments_out,
    }

    out_path.parent.mkdir(parents=True, exist_ok=True)
    tmp_path = out_path.with_name(f".{out_path.name}.tmp")
    with open(tmp_path, "w", encoding="utf-8") as fh:
        json.dump(payload, fh, ensure_ascii=False, indent=2)
    os.replace(tmp_path, out_path)

    print(
        json.dumps(
            {
                "ok": True,
                "out": str(out_path),
                "language": payload["language"],
                "duration": payload["duration"],
                "words": len(words_flat),
                "segments": len(segments_out),
            },
            ensure_ascii=False,
        )
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
