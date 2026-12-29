"""Run on an English solo Matt turn against Water Slimes. Consumes one Defend turn."""
from time import monotonic, sleep
import unittest

from client import request, wait


class CombatEventsTest(unittest.TestCase):
    def test_defend(self):
        self.assertEqual(request("status")["speech"], "capture")
        errors = request("state")["errors"]
        for _ in range(2):
            request("reload")
            self.assertEqual(wait("combat.bottom")["actor"], "Matt")
            self.assertTrue(request("events")["connected"])
        for action in ("first", "right", "right", "right", "activate", "first"):
            request("input", action="combat." + action)
        view = request("gui")
        self.assertTrue(view["items"][view["focused"]]["label"].startswith("Defend,"))
        cursor = request("events")["next"]
        speech = request("speech")["next"]
        request("input", action="combat.activate")
        # Defend commits immediately. Its announcement must already be in the
        # history, even though its effect and the foes' turns are still pending.
        committed = request("speech", since=speech)["lines"][0]
        self.assertEqual(committed["text"], "Matt uses Defend")
        self.assertTrue(committed["interrupt"])
        deadline = monotonic() + 30
        while monotonic() < deadline:
            view = request("gui")
            if view["screen"] == "combat.bottom":
                break
            if view["screen"] == "dialogue":
                request("input", action="dialogue.advance")
            sleep(.08)
        else:
            self.fail("Turn did not finish")
        result = request("events", since=cursor)
        self.assertEqual(result["failures"], 0)
        self.assertEqual(result["dropped"], 0)
        events = result["events"]
        self.assertEqual([e["move"] for e in events if e["kind"] == "select"], ["Defend"])
        hits = [e["unit"] for e in events if e["kind"] == "hit"]
        self.assertIn("Player1#1", hits)
        self.assertCountEqual(hits, [e["unit"] for e in events if e["kind"] == "hitResolved"])
        lines = request("speech", since=speech)["lines"]
        self.assertEqual(sum("Matt uses Defend" in line["text"] for line in lines), 1)
        starts = [i for i, line in enumerate(lines)
                  if line["text"].endswith((" attacks", " acts")) or " uses Bubble" in line["text"]]
        results = [i for i, line in enumerate(lines)
                   if line["text"].startswith("Matt ") and
                   ("damage" in line["text"] or "miss" in line["text"].lower())]
        for i in starts + results:
            self.assertFalse(lines[i]["interrupt"])
            self.assertFalse(lines[i]["text"].endswith("."))
            if "damage" in lines[i]["text"]:
                self.assertNotIn("miss", lines[i]["text"].lower())
        self.assertTrue(starts, lines)
        self.assertEqual(len(starts), len(results), lines)
        for start, result in zip(starts, results):
            self.assertLess(start, result)
            self.assertLess(lines[start]["ms"], lines[result]["ms"])
        self.assertFalse(any("null attacks" in line["text"] for line in lines))
        self.assertTrue(lines[-1]["text"].startswith("Matt "))
        turn = request("gui")
        self.assertEqual(request("key", code=76)["leaked"], [])
        log = wait("combat.log")
        entries = [item["label"] for item in log["items"]]
        self.assertEqual(log["focused"], len(entries) - 1)
        self.assertNotIn("ui.activate", log["actions"])
        self.assertIn("Matt uses Defend", entries)
        self.assertEqual(entries[-1], lines[results[-1]]["text"])
        request("input", action="ui.first")
        self.assertEqual(request("gui")["focused"], 0)
        request("input", action="ui.back")
        self.assertEqual(request("gui"), turn)
        request("reload")
        wait("combat.bottom")
        request("input", action="combat.log")
        self.assertEqual(request("gui"), log)
        request("input", action="ui.back")
        self.assertEqual(request("state")["errors"], errors)


if __name__ == "__main__":
    unittest.main()
