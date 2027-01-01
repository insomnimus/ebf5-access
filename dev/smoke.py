"""Run against a fresh development session, before selecting a language."""
from pathlib import Path
import json
import unittest

from client import request, wait
from options_checks import OptionsChecks


class DevHostTest(OptionsChecks, unittest.TestCase):
    def test_navigation_and_reload(self):
        language = wait("language")
        self.assertEqual(language["focused"], 0)
        self.assertEqual([line["text"] for line in request("speech")["lines"]], ["English button 1 of 12"])
        cursor = request("speech")["next"]
        self.assertEqual(request("key", code=87)["leaked"], [])  # Unbound W
        self.assertEqual(request("gui"), language)
        for key, index in [(38, 0), (39, 0), (40, 1), (38, 0), (37, 0), (35, 11), (40, 11), (36, 0), (36, 0)]:
            self.assertEqual(request("key", code=key)["leaked"], [])
            self.assertEqual(request("gui")["focused"], index)
        self.assertEqual([line["text"] for line in request("speech", since=cursor)["lines"]],
                         [f"{language['items'][i]['label']} button {i+1} of 12" for i in [1, 0, 11, 0]])
        self.assertEqual(request("state")["cues"]["selection"], 4)
        request("key", code=13)
        wait("intro")
        request("input", action="ui.activate")
        title = wait("title")
        self.assertEqual(title["focused"], 0)
        self.assertEqual(request("speech")["lines"][-1]["text"], f"NEW GAME button 1 of {len(title['items'])}")
        for _ in range(3):
            view = request("input", action="ui.next")
        self.assertEqual(view["items"][view["focused"]]["label"], "OPTIONS")
        request("key", code=13)
        options = wait("options")
        self.assertEqual(options["focused"], 0)
        self.assertIn("Anti-aliasing", options["items"][0]["label"])
        self.assertTrue(any(row["type"] == "MainMenu" for row in request("tree", path=".", depth=1)))
        screenshot = Path(request("screenshot")["path"])
        image = screenshot.read_bytes()
        self.assertEqual(image[:8], b"\x89PNG\r\n\x1a\n")

        before = request("status")
        state = request("state")
        for i in range(1, 4):
            self.assertEqual(request("reload")["generation"], before["generation"] + i)
            wait("options")
        self.assertEqual(request("state")["rootName"], state["rootName"])
        self.assertGreaterEqual(request("status")["uptime"], before["uptime"])
        cursor = request("speech")["next"]
        request("key", code=40)
        page = request("speech", since=cursor)
        self.assertEqual(page["next"], cursor + 1)
        self.assertEqual(len(page["lines"]), 1)
        item = options["items"][1]
        self.assertEqual(page["lines"][0]["text"],
                         f"{item['label']} checkbox {item['value']}, 2 of {len(options['items'])}")
        self.assertTrue(page["lines"][0]["interrupt"])
        self.assertEqual(request("speech", since=page["next"])["lines"], [])
        self.assertRaises(RuntimeError, request, "input", action="unknown")
        self.check_options()
        self.check_languages()
        request("key", code=35)
        closes = request("state")["cues"]["menuClose"]
        request("key", code=13)
        self.assertEqual(wait("title")["focused"], 3)
        self.assertEqual(request("state")["cues"]["menuClose"], closes + 1)
        for position, screen in [(1, "continue"), (2, "custom"), (4, "medals"), (5, "credits")]:
            request("input", action="ui.first")
            for _ in range(position):
                request("input", action="ui.down")
            cues = request("state")["cues"]
            request("key", code=13)
            self.assertEqual(wait(screen)["focused"], 0)
            if screen == "medals" and not before["steam"]:
                medals = request("gui")
                self.assertEqual(medals["items"][0]["label"], "Sync All")
                statuses = [", unlocked." in row["label"] for row in medals["items"] if row["id"].startswith("medal.")]
                self.assertEqual(statuses, sorted(statuses, reverse=True))
                unlocked = sum(statuses)
                cursor = request("speech")["next"]
                request("key", code=13)
                line, = request("speech", since=cursor)["lines"]
                self.assertEqual(line["text"], f"Medals requested for Steam sync: {unlocked}")
                self.assertEqual(request("gui"), medals)
            request("key", code=40)
            self.assertEqual(request("gui")["focused"], 1)
            request("key", code=27)
            self.assertEqual(wait("title")["focused"], position)
            for cue in ("menuOpen", "menuClose", "selection"):
                cues[cue] += 1
            self.assertEqual(request("state")["cues"], cues)
        self.assertEqual(request("state")["errors"], state["errors"])
        self.check_bindings(Path(".tools/dev/ebf5-access/user/config.json"))

    def check_bindings(self, config):
        if config.exists() and json.loads(config.read_text(encoding="utf-8")).get("bindings"):
            self.fail("Binding tests require a dev profile with default bindings")

        def keys(*codes, **modifiers):
            for code in codes:
                request("key", code=code, **modifiers)
            return request("gui")

        def overrides():
            return json.loads(config.read_text(encoding="utf-8"))["bindings"]

        title = wait("title")
        self.assertEqual(keys(121), title)
        cues = request("state")["cues"]
        root = keys(121, alt=True)
        self.assertEqual(keys(121), root)
        self.assertEqual([it["label"] for it in root["items"]], ["Key Bindings", "Mod Settings", "About"])
        about = keys(35, 13, 40)
        self.assertEqual(about["items"][1]["role"], "text")
        self.assertRegex(about["items"][1]["label"], r"^Version: \d+\.\d+\.\d+$")
        self.assertEqual(keys(13, 27), dict(root, focused=2))
        cues["menuOpen"] += 2
        cues["selection"] += 2
        cues["menuClose"] += 1
        self.assertEqual(request("state")["cues"], cues)
        modes = keys(36, 13)
        self.assertEqual([it["id"] for it in modes["items"]],
                         ["global", "menus", "dialogues", "combat", "overworld", "inventory", "worldMap", "reset"])
        self.assertEqual(keys(13)["items"][0]["role"], "binding")
        nav = keys(27, 40, 13, 40, 40, 13)
        self.assertEqual([it["value"] for it in nav["items"]], ["Arrow down", "Arrow up", "Home", "End"])
        cursor = request("speech")["next"]
        self.assertEqual(keys(13, 16, 17, 18)["screen"], "mod.capture")
        line, = request("speech", since=cursor)["lines"]
        self.assertEqual(line["text"], "Press a key or key combination for Next item")
        self.assertTrue(line["interrupt"])
        self.assertIn("will unbind Previous item", keys(38)["items"][0]["label"])
        self.assertEqual(keys(27), nav)
        chord = dict(ctrl=True, alt=True, shift=True)
        keys(13)
        self.assertIn("Ctrl + Alt + Shift + K", keys(75, **chord)["items"][0]["label"])
        keys(13)
        self.assertEqual(overrides(), {"ui.down": "Ctrl+Alt+Shift+75"})
        self.assertEqual(keys(121, alt=True), title)
        request("reload")
        wait("title")
        self.assertEqual(keys(36, 40)["focused"], 0)
        self.assertEqual(keys(75, **chord)["focused"], 1)
        # Enter can itself be the candidate. Confirm it with a separate press.
        keys(121, alt=True)
        keys(13)
        keys(75, **chord)
        keys(13, 35, 13, 13, 13, 13)
        self.assertIsNone(overrides()["ui.activate"])
        self.assertEqual(keys(27)["items"][0]["value"], "Unbound")
        keys(27, 35, 13)
        self.assertEqual(overrides(), {})
        keys(121, alt=True)
        self.assertEqual(keys(36, 40)["focused"], 1)
        keys(36)

    def test_silent_queue(self):
        if request("status")["speech"] != "capture":
            self.skipTest("Use -CaptureOnly for the synthetic speech probe")
        cursor = request("speech")["next"]
        text = 'Quoted "text"\n日本語'
        request("say", text=text, queue=True)
        line, = request("speech", since=cursor)["lines"]
        self.assertEqual(line["text"], text)
        self.assertFalse(line["interrupt"])
        self.assertFalse(line["sent"])


if __name__ == "__main__":
    unittest.main()
