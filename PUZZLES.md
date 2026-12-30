# Overworld puzzle authoring

Use the [development host](dev/README.md#running-rep-scripts) from the repository root.
After updating the mod, run `./dev/dev.ps1 reload`. Inspect an idle overworld with
menus and dialogue closed. The commands below never send player inputs.

```powershell
python -B dev/puzzle.py
python -B dev/puzzle.py --diff
python -B dev/puzzle.py --json > .tools/room.json
python -B dev/puzzle.py --snapshot .tools/room.json --solve
python -B dev/puzzle.py --solve --reach 11,4 > .tools/draft.rep
python -B dev/puzzle.py --simulate .tools/draft.rep
```

## Reading a room

Coordinates are zero-based column,row. The first cell of a block is its anchor.
For example, `west@13,4` means stand at 13,4 and push west. The listed pushes
use ordinary walking from the current position. The reachable count uses live
Rep pathfinding, including forced movement. Duplicate names are displayed with
coordinates for inspection. The suffix is not part of a Rep name.

| Symbol | Meaning |
| --- | --- |
| @ # | Player, wall |
| . , | Reachable and unreachable ordinary floor |
| + - | Reachable and unreachable push floor |
| * B I | Uncovered goal, push block, ice block |
| S g | Switch or lever, glow tile |
| C F N $ | Chest, foe, NPC, shop |
| E D T | Edge exit, door, teleporter |
| ~ ^ v < > | Ice and conveyor directions |
| ? | Other terrain or obstacle, listed by grid ID below the map |

Default inspection, `--json` and `--diff` replace the previous live baseline in
`.tools/puzzle-last.json`. Solving, simulation and saved snapshots leave it alone.
Diff reports player, entities, inventory, terrain and reachability changes.
Use `--snapshot FILE` for offline inspection and solving. Keep snapshots local.

For Python, use `request("puzzle")` from dev/client.py. Grid, player, entity
tiles, footprint cells, goals, exits, reachable stops and directed links use
`tile = x + 20*y`. Links describe movement with regular blocks lifted. Overlay
their cells before searching. Inventory keys are native item IDs. The snapshot
uses Rep's live entity checks. Some events and hidden triggers are script-only.

## Planning pushes

`--solve` searches for coverage of every marked block goal. For a passage or
treasure puzzle use `--solve --reach X,Y` to finish on a walkable tile. For
example, on map 177 approach chest0 from 11,4 and add `turn south` to the draft.
The command prints a Rep script for the inspected layout. Breadth-first search
minimizes pushes, with a default cap of 50,000 generated states (`--limit N`).
No solution means the current layout and supported moves did not yield a route.
Check the entry side and block positions before considering a map reset.

- In Maps.checkBlocks, goals come from blockPuzzle. Grid ID 4 alone also
  includes unmarked push floor. IDs 8 and 25 cover goals, even when only
  a non-anchor cell covers the mark.
- MapPlayer.checkForShapedPush requires each newly occupied cell to be
  push floor. The old footprint becomes push floor. The actor stays on
  the interaction side. Saved single blocks can be fixed in place.
- Inspect switch state with `.flipped` and glow tiles with `.lit` and
  `.solved`. Use `step` for an exact sequence of tile entries. Check the
  map script for custom triggers or pressure plates without a native record.
- See [REP.md](REP.md#ebf5-implementation-notes) for property rules, terrain
  and object identity. Add new shared mechanics here as they are verified.

## Checking a script

`--simulate FILE` uses the host's read-only rep.parse command, even with a
saved snapshot. The escaped JSON request must fit in 4096 bytes. Python
evaluates branches, requirements, assertions, ordinary movement and push
interactions against a private copy. Speech and waits have no effect.
Blocked pushes fail immediately. Inspect the reported line and final pose.

The model excludes routes through ice, conveyors, water, glow tiles, doors
and teleporters. It treats ice blocks as stationary. Unsupported interactions
stop simulation. Native route ties, forced movement, dialogue, scripted
changes, switch effects and rewards need live checks. A successful dry run
only verifies the modeled steps.

Edit the draft before bundling. Give it a meaningful name and verify the
starting coordinates against a fresh map. Use one `assert-on` per block
before `start`, as in [map 67](factory/macros/67/block-puzzle.rep). If a
block has moved, tell the player to leave and re-enter the map. Only add
resumption branches when requested. Keep the checks after each push.
On an isolated test save, verify that a partial layout fails before any
movement and that a fresh layout runs to completion. Check
speech and the intended result, such as a reachable chest with the player
facing it. Run the installed macro from the M panel after reloading.

Run `python -B dev/test_puzzle.py` for offline tests or add `--host` for
read-only Rep parser checks against synthetic rooms.
