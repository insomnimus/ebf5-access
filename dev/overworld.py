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
        self.assertEqual(len([a for a in view["actions"] if a.startswith("cursor.")]), 19)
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
            self.assertEqual(press(82, shift=True), [f"4 tiles {vertical}{horizontal}"])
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
                    gains = result["wallGains"]
                    self.assertEqual(gains["left"] > 0, code != 39)
                    self.assertEqual(gains["right"] > 0, code != 37)
                self.assertEqual(result["player"], initial["player"])
                return
            self.skipTest("No suitable wall in a straight line from the player")
        finally:
            request("input", action="cursor.center")

    def test_scanner(self):
        actions = wait("overworld")["actions"]
        self.assertEqual(len([a for a in actions if a.startswith("scanner.")]), 7)

        def press(code, **mods):
            start = request("speech")["next"]
            self.assertEqual(request("key", code=code, **mods)["leaked"], [])
            line, = request("speech", since=start)["lines"]
            self.assertTrue(line["interrupt"])
            return line["text"]

        initial = request("state")
        scanner = initial["scanner"]
        categories = ["All", "Loot", "NPCs", "Enemies", "Exits", "Signs", "Objects"]
        start = [c.lower() for c in categories].index(scanner["category"])
        groups = []
        labels = {}
        for offset in range(1, 8):
            title = categories[(start + offset) % len(categories)]
            speech = press(34, ctrl=True)
            scanner = request("state")["scanner"]
            self.assertEqual(scanner["category"], title.lower())
            items = scanner["items"]
            ids = {item["id"] for item in items}
            self.assertEqual(len(ids), len(items))
            for item in items:
                self.assertEqual(labels.setdefault(item["id"], item["name"]), item["name"])
            if title == "All":
                everything = ids
            else:
                groups.append(ids)
            if not items:
                self.assertEqual(speech, title + ", No items")
                self.assertEqual(press(36), "No items")
                continue
            self.assertEqual(scanner["index"], 0)
            if title == "All":
                try:
                    self.assertEqual(press(36), items[0]["name"])
                    state = request("state")
                    for axis in ("x", "y"):
                        self.assertEqual(state["cursor"][axis], items[0][axis])
                    self.assertEqual(state["player"], initial["player"])
                    self.assertEqual(state["scanner"]["index"], 0)
                finally:
                    request("input", action="cursor.center")
            self.assertTrue(speech.startswith(f"{title}, {len(items)}, {items[0]['name']}, "))
            self.assertTrue(speech.endswith(f", 1 of {len(items)}"))
            for item in items:
                distance = sum(abs(item[k] - initial["player"][k]) for k in ("x", "y"))
                self.assertEqual(item["distance"], distance)
            if scanner["sort"] == "nearest":
                distances = [item["distance"] for item in items]
                self.assertEqual(distances, sorted(distances))
        self.assertEqual(set.union(*groups), everything)
        if initial["map"] == 152:
            self.assertEqual(scanner["mapName"], "Matt's House")
            # The higher-ID computer can be closer. Numbers follow the game IDs.
            computers = {key.split("#")[0]: name for key, name in labels.items()
                         if key.startswith("sign") and name.startswith("Computer")}
            self.assertEqual(computers, {"sign1": "Computer 1", "sign2": "Computer 2"})
        if initial["map"] == 23:
            self.assertEqual(scanner["mapName"], "Hope Harbor")
            # Three separate openings on the west edge, each multiple tiles wide.
            west = sorted(name for name in labels.values() if name.startswith("Exit to Matt's House"))
            self.assertEqual(west, [f"Exit to Matt's House {n}" for n in range(1, 4)])
        if scanner["items"]:
            size = len(scanner["items"])
            self.assertTrue(press(33).endswith(f", {size} of {size}"))
            self.assertTrue(press(34).endswith(f", 1 of {size}"))
        try:
            old = scanner["sort"]
            self.assertEqual(press(80, ctrl=True, shift=True),
                             "Alphabetical" if old == "nearest" else "Distance to the player")
            changed = request("state")["scanner"]
            self.assertNotEqual(changed["sort"], old)
            if scanner["items"]:
                self.assertGreaterEqual(changed["index"], 0)
                self.assertEqual(changed["items"][changed["index"]]["id"], scanner["items"][0]["id"])
        finally:
            if request("state")["scanner"]["sort"] != old:
                press(80, ctrl=True, shift=True)
        self.assertEqual(request("state")["errors"], initial["errors"])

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
        cues = start["cues"]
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
            cues["menuOpen"] += 1
            cues["menuClose"] += 1
            self.assertEqual(state["cues"], cues)
            self.assertEqual(state["player"], start["player"])
            self.assertEqual(state["errors"], start["errors"])


if __name__ == "__main__":
    unittest.main()
