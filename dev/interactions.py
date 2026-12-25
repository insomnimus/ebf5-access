"""Run after dialogue.py at the starting position in Matt's house."""
import unittest
from time import monotonic, sleep

from client import request, wait


class InteractionTest(unittest.TestCase):
    def test_console(self):
        self.assertIn("overworld.stop", wait("overworld")["actions"])
        initial = request("state")
        self.assertEqual(initial["map"], 152)
        self.assertEqual((initial["player"]["x"], initial["player"]["y"]), (8, 6))

        def press(code, **mods):
            start = request("speech")["next"]
            self.assertEqual(request("key", code=code, **mods)["leaked"], [])
            lines = request("speech", since=start)["lines"]
            self.assertTrue(all(line["interrupt"] for line in lines))
            return [line["text"] for line in lines]

        self.assertEqual(press(71), [])
        self.assertEqual(request("state")["player"], initial["player"])
        self.assertEqual(press(32), [])
        for item in initial["scanner"]["items"]:
            request("input", action="scanner.next")
            if item["name"] == "Unrevealed chest":
                self.assertEqual(press(32, ctrl=True), ["Can't interact with Unrevealed chest"])
            if item["name"] == "Game console":
                break
        else:
            self.fail("Missing game console")

        request("input", action="cursor.toScanner")
        expected = "Interacting with Game console"
        self.assertEqual(press(32, ctrl=True), [expected])
        moving = request("state")["player"]
        self.assertTrue(moving["busy"])
        self.assertEqual(press(71), [])
        deadline = monotonic() + 3
        while request("state")["player"]["busy"]:
            self.assertLess(monotonic(), deadline)
            sleep(0.02)
        stopped = request("state")["player"]
        self.assertEqual((stopped["x"], stopped["y"]), (moving["x"], moving["y"]))
        self.assertIsNone(request("state")["dialogue"])

        # The console should keep its name even when scanning only loot.
        request("input", action="scanner.nextCategory")
        self.assertEqual(press(13, ctrl=True), [expected])
        wait("dialogue")
        request("input", action="dialogue.advance")
        wait("overworld")
        lines = press(32)
        self.assertEqual(lines[0], expected)
        self.assertEqual(lines.count(expected), 1)
        wait("dialogue")
        request("input", action="dialogue.advance")
        wait("overworld")
        self.assertEqual(request("state")["errors"], initial["errors"])


if __name__ == "__main__":
    unittest.main()
