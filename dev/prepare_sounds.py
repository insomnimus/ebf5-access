"""Stage Flash-compatible sound assets for the mod compiler."""
from pathlib import Path
import re
import shutil
import subprocess


def prepare(source, target):
    if source.suffix == ".mp3":
        rate = subprocess.check_output([
            "ffprobe", "-v", "error", "-select_streams", "a:0",
            "-show_entries", "stream=sample_rate", "-of", "csv=p=0", source,
        ])
        if rate.strip() == b"44100":
            shutil.copyfile(source, target)
            return
    filters = ["-af", "pan=mono|c0=c0"] if source.stem == "wall-bump" else []
    subprocess.run([
        "ffmpeg", "-v", "error", "-y", "-i", source, "-vn", *filters,
        "-ar", "44100", "-codec:a", "libmp3lame", "-q:a", "2", target,
    ], check=True)


if __name__ == "__main__":
    output = Path(".tools/dev/generated/audio")
    output.mkdir(parents=True, exist_ok=True)
    for wrapper in Path("mod/sounds").glob("*.as"):
        name = re.search(r'Embed\(source="/audio/([^"]+)"', wrapper.read_text())[1]
        source = Path("extra-sounds") / name
        if name == "wall-bump.mp3":
            source = source.with_suffix(".wav")
        prepare(source, output / name)
