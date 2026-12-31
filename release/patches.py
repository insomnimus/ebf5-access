"""Build independent full-file deltas from verified Steam originals."""
import argparse
import hashlib
import json
from pathlib import Path
import struct
import subprocess
import sys
import tempfile

sys.path.insert(0, "instrumentation")
import prepare

GAME = "Epic Battle Fantasy 5.swf"
WRAPPER = "wrapper.swf"
ORIGINALS = {GAME: prepare.ORIGINAL, WRAPPER: "49a8369e9706211870d16babcab66db6803a747c48bcd84fb61eb4cafdcca139"}
PATCHES = Path("release/patches")


def digest(data):
    return hashlib.sha256(data).hexdigest()


def sources():
    paths = [Path("release/patches.py"), *sorted(Path("instrumentation").rglob("*"))]
    return {p.as_posix(): digest(p.read_bytes().replace(b"\r\n", b"\n"))
            for p in paths if p.suffix in (".py", ".java", ".as")}


def wrapper(raw, tmp):
    output = tmp / "viewport.swf"
    subprocess.run(["java", "-jar", ".tools/package/lib/flex_sdk/lib/mxmlc.jar",
                    "-load-config=", "-theme=", "-compiler.fonts.local-fonts-snapshot=",
                    "-compiler.fonts.managers=", "-library-path=", "-target-player=11.1",
                    "-swf-version=32", "-compiler.external-library-path=.tools/ffdec/flashlib/airglobal.swc",
                    "-source-path=instrumentation", "-output=" + str(output),
                    "instrumentation/access/Viewport.as"], check=True)
    view = prepare.unpack(output.read_bytes())
    [(_, _, code, limit)] = prepare.blocks(view)
    addition = prepare.tag(b"\x01\0\0\0Viewport\0" + view[code:limit])
    swf = prepare.unpack(raw)
    [(start, pos, _, end)] = prepare.blocks(swf)
    abc = swf[pos:end]
    # Only these short, length-prefixed constants change in the pinned wrapper ABC.
    # Both LocalConnection endpoints now use the same AIR application sandbox.
    for old, new in [(b"flash.html", b"access"), (b"HTMLLoader", b"Viewport"),
                     (b"localhost", b"app#EpicBattleFantasy5"),
                     (b"localhost:EBF5toGame", b"app#EpicBattleFantasy5:EBF5toGame")]:
        key = bytes([len(old)]) + old
        if abc.count(key) != 1:
            raise ValueError("Unexpected wrapper constant " + repr(old))
        abc = abc.replace(key, bytes([len(new)]) + new)
    swf[start:end] = addition + prepare.tag(abc)
    struct.pack_into("<I", swf, 4, len(swf))
    return swf


def standard_delta(data):
    """Remove xdelta's local filename and Adler32 extensions for RFC 3284 readers."""
    it = iter(data)

    def number():
        n = 0
        for b in it:
            n = n * 128 + (b & 127)
            if b < 128:
                return n
        raise ValueError("Truncated VCDIFF")

    def encoded(n):
        result = bytearray([n & 127])
        while n >= 128:
            n >>= 7
            result.append(128 | (n & 127))
        return result[::-1]

    def take(count):
        return bytes(next(it) for _ in range(count))

    magic = b"\xd6\xc3\xc4\0"
    if take(5) != magic + b"\x04":
        raise ValueError("Unexpected xdelta header")
    take(number())
    result = bytearray(magic + b"\0")
    for flags in it:
        if flags not in (4, 5):
            raise ValueError("Unexpected window type")
        result.append(flags & 1)
        if flags & 1:
            result += encoded(number()) + encoded(number())
        result += encoded(number() - 4) + encoded(number())
        if next(it) != 0:
            raise ValueError("Secondary compression unsupported")
        result.append(0)
        sizes = [number() for _ in range(3)]
        result += b"".join(map(encoded, sizes))
        take(4)
        result += take(sum(sizes))
    return result


def generate(game):
    import pyxdelta
    prepare.DEV.mkdir(parents=True, exist_ok=True)
    prepare.prepare(game / GAME)
    manifest = {"format": 1, "sources": sources(), "files": []}
    with tempfile.TemporaryDirectory(dir=".tools") as work:
        tmp = Path(work)
        for name, original in ORIGINALS.items():
            raw = (game / name).read_bytes()
            if digest(raw) != original:
                raise ValueError("Unsupported " + name)
            source, target = tmp / "old", tmp / "new"
            source.write_bytes(prepare.unpack(raw))
            if name == GAME:
                target = prepare.DEV / "Game.swf"
            else:
                target.write_bytes(wrapper(raw, tmp))
            patch = tmp / (name + ".vcdiff")
            if not pyxdelta.run(str(source), str(target), str(patch)):
                raise ValueError("xdelta generation failed")
            delta = standard_delta(patch.read_bytes())
            patch.write_bytes(delta)
            check = tmp / "check"
            expected = digest(target.read_bytes())
            if not pyxdelta.decode(str(source), str(patch), str(check)) or digest(check.read_bytes()) != expected:
                raise ValueError("Round trip failed for " + name)
            manifest["files"].append(dict(name=name, original=original, patch=digest(delta),
                                          output=expected, size=target.stat().st_size))
            print(name, len(delta), "bytes")
        PATCHES.mkdir(exist_ok=True)
        for file in tmp.glob("*.vcdiff"):
            file.replace(PATCHES / file.name)
        (PATCHES / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")


def verify():
    manifest = json.loads((PATCHES / "manifest.json").read_text())
    if manifest["sources"] != sources() or [f["name"] for f in manifest["files"]] != list(ORIGINALS):
        raise ValueError("Instrumentation changed. Regenerate patches with python -B release/patches.py")
    for entry in manifest["files"]:
        if digest((PATCHES / (entry["name"] + ".vcdiff")).read_bytes()) != entry["patch"]:
            raise ValueError("Patch checksum mismatch")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--game", type=Path, default=Path(r"C:\Program Files (x86)\Steam\steamapps\common\Epic Battle Fantasy 5"))
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    if not args.check:
        generate(args.game)
    verify()
