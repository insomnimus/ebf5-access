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
