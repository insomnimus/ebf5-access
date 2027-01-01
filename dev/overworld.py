"""Run on the English overworld with default bindings. Never confirm Save or Quit."""
import re
import unittest

from client import request, wait
from options_checks import OptionsChecks


WALL_TILES = {1, 14, 68, 69}

PAGES = [
    ("I", "Items"), ("C", "Stats"), ("S", "Skills"), ("U", "Summons"),
    ("E", "Equips"), ("R", "Forge"), ("M", "Map"), ("N", "Info"),
    ("V", "Save"), ("P", "Party"), ("Q", "Quit"),
]


class OverworldTest(OptionsChecks, unittest.TestCase):
    options_screen = "overworld.options"

    def test_menu_search(self):
        self.assertNotIn("search.start", wait("overworld")["actions"])
        menu = request("input", action="overworld.forge")

        def press(code, **mods):
            self.assertEqual(request("key", code=code, **mods)["leaked"], [])
            return request("gui")

        try:
            cursor = request("speech")["next"]
            press(70, ctrl=True)
            line, = request("speech", since=cursor)["lines"]
            self.assertEqual(line["text"], "Search...")
            self.assertEqual(press(50, shift=True, character="'")["search"]["query"], "'")
            self.assertEqual(press(73, character="\u0131")["search"]["query"], "'\u0131")
            press(8)
            self.assertEqual(press(8)["search"]["query"], "")
            for char in "HaTs":
                view = press(ord(char.upper()), shift=char.isupper())
            self.assertEqual(view["search"]["matches"], [5, 7])
            self.assertEqual(view["focused"], menu["focused"])
            self.assertEqual(press(38)["search"]["focused"], 7)
            self.assertEqual(press(40)["search"]["focused"], 5)
            self.assertEqual(press(35)["search"]["focused"], 7)
            self.assertEqual(press(36)["search"]["focused"], 5)
            self.assertEqual(press(27), menu)
            request("input", action="search.start")
            for char in "HATSX":
                view = press(ord(char))
            self.assertEqual(view["search"]["matches"], [])
            self.assertEqual(press(8)["search"]["focused"], 5)
            cursor = request("speech")["next"]
            request("input", action="search.next")
            line, = request("speech", since=cursor)["lines"]
            self.assertEqual(line["text"], "Female Hats, 8 of 12")
            self.assertEqual(press(13), dict(menu, focused=7))
            press(70, ctrl=True)
            press(ord("Z"))
            self.assertEqual(press(13), dict(menu, focused=7))
        finally:
            if "search" in request("gui"):
                request("input", action="search.cancel")
            request("input", action="ui.back")

    def test_world_map(self):
        wait("overworld")
        player = request("state")["player"]
        view = request("input", action="overworld.map")
        try:
            x, y = view["x"], view["y"]
            self.assertIn(f"; you're here, {x},{y}", view["items"][0]["label"])
            self.assertEqual(view["category"], "questMarkers")
            for key, dx, dy in [(37 if x > 1 else 39, -1 if x > 1 else 1, 0),
                                (38 if y > 1 else 40, 0, -1 if y > 1 else 1)]:
                self.assertEqual(request("key", code=key)["leaked"], [])
                moved = request("gui")
                self.assertEqual((moved["x"], moved["y"]), (x + dx, y + dy))
                self.assertNotIn("; you're here", moved["items"][0]["label"])
                self.assertEqual(request("input", action="worldMap.center"), view)
            goal = request("input", action="worldMap.goal")
            self.assertIn(", story objective", goal["items"][0]["label"])
            scanned = request("input", action="worldMap.nextCategory")
            self.assertEqual(scanned["category"], "userMarkers")
            self.assertEqual(scanned["items"], goal["items"])
            cursor = request("speech")["next"]
            request("input", action="worldMap.coordinates")
            line, = request("speech", since=cursor)["lines"]
            self.assertEqual(line["text"], f"{goal['x']},{goal['y']}")
        finally:
            request("input", action="ui.back")
        self.assertEqual(request("state")["player"], player)

    def test_map_name(self):
        self.assertIn("overworld.mapName", wait("overworld")["actions"])
        name = request("state")["scanner"]["mapName"]
        self.assertTrue(name)
        start = request("speech")["next"]
        self.assertEqual(request("key", code=ord("Z"))["leaked"], [])
        lines = request("speech", since=start)["lines"]
        self.assertEqual([(line["text"], line["interrupt"]) for line in lines], [(name, True)])

    def test_cursor(self):
        view = wait("overworld")
        self.assertEqual(len([a for a in view["actions"] if a.startswith("cursor.")]), 20)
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
        self.assertEqual(press(89, shift=True), ["At character"])
        # Pick an inward diagonal on the 20 by 12 map, even at a corner.
        dx, dy = (1 if x < 10 else -1), (1 if y < 6 else -1)
        horizontal = "east" if dx > 0 else "west"
        vertical = "south" if dy > 0 else "north"
        samples = {True: [], False: []}
        try:
            for code in (38 + dx, 39 + dy, 38 + dx, 39 + dy):
                before = request("state")["cursor"]
                lines = press(code)
                cursor = request("state")["cursor"]
                silent = cursor["skipGround"] and cursor["tile"] == 0
                self.assertEqual(len(lines), 0 if silent else 1)
                if cursor["sounds"] > before["sounds"]:
                    samples[cursor["occupied"]].append(cursor["sample"])
            self.assertEqual(press(89), [f"{x + dx*2}, {y + dy*2}"])
            self.assertEqual(press(89, shift=True), [f"4 tiles {vertical}{horizontal}"])
            for occupied, bank in samples.items():
                size = 3 if occupied else 2
                for a, b in zip(bank, bank[1:]):
                    self.assertEqual(b, a % size + 1)
            player_label, = press(67)
            self.assertRegex(player_label, r"^Player, .+")
            self.assertTrue(request("state")["cursor"]["occupied"])
            press(38 + dx)
            self.assertFalse(request("state")["cursor"]["onPlayer"])
            self.assertEqual(press(38 - dx), [player_label])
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

    def test_cursor_ground(self):
        wait("overworld")
        initial = request("state")
        if initial["cursor"]["skipGround"]:
            self.skipTest("Requires default ground reporting")

        def act(action):
            start = request("speech")["next"]
            request("input", action=action)
            return [line["text"] for line in request("speech", since=start)["lines"]]

        try:
            for direction in ("east", "west", "north", "south"):
                act("cursor.center")
                step = "cursor." + direction
                spoken = act(step)
                tile = request("state")["cursor"]
                if tile["tile"] == 0 and not tile["onPlayer"]:
                    break
            else:
                self.skipTest("No adjacent empty ground")
            self.assertEqual(len(spoken), 1)
            self.assertEqual(len(act("cursor.toggleEmpty")), 1)
            self.assertEqual(len(act("cursor.center")), 1)
            self.assertEqual(act(step), [])
            silent = request("state")["cursor"]
            self.assertTrue(silent["skipGround"])
            self.assertEqual((silent["x"], silent["y"]), (tile["x"], tile["y"]))
            if tile["sounds"]:
                self.assertGreater(silent["sounds"], tile["sounds"])
            act("cursor.toggleEmpty")
            act("cursor.center")
            self.assertEqual(act(step), spoken)
        finally:
            if request("state")["cursor"]["skipGround"]:
                act("cursor.toggleEmpty")
            act("cursor.center")

    def test_cursor_character(self):
        wait("overworld")
        initial = request("state")
        player = initial["player"]
        if player["facingTile"] not in (7, 31, 32, 33, 34, 35):
            self.skipTest("Face a blocking NPC or enemy")
        code = {"left": 37, "up": 38, "right": 39, "down": 40}[player["facing"]]
        request("input", action="cursor.center")
        try:
            request("key", code=code, alt=True)
            self.assertTrue(request("state")["cursor"]["onPlayer"])
            start = request("speech")["next"]
            request("key", code=code, shift=True)
            result = request("state")
            self.assertEqual(result["cursor"]["tile"], player["facingTile"])
            self.assertTrue(result["cursor"]["occupied"])
            self.assertEqual(result["wallBumps"], initial["wallBumps"])
            self.assertEqual(result["player"], player)
            line, = request("speech", since=start)["lines"]
            self.assertTrue(line["interrupt"] and line["text"])
        finally:
            request("input", action="cursor.center")

    def test_cursor_nonwall(self):
        wait("overworld")
        initial = request("state")
        checked = False
        try:
            for direction in ("south", "east", "north", "west"):
                request("input", action="cursor.center")
                request("input", action=f"cursor.{direction}Until")
                edge = request("state")["cursor"]
                request("input", action=f"cursor.{direction}Ignore")
                target = request("state")["cursor"]
                if (target["x"], target["y"]) == (edge["x"], edge["y"]):
                    continue
                if not target["occupied"] or target["tile"] in WALL_TILES:
                    continue
                request("input", action="cursor.center")
                request("input", action=f"cursor.{direction}Until")
                request("input", action=f"cursor.{direction}")
                result = request("state")
                for key in ("x", "y", "tile", "occupied"):
                    self.assertEqual(result["cursor"][key], target[key])
                self.assertEqual(result["wallBumps"], initial["wallBumps"])
                self.assertEqual(result["player"], initial["player"])
                checked = True
            if not checked:
                self.skipTest("No occupied non-wall tile in a straight line")
        finally:
            request("input", action="cursor.center")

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
                request("key", code=code)
                wall = request("state")["cursor"]
                if wall["tile"] not in WALL_TILES:
                    continue
                before = request("state")["wallBumps"]
                request("key", code=code, shift=True)
                self.assertEqual(request("state")["cursor"][axis], wall[axis] + delta)
                self.assertEqual(request("state")["wallBumps"], before)
                reverse = code - 2 * delta
                request("key", code=reverse)
                request("key", code=reverse, shift=True)
                clear = request("state")["cursor"]
                self.assertEqual(clear[axis], edge[axis])
                start = request("speech")["next"]
                request("key", code=code, shift=True)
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

    def test_cursor_edge_exit(self):
        wait("overworld")
        initial = request("state")
        scanner = initial["scanner"]
        items = scanner["items"]
        index = scanner["index"]
        for _ in items:
            if index < 0:
                index = len(items) - 1
                request("input", action="scanner.previous")
            item = items[index]
            if item["edge"] and item["distance"]:
                break
            request("input", action="scanner.previous")
            index = (index - 1) % len(items)
        else:
            self.skipTest("Select a category containing a map edge exit")

        inward, outward = {"left": ("east", "west"), "right": ("west", "east"),
                           "up": ("south", "north"), "down": ("north", "south")}[item["edge"]]
        for action in ("cursor.toScanner", "cursor." + outward + "Ignore"):
            start = request("speech")["next"]
            request("input", action=action)
            line, = request("speech", since=start)["lines"]
            self.assertEqual(line["text"], item["name"])
            self.assertTrue(line["interrupt"])
            state = request("state")
            self.assertEqual(state["player"], initial["player"])
            for axis in ("x", "y"):
                self.assertEqual(state["cursor"][axis], item[axis])
            if action == "cursor.toScanner":
                request("input", action="cursor." + inward + "Ignore")

    def test_scanner(self):
        actions = wait("overworld")["actions"]
        shortcuts = {"Exits": 69, "Loot": 81, "Enemies": 82, "NPCs": 78, "Signs": 84, "Objects": 79}
        self.assertEqual(len([a for a in actions if a.startswith("scanner.")]), 6 + 2 * len(shortcuts))

        def press(code, **mods):
            start = request("speech")["next"]
            self.assertEqual(request("key", code=code, **mods)["leaked"], [])
            line, = request("speech", since=start)["lines"]
            self.assertTrue(line["interrupt"])
            return line["text"]

        initial = request("state")
        scanner = initial["scanner"]
        categories = ["All", "Loot", "NPCs", "Enemies", "Exits", "Signs", "Objects"]
        start = scanner["category"]
        visited = []
        groups = []
        labels = {}
        label_keys = {}
        for _ in categories:
            speech = press(34, ctrl=True)
            scanner = request("state")["scanner"]
            title = next(c for c in categories if c.lower() == scanner["category"])
            self.assertNotIn(title, visited)
            visited.append(title)
            items = scanner["items"]
            ids = {item["id"] for item in items}
            self.assertEqual(len(ids), len(items))
            for item in items:
                self.assertEqual(labels.setdefault(item["id"], item["name"]), item["name"])
                self.assertTrue(item["labelKey"].startswith(f"map:{initial['map']}:"))
                self.assertEqual(label_keys.setdefault(item["id"], item["labelKey"]), item["labelKey"])
            if title == "All":
                everything = ids
            else:
                groups.append(ids)
            if not items:
                self.assertEqual(speech, title + ", empty")
                self.assertEqual(press(36), title + ", empty")
                self.assertEqual(title, "All")
                break
            self.assertEqual(scanner["index"], 0)
            origin = request("state")["cursor"] if scanner["sort"] == "nearestCursor" else initial["player"]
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
                distance = sum(abs(item[k] - origin[k]) for k in ("x", "y"))
                self.assertEqual(item["distance"], distance)
            if scanner["sort"] != "alphabetical":
                distances = [item["distance"] for item in items]
                self.assertEqual(distances, sorted(distances))
            if scanner["category"] == start:
                break
        self.assertEqual(scanner["category"], start)
        self.assertEqual(set().union(*groups), everything)
        pos = visited.index("All")
        self.assertEqual(visited[pos:] + visited[:pos], [c for c in categories if c in visited])
        for title in reversed(visited):
            self.assertEqual(request("state")["scanner"]["category"], title.lower())
            press(33, ctrl=True)
        self.assertEqual(request("state")["scanner"]["category"], start)
        if initial["map"] == 152:
            self.assertEqual(scanner["mapName"], "Matt's House")
            # The higher-ID computer can be closer. Numbers follow the game IDs.
            computers = {key.split("#")[0]: name for key, name in labels.items()
                         if key.startswith("sign") and name.startswith("Computer")}
            self.assertEqual(computers, {"sign1": "Computer 1", "sign2": "Computer 2"})
            for item_id, key in label_keys.items():
                name = item_id.split("#")[0]
                if name in computers:
                    self.assertEqual(key, f"map:152:{name}")
        if initial["map"] == 23:
            self.assertEqual(scanner["mapName"], "Hope Harbor Beach")
            # Three separate openings on the west edge, each multiple tiles wide.
            west = sorted(name for name in labels.values() if name.startswith("Outside Matt's House"))
            self.assertEqual(west, [f"Outside Matt's House {n}" for n in range(1, 4)])
        if scanner["items"]:
            size = len(scanner["items"])
            self.assertTrue(press(33).endswith(f", {size} of {size}"))
            self.assertTrue(press(34).endswith(f", 1 of {size}"))
        modes = {"nearestCursor": "Distance to the cursor", "nearest": "Distance to the player",
                 "alphabetical": "Alphabetical"}
        old = scanner["sort"]
        order = list(modes)
        try:
            for step in range(1, len(order) + 1):
                mode = order[(order.index(old) + step) % len(order)]
                before = request("state")["scanner"]
                self.assertEqual(press(80, ctrl=True, shift=True), modes[mode])
                changed = request("state")["scanner"]
                self.assertEqual(changed["sort"], mode)
                if before["index"] >= 0:
                    self.assertGreaterEqual(changed["index"], 0)
                    self.assertEqual(changed["items"][changed["index"]]["id"],
                                     before["items"][before["index"]]["id"])
                if mode == "nearestCursor" and changed["items"]:
                    press(33)
                    current = request("state")["scanner"]
                    target = current["items"][current["index"]]
                    press(36)
                    moved = request("state")["scanner"]
                    self.assertEqual(moved["items"][moved["index"]]["id"], target["id"])
                    distances = [item["distance"] for item in moved["items"]]
                    self.assertEqual(distances, sorted(distances))
                    self.assertEqual(distances[moved["index"]], 0)
        finally:
            request("input", action="cursor.center")
            for _ in range(len(order)):
                if request("state")["scanner"]["sort"] == old:
                    break
                press(80, ctrl=True, shift=True)
        for title, code in shortcuts.items():
            for reverse in (False, True):
                if request("state")["scanner"]["category"] == title.lower():
                    press(34, ctrl=True)
                before = request("state")["scanner"]
                speech = press(code, shift=reverse)
                current = request("state")["scanner"]
                if title not in visited:
                    self.assertEqual(speech, title + ", empty")
                    self.assertEqual(current, before)
                    continue
                self.assertEqual(current["category"], title.lower())
                size = len(current["items"])
                index = size - 1 if reverse else 0
                self.assertEqual(current["index"], index)
                self.assertTrue(speech.startswith(current["items"][index]["name"] + ", "))
                self.assertTrue(speech.endswith(f", {index + 1} of {size}"))
                for shift in (True, False, False, True):
                    index = (index + (-1 if shift else 1)) % size
                    speech = press(code, shift=shift)
                    self.assertTrue(speech.startswith(current["items"][index]["name"] + ", "))
                    self.assertTrue(speech.endswith(f", {index + 1} of {size}"))
                    self.assertEqual(request("state")["scanner"]["index"], index)
        for _ in visited:
            if request("state")["scanner"]["category"] == start:
                break
            press(34, ctrl=True)
        self.assertEqual(request("state")["errors"], initial["errors"])

    def test_cheats(self):
        wait("overworld")
        options = request("input", action=self.options_screen)
        button = next(i for i, item in enumerate(options["items"]) if item["id"] == "cheats")
        for _ in range(button):
            request("input", action="ui.down")
        cursor = request("speech")["next"]
        request("key", code=13)
        view = wait("overworld.options.cheats")
        line, = request("speech", since=cursor)["lines"]
        self.assertIn("Epic difficulty medals", line["text"])
        self.assertIn("save file", line["text"])
        rows = view["items"][1:-1]
        self.assertTrue(all(row["role"] == "checkbox" for row in rows))
        self.assertEqual([row["id"] for row in rows if row["id"].startswith("h")],
                         [f"h{i}" for i in range(1, 16)])
        self.assertIn("Does not disable", next(row["label"] for row in rows if row["id"] == "c6"))
        request("key", code=40)
        cursor = request("speech")["next"]
        request("input", action="buffer.down")
        line, = request("speech", since=cursor)["lines"]
        self.assertIn("elemental weaknesses", line["text"])
        # More SP has no mutually exclusive counterpart.
        request("key", code=40)
        self.assertEqual(rows[1]["id"], "c2")
        cursor = request("speech")["next"]
        request("key", code=13)
        request("key", code=13)
        lines = request("speech", since=cursor)["lines"]
        self.assertCountEqual([line["text"] for line in lines], ["Checked", "Unchecked"])
        self.assertEqual(request("gui")["items"], view["items"])
        request("key", code=27)
        self.assertEqual(wait(self.options_screen)["focused"], button)
        request("key", code=27)
        wait("overworld")

    def test_options(self):
        initial = wait("overworld")
        start = request("state")
        cursor = request("speech")["next"]
        self.assertEqual(request("key", code=27)["leaked"], [])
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
        request("key", code=27)
        self.assertEqual(wait(self.options_screen)["focused"], 0)
        request("key", code=27)
        self.assertEqual(request("gui"), initial)
        state = request("state")
        self.assertEqual(state["player"], start["player"])
        self.assertEqual(state["errors"], start["errors"])

    def test_items(self):
        initial = wait("overworld")
        start = request("state")
        changes = start["cues"]["tabChange"]

        def key(code, ctrl=False, shift=False):
            cursor = request("speech")["next"]
            self.assertEqual(request("key", code=code, ctrl=ctrl, shift=shift)["leaked"], [])
            line, = request("speech", since=cursor)["lines"]
            self.assertTrue(line["interrupt"])
            return line["text"]

        self.assertEqual(key(40, True), "No buffer")
        self.assertTrue(key(73, True).startswith("Food, tab 1 of 4"))
        self.assertEqual(request("state")["cues"]["tabChange"], changes)
        for code, shift, tab in [(9, True, 4), (9, False, 1), (50, False, 2), (51, False, 3),
                                 (52, False, 4), (49, False, 1)]:
            label = ["Food", "Steroids", "Crafting", "Key"][tab - 1]
            self.assertTrue(key(code, ctrl=code != 9, shift=shift).startswith(f"{label}, tab {tab} of 4"))
            view = wait("overworld.items")
            self.assertEqual((view["tab"], view["focused"]), (tab, -1))
            self.assertEqual(key(37, True), "No buffer")
            changes += 1
            self.assertEqual(request("state")["cues"]["tabChange"], changes)
            rows = view["items"]
            for arrow, action in [(37, "ui.left"), (39, "ui.right")]:
                self.assertNotIn(action, view["actions"])
                request("key", code=arrow)
                self.assertEqual(request("gui")["focused"], -1)
            if rows:
                for i in range(min(len(rows), 4)):
                    self.assertTrue(key(40).endswith(f", {i + 1} of {len(rows)}"))
                for i in reversed(range(min(len(rows), 4) - 1)):
                    self.assertTrue(key(38).endswith(f", {i + 1} of {len(rows)}"))
                key(48 + tab, True)
            else:
                self.assertEqual(key(38), "No items")
                self.assertEqual(key(40), "No items")
                self.assertEqual(request("gui")["focused"], -1)
            if tab == 4:
                self.assertEqual(len(rows), 65)
                owned = sum(not row.get("missing") for row in rows)
                self.assertEqual([bool(row.get("missing")) for row in rows],
                                 [False] * owned + [True] * (65 - owned))
                self.assertEqual(key(52, True), f"Key, tab 4 of 4, {65 - owned} missing")
                if owned < len(rows):
                    self.assertEqual(key(35), "Missing key item, 65 of 65")
                    self.assertEqual(key(40, True), "No buffer")
                key(52, True)
                if not owned:
                    continue
            if view["items"]:
                first = view["items"][0]
                usable = ", usable" if first["usable"] else ""
                expected = f"{first['label']} {first['value']}{usable}, 1 of {len(view['items'])}"
                self.assertEqual(key(40), expected)
                if len(view["items"]) == 1:
                    self.assertEqual(key(38), expected)
                    self.assertEqual(key(40), expected)
                category = {1: "Food", 2: "Steroid", 3: "Crafting material", 4: "Key item"}[tab]
                header = f"{first['label']}, {category}"
                self.assertEqual(key(40, True), header)
                description = key(40, True)
                self.assertNotEqual(description, "No buffer")
                cursor = request("speech")["next"]
                request("input", action="buffer.down")
                prices = request("speech", since=cursor)["lines"]
                if tab in (2, 4):
                    self.assertEqual(prices, [])
                elif prices:
                    price, = prices
                    self.assertTrue(price["text"].startswith("Sell "))
                    self.assertNotIn("Buy", price["text"])
                self.assertEqual(key(39, True), "Details")
                if len(view["items"]) > 1:
                    key(35)
                    key(36)
                    self.assertEqual(key(40, True), header)
                    self.assertEqual(key(40, True), description)
                if tab == 1 and any(row["id"] == "bru" for row in view["items"]):
                    brew = next(i for i, row in enumerate(view["items"]) if row["id"] == "bru")
                    for _ in range(brew):
                        request("input", action="ui.next")
                    self.assertFalse(view["items"][brew]["usable"])
                    self.assertEqual(key(13), "Can't use Iron Brew. Only usable in battle")
                    request("input", action="ui.first")
                if first["usable"]:
                    key(13)
                    self.assertEqual(wait("overworld.items.target")["focused"], 0)
                    self.assertEqual(key(38, True), "No buffer")
                    key(27)
                    self.assertEqual(request("gui")["focused"], 0)
        key(49, True)
        self.assertEqual(request("state")["cues"]["tabChange"], changes)
        request("key", code=27)
        self.assertEqual(request("gui"), initial)
        self.assertEqual(request("state")["errors"], start["errors"])

    def test_equips(self):
        initial = wait("overworld")
        request("input", action="overworld.equips")
        selector = request("input", action="ui.last")
        view = request("input", action="ui.activate")
        self.assertEqual(view["items"][0]["label"], selector["items"][-1]["label"])
        self.assertEqual([row["id"] for row in view["items"]],
                         ["name", "weapon", "hat", "armor", "flair1", "flair2", "flair3",
                          "savePreset", "presets"])
        for action, button in (("ui.last", "presets"), ("ui.up", "savePreset")):
            parent = request("input", action=action)
            self.assertEqual(parent["items"][parent["focused"]]["id"], button)
            presets = request("input", action="ui.activate")
            self.assertEqual(presets["screen"], "overworld.equips." + button)
            self.assertEqual(len(presets["items"]), 6)
            self.assertEqual("ui.remove" in presets["actions"], button == "presets")
            self.assertEqual(request("input", action="ui.last")["focused"], 5)
            self.assertEqual(request("input", action="ui.back"), parent)
        request("input", action="ui.first")
        for slot in range(1, 7):
            parent = request("input", action="ui.down")
            self.assertEqual(parent["focused"], slot)
            if slot <= 3:
                start = request("speech")["next"]
                self.assertEqual(request("key", code=46)["leaked"], [])
                line, = request("speech", since=start)["lines"]
                self.assertEqual(line["text"], "You can't go without " + ["", "a weapon", "a hat", "an armor"][slot])
            start = request("speech")["next"]
            choices = request("input", action="ui.activate")
            if choices["screen"] == "overworld.equips.choices":
                self.assertTrue(choices["items"])
                start = request("speech")["next"]
                for _ in range(3):
                    request("input", action="buffer.previous")
                    request("input", action="buffer.down")
                lines = [line["text"] for line in request("speech", since=start)["lines"]]
                self.assertEqual(lines[0], "Stat changes")
                self.assertIn(parent["items"][slot]["value"], lines[2])
                self.assertEqual(lines[4], choices["items"][0]["label"])
                self.assertEqual(request("input", action="ui.back"), parent)
            else:
                self.assertEqual(choices, parent)
                line, = request("speech", since=start)["lines"]
                self.assertEqual(line["text"], "No other suitable equipment found")
        self.assertEqual(request("key", code=27)["leaked"], [])
        self.assertEqual(request("gui"), initial)

    def test_forge(self):
        def act(action):
            return request("input", action=action)

        def cycle(tab, count, reverse=False):
            self.assertEqual(request("key", code=9, shift=reverse)["leaked"], [])
            view = request("gui")
            self.assertEqual((view["tab"], view["tabCount"]), (tab, count))
            self.assertEqual([a for a in view["actions"] if a.startswith("tab.") and a[-1].isdigit()],
                             [f"tab.{i}" for i in range(1, count + 1)])
            return view

        initial = wait("overworld")
        errors = request("state")["errors"]
        categories = act("overworld.forge")
        self.assertEqual(len(categories["items"]), 12)
        self.assertEqual([row["label"] for row in categories["items"][-3:]],
                         ["Flair Page 1", "Flair Page 2", "Flair Page 3"])
        equipment = act("ui.activate")
        for view in (categories, equipment):
            self.assertEqual(view["tabCount"], 0)
            self.assertFalse(any(action.startswith("tab.") for action in view["actions"]))
        self.assertEqual(equipment["screen"], "overworld.forge.list")
        sword = equipment["items"][0]
        cursor = request("speech")["next"]
        act("buffer.next")
        act("buffer.down")
        act("buffer.next")
        lines = request("speech", since=cursor)["lines"]
        self.assertEqual(len(lines), 3)
        self.assertEqual(lines[0]["text"], sword["label"])
        self.assertEqual(lines[1]["text"], sword["label"] + ", Sword")
        self.assertEqual(lines[2]["text"], sword["label"])
        preview = act("ui.activate")
        self.assertEqual((preview["tab"], preview["tabName"]), (1, "Current level"))
        rows = preview["items"]
        self.assertEqual(rows[0]["label"], sword["label"] + ", " + sword["value"])
        for index, row in enumerate(rows):
            if index:
                act("ui.down")
            if row["id"].startswith("attribute") or row["id"] in ("current", "new"):
                cursor = request("speech")["next"]
                act("buffer.down")
                line, = request("speech", since=cursor)["lines"]
                self.assertNotEqual(line["text"], "No buffer")
                if row["label"].startswith("Evade "):
                    act("buffer.down")
                    help_lines = request("speech", since=cursor)["lines"]
                    self.assertIn("accuracy divided by", " ".join(x["text"] for x in help_lines))
                if row["label"].startswith("Chill & Freeze resist"):
                    self.assertTrue(line["text"].startswith("Chill."))
                    act("buffer.down")
                    self.assertTrue(request("speech", since=cursor)["lines"][-1]["text"].startswith("Freeze."))
        self.assertNotIn("new", [row["id"] for row in rows])
        if rows[-1]["id"] == "upgrade":
            current = request("gui")
            future = cycle(2, 2)
            self.assertEqual(future["tabName"], "Next level")
            level = int(sword["value"].split()[-1])
            self.assertEqual(future["items"][0]["label"], f"{sword['label']}, Level {level + 1}")
            # Compare simple percentage stats by name, including newly gained resistances.
            def stats(items):
                for row in items:
                    if row["id"].startswith("attribute"):
                        match = re.fullmatch(r"([^,]+) (-?\d+)%(.*)", row["label"])
                        if match:
                            yield match[1], int(match[2]), match[3]

            before = {}
            for name, value, suffix in stats(rows):
                self.assertEqual(suffix, "")
                before[name] = value
            for name, value, suffix in stats(future["items"]):
                delta = value - before.get(name, 0)
                self.assertEqual(suffix, f" ({delta:+d}%)" if delta else "")
            self.assertEqual(future["focused"], 0)
            act("ui.down")
            self.assertEqual(cycle(1, 2, reverse=True), current)
            self.assertEqual(act("tab.2")["focused"], 1)
            self.assertEqual(act("tab.1"), current)
            cost = next(i for i, row in enumerate(rows) if row["id"] == "cost")
            self.assertEqual(future["items"][-len(rows[cost:]):], rows[cost:])
            for row in rows[cost + 1:-1]:
                self.assertRegex(row["label"], r" × \d+ \(\d+\)$")
            act("ui.first")
            cursor = request("speech")["next"]
            button = act("ui.last")
            if rows[-1]["disabled"]:
                self.assertEqual(act("ui.activate"), button)
                lines = request("speech", since=cursor)["lines"]
                self.assertEqual(len(lines), 2)
                for line in lines:
                    self.assertTrue(line["text"].startswith("Upgrade button disabled "))
            act("tab.2")
        else:
            self.assertEqual(preview["tabCount"], 1)
            self.assertEqual(rows[-1]["id"], "complete")

        def escape():
            self.assertEqual(request("key", code=27)["leaked"], [])
            return request("gui")

        self.assertEqual(escape(), equipment)
        if len(equipment["items"]) > 1:
            other = act("ui.down")
            changed = act("ui.activate")
            self.assertEqual((changed["focused"], changed["tab"]), (0, 1))
            self.assertEqual(escape(), other)
        self.assertEqual(escape(), categories)
        last = act("ui.last")
        self.assertEqual(act("ui.activate")["screen"], "overworld.forge.list")
        self.assertEqual(escape(), last)
        self.assertEqual(escape(), initial)
        self.assertEqual(request("state")["errors"], errors)

    def test_stats(self):
        initial = wait("overworld")
        selector = request("input", action="overworld.stats")
        request("key", code=35)
        request("key", code=13)
        view = wait("overworld.stats.details")
        rows = view["items"]
        self.assertEqual(rows[0]["label"], selector["items"][-1]["label"])
        self.assertEqual(len(rows), 32)
        self.assertTrue(all(i["role"] == "text" and i["value"] for i in rows))
        self.assertIn("Base x Equips", rows[3]["value"])
        self.assertTrue(all(i["value"].endswith("%") for i in rows[10:]))
        for row in rows[1:]:
            cursor = request("speech")["next"]
            request("input", action="ui.down")
            if row["id"] in ("thunder", "stun"):
                name = row["id"].capitalize()
                request("key", code=40, ctrl=True)
                focus, tooltip = request("speech", since=cursor)["lines"]
                self.assertTrue(focus["text"].startswith(f"{name} resist {row['value']}, "))
                self.assertEqual(tooltip["text"], name)
            if row["id"] == "stun":
                break
        self.assertEqual(request("input", action="ui.last")["focused"], len(rows) - 1)
        self.assertEqual(request("key", code=27)["leaked"], [])
        self.assertEqual(request("gui"), initial)

    def test_quit_cancel(self):
        wait("overworld")
        request("input", action="overworld.quit")
        cursor = request("speech")["next"]
        for code in (38, 40, 40):
            self.assertEqual(request("key", code=code)["leaked"], [])
        self.assertEqual(request("gui")["focused"], 1)
        request("key", code=27)
        wait("overworld")
        line, = request("speech", since=cursor)["lines"]
        self.assertEqual(line["text"], "Yes button 2 of 2")
        view = request("input", action="overworld.quit")
        self.assertEqual(view["items"][view["focused"]]["id"], "cancel")
        request("key", code=13)
        wait("overworld")

    def test_save_slots(self):
        def press(action):
            return request("input", action="ui." + action)

        view = request("input", action="overworld.save")
        self.assertEqual([row["id"] for row in view["items"]], [f"slot.{i}" for i in range(1, 9)])
        for i, row in enumerate(view["items"]):
            self.assertTrue(row["label"].startswith("Auto-Save, " if i == 7 else f"File {i + 1}, "))
            self.assertEqual(row["disabled"], i == 7)
            if not row["label"].endswith(", Empty"):
                self.assertRegex(row["label"], r", .+, Play time: \d+:\d\d, EXP Level: \d+$")
                if i != 7:
                    prompt = press("activate")
                    self.assertEqual(prompt["screen"], "overworld.save.overwrite")
                    self.assertEqual(prompt["items"][0]["label"], "No")
                    self.assertEqual(press("back")["focused"], i)
            press("down")
        self.assertEqual(press("activate")["focused"], 7)
        self.assertEqual(press("back")["screen"], "overworld")

    def test_skills(self):
        wait("overworld")
        errors = request("state")["errors"]

        def act(action):
            return request("input", action=action)

        def key(code, **mods):
            self.assertEqual(request("key", code=code, **mods)["leaked"], [])
            return request("gui")

        selector = act("overworld.skills")
        try:
            if selector["items"][0]["id"] != "player1":
                self.skipTest("Matt is required for the Steal Item comparison")
            skills = act("ui.activate")
            self.assertEqual(skills["screen"], "overworld.skills.list")
            self.assertEqual(skills["tab"], 1)
            items = skills["items"]
            unlearned = ["Not learned" in item["label"] for item in items]
            self.assertEqual(unlearned, sorted(unlearned))
            ids = [item["id"] for item in items]
            # These learned skills retain their original row-major order.
            steal = ids.index("stealitem")
            self.assertLess(steal, ids.index("temper"))
            self.assertLess(ids.index("temper"), ids.index("swordslash"))
            cursor = request("speech")["next"]
            self.assertEqual(key(39), skills)
            self.assertEqual(key(37), skills)
            self.assertEqual(key(38), skills)
            self.assertEqual(key(40)["focused"], 1)
            line, = request("speech", since=cursor)["lines"]
            self.assertTrue(line["interrupt"])
            self.assertIn(items[1]["label"], line["text"])
            self.assertEqual(key(38), skills)
            for _ in range(steal):
                act("ui.down")
            cursor = request("speech")["next"]
            for action in ("buffer.next", "buffer.down", "buffer.next", "buffer.down"):
                act(action)
            lines = [entry["text"] for entry in request("speech", since=cursor)["lines"]]
            self.assertEqual(lines[::2], ["Next level", "Current level"])
            self.assertIn("Steal Item", lines[3])
            details = act("ui.activate")
            self.assertEqual(details["screen"], "overworld.skills.details")
            if lines[3] == "Max level reached":
                self.assertEqual(details["items"][1]["id"], "max")
                self.assertNotIn("tab.2", details["actions"])
            else:
                preview = key(9)
                self.assertEqual(preview["items"][0]["label"], lines[3])
                self.assertEqual(preview["items"][1]["id"], "upgrade")
                if lines[1].endswith("Level 1"):
                    self.assertIn("Power 10 (+5)", [it["label"] for it in preview["items"]])
                if preview["items"][1]["disabled"]:
                    button = act("ui.down")
                    self.assertEqual(act("ui.activate"), button)
            self.assertEqual(act("ui.back"), dict(skills, focused=steal))
            self.assertEqual(act("tab.2")["tab"], 2)
            limits = act("tab.3")
            self.assertIn("LIMIT BREAK", limits["items"][0]["label"])
            self.assertEqual(act("tab.4")["tab"], 4)
            self.assertEqual(act("tab.1"), dict(skills, focused=steal))
            for _ in range(ids.index("temper") - steal):
                act("ui.down")
            temper = act("ui.activate")
            for tab in ("tab.1", "tab.2"):
                if tab not in temper["actions"]:
                    continue
                view = act(tab)
                labels = [row["label"] for row in view["items"]]
                self.assertIn("Has a 1-turn cooldown.", labels)
                for prefix, tip in (("Status Brave", "Brave."), ("Buff Attack", "Attack Up.")):
                    target = next(i for i, label in enumerate(labels) if label.startswith(prefix))
                    for _ in range(target - view["focused"]):
                        view = act("ui.down")
                    self.assertEqual(view["focused"], target)
                    cursor = request("speech")["next"]
                    act("buffer.down")
                    line, = request("speech", since=cursor)["lines"]
                    self.assertTrue(line["text"].startswith(tip), line)
            self.assertEqual(act("ui.back")["focused"], ids.index("temper"))
            self.assertEqual(key(27)["screen"], "overworld")
        finally:
            for _ in range(3):
                if not request("gui")["screen"].startswith("overworld.skills"):
                    break
                act("ui.back")
        self.assertEqual(request("state")["errors"], errors)

    def test_info(self):
        wait("overworld")
        start = request("state")

        def act(action):
            return request("input", action=action)

        try:
            quests = act("overworld.info")
            self.assertEqual(quests["tabName"], "Quests")
            self.assertEqual(quests["tabCount"], 5)
            self.assertEqual(quests["focused"], 0 if quests["items"] else -1)
            self.assertEqual(act("tab.previous")["tabName"], "Cards")
            self.assertEqual(request("gui")["items"][0]["id"], "total")
            self.assertEqual(act("tab.next"), quests)
            foes = act("tab.2")
            self.assertEqual(foes["tabName"], "Bestiary")
            if foes["items"]:
                last = act("ui.last")
                details = act("ui.activate")
                self.assertEqual(details["screen"], "overworld.info.foe")
                self.assertIn(last["items"][-1]["label"], details["summary"])
                self.assertEqual(details["items"][0]["id"], "stats.0")
                self.assertEqual(act("ui.down")["items"][1]["id"], "stats.1")
                self.assertEqual(request("gui")["focused"], 1)
                self.assertEqual(act("ui.last")["items"][-1]["id"], "back")
                self.assertEqual(act("ui.back"), last)
                act("search.start")
                self.assertEqual(act("search.first")["search"]["focused"], 0)
                self.assertEqual(act("search.finish")["focused"], 0)
            medals = act("tab.next")
            self.assertEqual(medals["tabName"], "Medals")
            self.assertEqual(medals["items"][0]["id"], "syncAll")
            statuses = [row["value"].startswith("unlocked") for row in medals["items"][1:-1]]
            self.assertEqual(statuses, sorted(statuses, reverse=True))
            if not request("status")["steam"]:
                self.assertEqual(act("ui.activate"), medals)
            self.assertEqual(medals["items"][-1]["id"], "delete")
            delete = act("ui.last")
            prompt = act("ui.activate")
            self.assertEqual(prompt["screen"], "overworld.info.delete")
            self.assertNotIn("tab.next", prompt["actions"])
            self.assertEqual(prompt["items"][prompt["focused"]]["label"], "No")
            self.assertEqual(act("ui.back"), delete)
            records = act("tab.next")
            self.assertEqual(records["tabName"], "Records")
            self.assertEqual(len(records["items"]), 13)
            self.assertEqual(act("tab.previous"), delete)
            self.assertEqual(request("key", code=53, ctrl=True)["leaked"], [])
            self.assertEqual(request("gui")["tab"], 5)
        finally:
            for _ in range(2):
                if request("gui")["screen"].startswith("overworld.info"):
                    act("ui.back")
        self.assertEqual(request("gui")["screen"], "overworld")
        for field in ("player", "errors"):
            self.assertEqual(request("state")[field], start[field])

    def test_party(self):
        def act(action):
            return request("input", action="ui." + action)

        view = request("input", action="overworld.party")
        rows = view["items"]
        try:
            for step, indices in [("down", range(1, len(rows))), ("up", range(len(rows)-2, -1, -1))]:
                for i in indices:
                    cursor = request("speech")["next"]
                    self.assertEqual(act(step)["focused"], i)
                    line, = request("speech", since=cursor)["lines"]
                    prefix = "Backup, " if step == "down" and i == 3 else (
                        "Active Party, " if step == "up" and i == 2 else "")
                    self.assertEqual(line["text"], f"{prefix}{rows[i]['label']} {rows[i]['value']}, {i+1} of {len(rows)}")
            if len(rows) > 1:
                self.assertTrue(act("drag")["dragging"])
                cursor = request("speech")["next"]
                self.assertEqual(act("last")["items"], rows)
                line, = request("speech", since=cursor)["lines"]
                section = "Backup, " if len(rows) > 3 else ""
                self.assertEqual(line["text"], f"{section}Swap with {rows[-1]['label']}, {len(rows)} of {len(rows)}")
                self.assertEqual(act("back"), view)
                view = act("down")
            card = act("activate")
            self.assertEqual(card["screen"], "overworld.party.card")
            for i, screen in enumerate(("stats.details", "skills.list", "equips.slots", "items")):
                if i:
                    card = act("down")
                self.assertEqual(act("activate")["screen"], "overworld." + screen)
                self.assertEqual(act("back"), card)
            self.assertEqual(act("back"), view)
        finally:
            for _ in range(5):
                if request("gui")["screen"] == "overworld":
                    break
                act("back")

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
            expected = name
            if name == "Items":
                self.assertEqual(view["tab"], 1)
                expected = "Food, tab 1 of 4" + ("" if view["items"] else ", No items")
            elif name == "Map":
                expected = view["items"][0]["label"]
                self.assertIn("worldMap.goal", view["actions"])
            elif name == "Party":
                first = view["items"][0]
                expected = f"Active Party, {first['label']} {first['value']}, 1 of {len(view['items'])}"
            elif name == "Forge":
                expected = "Forge, Categories, Swords, 1 of 12"
            elif name == "Summons":
                expected = ("Summons, Available summons, tab 1 of 2, Filter picker "
                            f"{view['items'][0]['value']}, 1 of {len(view['items'])}")
            elif name == "Info":
                expected = f"Quests, tab 1 of 5. {view['summary']}. "
                if view["items"]:
                    first = view["items"][0]
                    expected += f"{first['label']} {first['value']}, 1 of {len(view['items'])}"
            elif name in ("Stats", "Equips", "Skills"):
                expected = f"{name}, {view['items'][0]['label']}, 1 of {len(view['items'])}"
            elif name == "Save":
                self.assertEqual(len(view["items"]), 8)
                expected = f"Save, {view['items'][0]['label']}, 1 of 8"
            elif name == "Quit":
                self.assertEqual(view["focused"], 0)
                self.assertEqual([item["label"] for item in view["items"]], ["No", "Yes"])
                expected = "Return to title screen? No button 1 of 2"
            else:
                self.assertEqual(view["items"][0]["label"], name)
                self.assertEqual([a for a in view["actions"] if not a.startswith("buffer.")], ["mod.open", "ui.back"])
            self.assertEqual(request("key", code=87)["leaked"], [])
            self.assertEqual(request("gui"), view)
            self.assertEqual(request("key", code=27)["leaked"], [])
            self.assertEqual(request("gui"), initial)
            line, = request("speech", since=cursor)["lines"]
            self.assertEqual(line["text"], expected)
            self.assertTrue(line["interrupt"])
            state = request("state")
            cues["menuOpen"] += 1
            cues["menuClose"] += 1
            self.assertEqual(state["cues"], cues)
            self.assertEqual(state["player"], start["player"])
            self.assertEqual(state["errors"], start["errors"])


if __name__ == "__main__":
    unittest.main()
