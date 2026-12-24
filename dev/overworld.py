"""Run on the English overworld with default bindings. Never confirm Save or Quit."""
import unittest

from client import request, wait
from options_checks import OptionsChecks


PAGES = [
    ("I", "Items"), ("C", "Stats"), ("S", "Skills"), ("U", "Summons"),
    ("E", "Equips"), ("R", "Forge"), ("M", "Map"), ("N", "Info"),
    ("V", "Save"), ("P", "Party"), ("Q", "Quit"),
]


class OverworldTest(OptionsChecks, unittest.TestCase):
    options_screen = "overworld.options"

    def test_cursor(self):
        view = wait("overworld")
        self.assertEqual(len([a for a in view["actions"] if a.startswith("cursor.")]), 18)
        initial = request("state")
        x, y = (initial["player"][axis] for axis in ("x", "y"))

        def press(code, **mods):
            start = request("speech")["next"]
            self.assertEqual(request("key", code=code, **mods)["leaked"], [])
            lines = request("speech", since=start)["lines"]
            self.assertTrue(all(line["interrupt"] for line in lines))
            return [line["text"] for line in lines]

        request("input", action="cursor.center")
        self.assertEqual(press(89), [f"{x}, {y}"])
        self.assertEqual(press(82, shift=True), ["At character"])
        # Pick an inward diagonal on the 20 by 12 map, even at a corner.
        dx, dy = (1 if x < 10 else -1), (1 if y < 6 else -1)
        horizontal = "east" if dx > 0 else "west"
        vertical = "south" if dy > 0 else "north"
        samples = {True: [], False: []}
        try:
            for code in (38 + dx, 39 + dy, 38 + dx, 39 + dy):
                before = request("state")["cursor"]
                self.assertEqual(len(press(code, shift=True)), 1)
                cursor = request("state")["cursor"]
                if cursor["sounds"] > before["sounds"]:
                    samples[cursor["occupied"]].append(cursor["sample"])
            self.assertEqual(press(89), [f"{x + dx*2}, {y + dy*2}"])
            self.assertEqual(press(82, shift=True), [f"~3 tiles {vertical}{horizontal}"])
            for bank in samples.values():
                for a, b in zip(bank, bank[1:]):
                    self.assertEqual(b, a % 3 + 1)
            player_label, = press(67)
            self.assertRegex(player_label, r"^Player, .+")
            self.assertTrue(request("state")["cursor"]["occupied"])
            press(38 + dx, shift=True)
            self.assertFalse(request("state")["cursor"]["onPlayer"])
            self.assertEqual(press(38 - dx, shift=True), [player_label])
            self.assertTrue(request("state")["cursor"]["onPlayer"])
            line, = press(38 + dx, alt=True)
            cursor = request("state")["cursor"]
            count = abs(cursor["x"] - x)
            self.assertEqual(line.split(",")[0], f"{count} {horizontal}")
            self.assertEqual(cursor["y"], y)
        finally:
            request("input", action="cursor.center")
        state = request("state")
        self.assertEqual(initial["player"], state["player"])
        self.assertEqual(initial["errors"], state["errors"])

    def test_cursor_wall(self):
        wait("overworld")
        initial = request("state")
        try:
            # Find a wall with at least one more tile behind it.
            for code, axis, delta, size in [(37, "x", -1, 20), (39, "x", 1, 20),
                                            (38, "y", -1, 12), (40, "y", 1, 12)]:
                request("input", action="cursor.center")
                request("key", code=code, alt=True)
                edge = request("state")["cursor"]
                if edge["occupied"] or not 0 <= edge[axis] + 2 * delta < size:
                    continue
                request("key", code=code, shift=True)
                wall = request("state")["cursor"]
                if not wall["occupied"]:
                    continue
                before = request("state")["wallBumps"]
                request("key", code=code)
                self.assertEqual(request("state")["cursor"][axis], wall[axis] + delta)
                self.assertEqual(request("state")["wallBumps"], before)
                reverse = code - 2 * delta
                request("key", code=reverse, shift=True)
                request("key", code=reverse)
                clear = request("state")["cursor"]
                self.assertEqual(clear[axis], edge[axis])
                start = request("speech")["next"]
                request("key", code=code)
                result = request("state")
                self.assertEqual(result["cursor"], clear)
                self.assertEqual(request("speech", since=start)["lines"], [])
                if clear["sounds"]:
                    self.assertEqual(result["wallBumps"], before + 1)
                self.assertEqual(result["player"], initial["player"])
                return
            self.skipTest("No suitable wall in a straight line from the player")
        finally:
            request("input", action="cursor.center")

    def test_options(self):
        initial = wait("overworld")
        start = request("state")
        cursor = request("speech")["next"]
        self.assertEqual(request("key", code=8)["leaked"], [])
        view = wait(self.options_screen)
        line, = request("speech", since=cursor)["lines"]
        self.assertEqual(view["focused"], 0)
        self.assertTrue(line["text"].startswith("Options, " + view["items"][0]["label"]))
        self.assertTrue(line["interrupt"])
        self.check_options()
        self.check_languages()
        self.assertEqual(wait(self.options_screen)["items"], view["items"])
        request("key", code=27)
        self.assertEqual(request("gui"), initial)
        request("input", action=self.options_screen)
        self.assertEqual(wait(self.options_screen)["focused"], 0)
        request("key", code=35)
        request("key", code=13)
        self.assertEqual(request("gui"), initial)
        request("key", code=8)
        self.assertEqual(wait(self.options_screen)["focused"], 0)
        request("key", code=27)
        self.assertEqual(request("gui"), initial)
        state = request("state")
        self.assertEqual(state["player"], start["player"])
        self.assertEqual(state["errors"], start["errors"])

    def test_pages(self):
        initial = request("gui")
        self.assertEqual(initial["screen"], "overworld")
        start = request("state")
        for letter, name in PAGES:
            action = "overworld." + name.lower()
            self.assertIn(action, initial["actions"])
            cursor = request("speech")["next"]
            key = request("key", code=ord(letter), ctrl=True)
            self.assertEqual(key["leaked"], [])
            view = request("gui")
            self.assertEqual(view["screen"], action)
            self.assertEqual(view["items"][0]["label"], name)
            self.assertEqual(view["actions"], ["mod.open", "ui.back"])
            self.assertEqual(request("key", code=87)["leaked"], [])
            self.assertEqual(request("gui"), view)
            self.assertEqual(request("key", code=27)["leaked"], [])
            self.assertEqual(request("gui"), initial)
            line, = request("speech", since=cursor)["lines"]
            self.assertEqual(line["text"], name)
            self.assertTrue(line["interrupt"])
            state = request("state")
            self.assertEqual(state["player"], start["player"])
            self.assertEqual(state["errors"], start["errors"])


if __name__ == "__main__":
    unittest.main()
