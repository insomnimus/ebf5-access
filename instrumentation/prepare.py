"""Build only the ignored development copy. Preserve all unrelated SWF tags."""
import hashlib
from pathlib import Path
import struct
import subprocess
import sys
import tempfile
import zlib

ROOT = Path(__file__).resolve().parent
DEV = Path(".tools/dev")
ORIGINAL = "c480ff0f61feb48cf8815a00ba6a6ddd4bcca20eaeaa82158981d2c3b0ae2b92"


def blocks(swf):
    # Skip RECT, frame rate and frame count.
    pos = 8 + (5 + 4 * (swf[8] >> 3) + 7) // 8 + 4
    while pos < len(swf):
        start = pos
        tag, = struct.unpack_from("<H", swf, pos)
        pos += 2
        size = tag & 63
        if size == 63:
            size, = struct.unpack_from("<I", swf, pos)
            pos += 4
        if tag >> 6 == 82:  # DoABC
            yield start, pos, swf.index(0, pos + 4) + 1, pos + size
        pos += size


def unpack(data):
    if data[:3] != b"CWS":
        raise ValueError("Expected compressed SWF")
    return bytearray(b"FWS" + data[3:8]) + zlib.decompress(data[8:])


def tag(data):
    return struct.pack("<HI", 82 << 6 | 63, len(data)) + data


def prepare(source):
    raw = source.read_bytes()
    if hashlib.sha256(raw).hexdigest() != ORIGINAL:
        raise ValueError("Unsupported game SWF. Check the game version before patching.")
    stamp = DEV / "instrumentation.sha256"
    output = DEV / "Game.swf"
    key = hashlib.sha256(b"".join((ROOT / f).read_bytes() for f in
        ("prepare.py", "CombatHooks.java", "AccessBridge.as"))).hexdigest()
    if stamp.exists() and output.exists() and stamp.read_text() == key + hashlib.sha256(output.read_bytes()).hexdigest():
        return
    swf = unpack(raw)
    del raw
    with tempfile.TemporaryDirectory(dir=DEV) as tmp:
        bridge = Path(tmp) / "bridge.swf"
        subprocess.run(["java", "-jar", ".tools/package/lib/flex_sdk/lib/mxmlc.jar",
                        "-load-config=", "-theme=", "-compiler.fonts.local-fonts-snapshot=",
                        "-compiler.fonts.managers=", "-library-path=", "-target-player=11.1",
                        "-swf-version=28", "-compiler.external-library-path=.tools/ffdec/flashlib/airglobal.swc",
                        "-output=" + str(bridge), ROOT / "AccessBridge.as"], check=True)
        helper = unpack(bridge.read_bytes())
        [(_, _, code, limit)] = blocks(helper)
        addition = tag(b"\x01\0\0\0AccessBridge\0" + helper[code:limit])
        libraries = ".tools/ffdec/lib/*"
        subprocess.run(["javac", "-cp", libraries, "-d", tmp, ROOT / "CombatHooks.java"], check=True)
        # shopMenu lives in a separate ABC. Patch backwards to preserve offsets.
        targets = []
        for name, marker in (("game", b"DamageNumber"), ("shop", b"buyItem")):
            [block] = [b for b in blocks(swf) if marker in swf[b[2]:b[3]]]
            targets.append((*block, name))
        for start, pos, abc, end, name in sorted(targets, reverse=True):
            path = Path(tmp) / (name + ".abc")
            path.write_bytes(swf[abc:end])
            subprocess.run(["java", "-cp", tmp + ";" + libraries, "CombatHooks", path, name], check=True)
            swf[start:end] = (addition if name == "game" else b"") + tag(swf[pos:abc] + path.read_bytes())
        struct.pack_into("<I", swf, 4, len(swf))
        candidate = Path(tmp) / "Game.swf"
        candidate.write_bytes(swf)
        candidate.replace(output)
        stamp.write_text(key + hashlib.sha256(swf).hexdigest())


if __name__ == "__main__":
    prepare(Path(sys.argv[1]) / "Epic Battle Fantasy 5.swf")
