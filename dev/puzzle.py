"""Inspect the idle overworld, plan pushes or dry-run a Rep script without playing it."""
import argparse
import json
from pathlib import Path
import sys

from client import request
from puzzle_model import Board, FACING, xy
from puzzle_sim import Simulation

CACHE = Path(__file__).resolve().parents[1] / ".tools" / "puzzle-last.json"
GLYPHS = {1: "#", 14: "#", 68: "#", 69: "#", 4: "+", 8: "B", 25: "I", 5: "C",
          13: "S", 33: "F", 37: "F", 41: "~", 43: "T", 58: "T", 44: "g", 45: "D",
          50: "v", 51: "^", 52: "<", 53: ">", 31: "$", 32: "N"}


def coordinate(value):
    x, y = map(int, value.split(","))
    if not (0 <= x < 20 and 0 <= y < 12):
        raise argparse.ArgumentTypeError("Expected X,Y within 0,0 to 19,11")
    return x + 20*y


def details(data):
    fields = {"player": f'{xy(data["player"])} {FACING[data["facing"]]}',
              "goals": " ".join(map(xy, data["goals"])), "exits": " ".join(map(xy, data["exits"]))}
    board = Board(data)
    occupied = board.occupied(board.start)
    pushes = list(board.pushes(board.start, occupied, board.routes(data["player"], occupied)))
    for e in data["entities"]:
        name = e.get("name", e["type"])
        key = f'{name} ({e["type"]})' if "name" in e else name
        cells = " ".join(map(xy, e["cells"]))
        flags = "".join(f" {k}={e[k]}" for k in ("fixed", "flipped", "lit", "solved") if k in e)
        if e in board.blocks:
            options = [f"{p.direction}@{xy(p.stand)}" for p in pushes if board.blocks[p.index] is e]
            flags += " pushes=" + (" ".join(options) or "none")
        if key in fields:
            key += "@" + xy(e["tile"])
        fields[key] = cells + flags
    return fields


def render(data):
    fields = details(data)
    print(f'Map {data["map"]} | {fields.pop("player")} | {len(data["reachable"])} reachable')
    cells = [GLYPHS.get(v, "." if v == 0 else "?") for v in data["grid"]]
    for i, c in enumerate(cells):
        if i in data["exits"]:
            cells[i] = "E"
        elif i in data["goals"] and data["grid"][i] == 4:
            cells[i] = "*"
        elif c in ".+" and i not in data["reachable"]:
            cells[i] = "," if c == "." else "-"
    cells[data["player"]] = "@"
    print("   01234567890123456789")
    for y in range(12):
        print(f'{y:2} {"".join(cells[y*20:y*20+20])}')
    print("@ player  . floor  + push floor  ,/- unreachable  * goal  # wall  B block")
    for key, value in fields.items():
        if value:
            print(f"{key}: {value}")
    for tile in sorted(set(data["grid"]) - GLYPHS.keys() - {0}):
        print(f"? id {tile}:", " ".join(xy(i) for i, v in enumerate(data["grid"]) if v == tile))


def diff(old, new):
    if old["map"] != new["map"]:
        yield f'Map {old["map"]} -> {new["map"]}'
        return
    before, after = details(old), details(new)
    for k in sorted(before.keys() | after.keys()):
        if before.get(k) != after.get(k):
            yield f'{k}: {before.get(k, "-")} -> {after.get(k, "-")}'
    for i, (a, b) in enumerate(zip(old["grid"], new["grid"])):
        if a != b:
            yield f"{xy(i)}: {a} -> {b}"
    for item, amount in new["inventory"].items():
        if old["inventory"].get(item) != amount:
            yield f'{item}: {old["inventory"].get(item)} -> {amount}'
    for label, a, b in (("opened", new, old), ("lost", old, new)):
        changed = sorted(set(a["reachable"]) - set(b["reachable"]))
        if changed:
            yield label + ": " + " ".join(map(xy, changed))


def parse(source, filename):
    args = dict(cmd="rep.parse", filename=filename, source=source)
    if len(json.dumps(args).encode()) + 1 > 4096:
        raise ValueError("Script exceeds the host's 4096-byte JSON request limit.")
    result = request(**args)
    if result["errors"]:
        raise ValueError(result["errors"][0]["message"])
    return result["program"]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--json", action="store_true", help="print raw snapshot")
    mode.add_argument("--diff", action="store_true", help="compare with last live inspection")
    mode.add_argument("--solve", action="store_true", help="print a Rep draft covering all block goals")
    mode.add_argument("--simulate", type=Path, metavar="FILE", help="dry-run with the host's Rep parser")
    parser.add_argument("--reach", type=coordinate, metavar="X,Y", help="solve for access to this tile instead")
    parser.add_argument("--limit", type=int, default=50000, help="maximum solver states")
    parser.add_argument("--snapshot", type=Path, help="use a saved --json snapshot")
    args = parser.parse_args()
    if args.reach is not None and not args.solve:
        parser.error("--reach requires --solve")
    if args.snapshot and args.diff:
        parser.error("--diff compares live inspections only")
    if args.snapshot:
        data = json.loads(args.snapshot.read_text(encoding="utf-8-sig"))
    else:
        data = request("puzzle")
    if args.solve:
        board = Board(data)
        print(board.script(board.solve(args.reach, args.limit), args.reach))
    elif args.simulate:
        program = parse(args.simulate.read_text(encoding="utf-8-sig"), args.simulate.name)
        print(*Simulation(Board(data)).run(program), sep="\n")
    else:
        if args.json:
            print(json.dumps(data, ensure_ascii=False))
        elif args.diff:
            if CACHE.exists():
                print(*(list(diff(json.loads(CACHE.read_text(encoding="utf-8")), data)) or ["No changes"]), sep="\n")
            else:
                print("First snapshot saved.")
        else:
            render(data)
        if not args.snapshot:
            CACHE.parent.mkdir(exist_ok=True)
            CACHE.write_text(json.dumps(data), encoding="utf-8")


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf-8")
    try:
        main()
    except (OSError, ValueError, RuntimeError) as error:
        sys.exit(f"Puzzle: {error}")
