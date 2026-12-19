# /// script
# requires-python = ">=3.12"
# dependencies = ["numpy", "soundfile"]
# ///

import argparse
import json
import subprocess
import tempfile
from pathlib import Path

import soundfile as sf

ROOT = Path(__file__).resolve().parents[2]
MUSIC = ROOT / "assets" / "audio" / "music"
LOUDNESS = "I=-12:TP=-1.5:LRA=11"
RATE = 48000
COMPRESSION = 0.55
BLOCK = 32768


def measure(source: Path) -> dict:
    run = subprocess.run(["ffmpeg", "-hide_banner", "-nostats", "-i", str(source), "-af", f"loudnorm={LOUDNESS}:print_format=json",
                          "-f", "null", "-"], capture_output=True, text=True, check=True)
    text = run.stderr
    return json.loads(text[text.rindex("{"):text.rindex("}") + 1])


def main() -> None:
    parser = argparse.ArgumentParser(description="Importe une musique fournie : volume aligné, OGG Vorbis dans assets/audio/music.")
    parser.add_argument("source", type=Path)
    parser.add_argument("track")
    args = parser.parse_args()
    found = measure(args.source)
    normalize = (f"loudnorm={LOUDNESS}:measured_I={found['input_i']}:measured_TP={found['input_tp']}:measured_LRA={found['input_lra']}"
                 f":measured_thresh={found['input_thresh']}:offset={found['target_offset']}:linear=true,aresample={RATE}")
    with tempfile.TemporaryDirectory() as work:
        wav = Path(work) / "track.wav"
        subprocess.run(["ffmpeg", "-hide_banner", "-nostats", "-loglevel", "error", "-y", "-i", str(args.source), "-map_metadata", "-1",
                        "-vn", "-af", normalize, "-c:a", "pcm_f32le", str(wav)], check=True)
        data, rate = sf.read(wav, dtype="float32", always_2d=True)
    target = MUSIC / f"{args.track}.ogg"
    with sf.SoundFile(target, "w", rate, data.shape[1], subtype="VORBIS", format="OGG", compression_level=COMPRESSION) as out:
        for start in range(0, len(data), BLOCK):
            out.write(data[start:start + BLOCK])
    print(f"{args.track} : {len(data) / rate:.1f} s, {target.stat().st_size // 1024} Kio")


if __name__ == "__main__":
    main()
