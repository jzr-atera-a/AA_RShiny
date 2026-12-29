# tools/whisper_words.py - word timings for captions with faster-whisper (free, local, CPU).
# Install once:  pip install faster-whisper
# Usage: python whisper_words.py <audio> <out.json> [model_size] [language]
# The first run downloads the model (tiny ~75 MB, base ~145 MB, small ~480 MB) from Hugging Face.
import json, sys

def main():
    if len(sys.argv) < 3:
        print("usage: whisper_words.py audio out.json [model] [language]", file=sys.stderr); sys.exit(2)
    audio, out = sys.argv[1], sys.argv[2]
    size = sys.argv[3] if len(sys.argv) > 3 else "base"
    lang = sys.argv[4] if len(sys.argv) > 4 and sys.argv[4] not in ("", "auto") else None
    try:
        from faster_whisper import WhisperModel
    except ImportError:
        print("faster-whisper is not installed. Run: pip install faster-whisper", file=sys.stderr); sys.exit(3)
    model = WhisperModel(size, device="cpu", compute_type="int8")
    segments, info = model.transcribe(audio, word_timestamps=True, language=lang, vad_filter=True)
    words = []
    for seg in segments:
        for w in (seg.words or []):
            t = w.word.strip()
            if t:
                words.append({"start": round(w.start, 3), "end": round(w.end, 3), "word": t})
    with open(out, "w", encoding="utf-8") as f:
        json.dump({"language": info.language, "words": words}, f, ensure_ascii=False)
    print(f"{len(words)} words")

if __name__ == "__main__":
    main()
