"""Package an allowlist only. Never copy the development directory."""
from pathlib import Path
import hashlib
import os
import tomllib
import zipfile
import patches

patches.verify()
out = Path(".tools/release/EBF5-Access.zip")
prism = Path(".tools/prism")
cargo = Path(os.environ.get("CARGO_HOME", Path.home() / ".cargo")) / "registry/src"

candidate = out.with_suffix(".tmp")
with zipfile.ZipFile(candidate, "w", zipfile.ZIP_DEFLATED, strict_timestamps=False) as archive:
    def add(source, name):
        archive.write(source, name)

    def tree(root, name, suffixes=None):
        for file in sorted(root.rglob("*")):
            if file.is_file() and (suffixes is None or file.suffix in suffixes):
                add(file, name + "/" + file.relative_to(root).as_posix())

    add("README.md" if Path("README.md").is_file() else "readme-dev.md", "README.md")
    tree(Path("guide"), "guide", {".md"})
    for path in ["REP.md", "LICENSE"]:
        add(path, path)
    if Path("MANUAL.md").exists():
        add("MANUAL.md", "MANUAL.md")
    for path in ["manifest.json", *(n + ".vcdiff" for n in patches.ORIGINALS)]:
        add(patches.PATCHES / path, "patches/" + path)
    add(out.parent / "AccessMod.swf", "AccessMod.swf")
    tree(Path("factory"), "factory", {".rep", ".json"})
    add("speech/target/release/ebf5-speech.exe", "speech/ebf5-speech.exe")
    for dll in ["prism", "SpeechCore", "SRAL", "tolk", "UniversalSpeech"]:
        add(prism / "dynamic/release/bin" / (dll + ".dll"), "speech/" + dll + ".dll")
    add(prism / "NOTICE", "licenses/prism/NOTICE")
    add(prism / "LICENSES/prism/mpl-2.0.txt", "licenses/prism/LICENSE")
    tree(prism / "LICENSES", "licenses/prism/LICENSES")
    archive.writestr("licenses/prism/source.txt", "Prism v0.18.4 https://github.com/ethindp/prism/tree/v0.18.4\n")
    add("release/NWG-LICENSE", "licenses/native-windows-gui/LICENSE")
    seen = set()
    for crate in ("installer", "speech"):
        for pkg in tomllib.loads(Path(crate, "Cargo.lock").read_text())["package"]:
            folder = pkg["name"] + "-" + pkg["version"]
            if folder in seen or "source" not in pkg:
                continue
            seen.add(folder)
            # Include notices for downloaded dependencies of both Windows binaries.
            for source in cargo.glob("*/" + folder):
                for name in ("LICENSE-MIT", "LICENSE-MIT.md", "LICENSE.md", "LICENSE"):
                    if (source / name).is_file():
                        add(source / name, "licenses/" + folder + "/" + name)
                        break
                if (source / "LICENSE-UNICODE").exists():
                    add(source / "LICENSE-UNICODE", "licenses/" + folder + "/LICENSE-UNICODE")
                break

candidate.replace(out)
print(out, out.stat().st_size, hashlib.sha256(out.read_bytes()).hexdigest())
