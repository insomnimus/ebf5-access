"""Run with python -B dev/test_puzzle.py. Add --host to check the real Rep parser."""
from copy import deepcopy
from pathlib import Path
import sys
import unittest

from puzzle import diff, parse
from puzzle_model import Board, DIRECTIONS, adjacent
from puzzle_sim import Simulation

HOST = "--host" in sys.argv
if HOST:
    sys.argv.remove("--host")


def room(player, blocks, floor, goals=(), walls=()):
    grid = [1 if i in walls else 4 if i in floor else 0 for i in range(240)]
    entities = []
    for name, cells in blocks.items():
        entities.append(dict(name=name, type="push block", tile=cells[0], cells=cells, fixed=False))
        for t in cells:
            grid[t] = 8
    links = [[t+d for d in DIRECTIONS.values() if adjacent(t, d) and grid[t+d] != 1]
             for t in range(240)]
    return dict(map=21, player=player, facing="right", entities=entities, goals=list(goals),
                grid=grid, links=links, exits=[], reachable=[], inventory={})


class PuzzleTests(unittest.TestCase):
    def test_irregular(self):
        data = room(41, {"push0": [42, 43, 62]}, [44, 63], [44, 63])
        board = Board(data)
        path = board.solve()
        self.assertEqual([(p.stand, p.direction, p.dest) for p in path], [(41, "east", 43)])
        data["grid"][63] = 0
        with self.assertRaisesRegex(ValueError, "No solution"):
            Board(data).solve()

    def test_reach_and_fixed(self):
        data = room(93, {"push0": [92]}, [89, 90, 91], walls=set(range(240)) - set(range(89, 94)))
        board = Board(data)
        self.assertEqual([p.dest for p in board.solve(91)], [91, 90])
        data["entities"][0]["fixed"] = True
        with self.assertRaisesRegex(ValueError, "No solution"):
            board.solve(91)

    def test_boundaries_and_collisions(self):
        for data in (room(18, {"push0": [19]}, [20], [20]),
                     room(41, {"push0": [42], "push1": [43]}, [], [44])):
            with self.assertRaisesRegex(ValueError, "No solution"):
                Board(data).solve()

    def test_diff(self):
        data = room(41, {"push0": [42]}, [43])
        other = deepcopy(data)
        other["entities"][0]["fixed"] = True
        self.assertIn("fixed=True", next(diff(data, other)))
        self.assertFalse(list(diff(data, data)))

    @unittest.skipUnless(HOST, "requires loaded dev mod")
    def test_draft(self):
        data = room(41, {"push0": [42, 43, 62]}, [44, 63], [44, 63])
        original = deepcopy(data)
        board = Board(data)
        program = parse(board.script(board.solve(), None), "draft.rep")
        sim = Simulation(board)
        sim.run(program)
        self.assertTrue(board.solved(sim.occupied))
        self.assertEqual(data, original)

    @unittest.skipUnless(HOST, "requires loaded dev mod")
    def test_bundled_resume(self):
        file = Path(__file__).resolve().parents[1] / "factory/macros/21/block-puzzle.rep"
        program = parse(file.read_text(encoding="utf-8"), file.name)
        # Synthetic room isolates the script's branches from map geometry.
        for x, y in [(4, 4), (3, 4), (2, 5), (2, 6)]:
            data = room(64, {"push3": [140+x, 141+x], "push2": [20*y+4, 20*y+24]},
                        [142, 143, 144, 145, 84, 104, 124])
            data["entities"].append(dict(name="chest2", type="chest", tile=121, cells=[121]))
            sim = Simulation(Board(data))
            sim.run(program)
            self.assertEqual((sim.player, sim.face, sim.anchors), (101, "south", (142, 124)))


if __name__ == "__main__":
    unittest.main()
