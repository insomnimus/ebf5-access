"""Exercise an English solo Matt turn with two foes. Never fire a move."""
import unittest

from client import request, wait


class CombatTest(unittest.TestCase):
    def action(self, name):
        request("input", action="combat." + name)
        return request("gui")

    def focused(self, view):
        return view["items"][view["focused"]]

    def key(self, code, **kwargs):
        self.assertEqual(request("key", code=code, **kwargs)["leaked"], [])
        return request("gui")

    def test_combat(self):
        initial = wait("combat.bottom")
        self.assertEqual(initial["actor"], "Matt")
        self.assertEqual([row["id"] for row in initial["items"]],
                         ["recent", "attack", "skill", "tactics", "summon", "equip", "item"])
        self.assertEqual([row["label"] for row in initial["items"][2:4]], ["Skill", "Tactics"])
        errors = request("state")["errors"]
        self.action("first")
        middle = self.key(38)
        self.assertEqual(middle["screen"], "combat.middle")
        self.assertEqual(len(middle["items"]), 3)
        self.assertRegex(self.focused(self.action("first"))["label"], r"^Matt \d+/\d+,")
        start = request("speech", since=0)["next"]
        for modifiers in ({}, {"shift": True}, {"alt": True}, {"alt": True, "shift": True}):
            self.key(53, **modifiers)  # Empty fifth slot must stay silent.
            view = self.key(49, **modifiers)
            self.assertEqual(self.focused(view)["id"], "player.1")
        lines = request("speech", since=start)["lines"]
        self.assertEqual(len(lines), 4)
        self.assertTrue(all(line["interrupt"] for line in lines))
        name, hp = middle["items"][1]["label"].split(", ", 1)[0].rsplit(" ", 1)
        self.assertEqual(lines[0]["text"], f"{name} {hp} HP")
        self.assertRegex(lines[1]["text"], r"^Matt \d+/\d+ HP, LIMIT \d+%$")
        for line, unit in zip(lines[2:], (name, "Matt")):
            self.assertTrue(line["text"].startswith(unit + " "))
            self.assertNotIn(": ", line["text"])
        start = request("speech", since=0)["next"]
        for action in ("up", "up", "down", "down"):
            request("input", action="buffer." + action)
        lines = request("speech", since=start)["lines"]
        self.assertEqual([line["text"].split()[0] for line in lines[:3]], ["HP", "LIMIT", "HP"])
        if lines[3]["text"].startswith("Wet "):
            self.assertRegex(lines[3]["text"], r"^Wet \d+: .+")
        start = request("speech", since=0)["next"]
        enemy = self.focused(self.action("right"))["label"]
        self.assertIn("1 of 2", enemy)
        request("input", action="buffer.up")
        request("input", action="buffer.next")
        request("input", action="buffer.down")
        lines = request("speech", since=start)["lines"]
        self.assertTrue(all(line["interrupt"] for line in lines))
        self.assertEqual(lines[0]["text"], enemy)
        self.assertTrue(lines[1]["text"].startswith("HP "))
        self.assertEqual(lines[2]["text"], "Stats")
        if enemy.startswith("Unknown Enemy"):
            self.assertRegex(enemy, r"^Unknown Enemy #\d+ ")
            self.assertEqual(lines[3]["text"], "Unavailable")
        else:
            self.assertTrue(lines[3]["text"].startswith("Level "))
        self.assertIn("2 of 2", self.focused(self.action("last"))["label"])
        self.action("first")
        start = request("speech", since=0)["next"]
        top = self.action("up")["items"]
        self.assertEqual([row["id"] for row in top], ["turn", "wave", "weather", "sp"])
        self.assertEqual(top[0]["label"], "Matt's turn")
        self.assertEqual(self.focused(self.action("right"))["label"], "WAVE: " + initial["wave"])
        lines = request("speech", since=start)["lines"]
        self.assertEqual([line["text"] for line in lines], [row["label"] for row in top[:2]])
        self.assertEqual(self.focused(self.action("last"))["id"], "sp")
        self.action("first")
        self.action("down")
        self.action("down")
        self.assertEqual(self.focused(self.action("right"))["id"], "attack")
        start = request("speech", since=0)["next"]
        for shift in (False, True):
            self.assertEqual(self.focused(self.key(87, shift=shift))["id"], "attack")
        lines = request("speech", since=start)["lines"]
        self.assertEqual([line["text"] for line in lines], [row["label"] for row in top[1:3]])
        self.assertTrue(all(line["interrupt"] for line in lines))
        options = self.key(27)
        self.assertEqual(options["screen"], "combat.options")
        self.assertEqual([row["id"] for row in options["items"]], ["quality", "fullscreen", "music", "sound"])
        quality = self.focused(options)["value"]
        self.assertEqual(self.focused(self.key(13))["label"], quality)
        self.key(35 if quality != "High" else 36)
        self.assertEqual(self.focused(self.key(27))["value"], quality)
        self.assertEqual(self.focused(self.key(40))["id"], "fullscreen")
        self.assertIn("ui.fineRight", self.key(35)["actions"])
        self.assertEqual(self.focused(self.key(27))["id"], "attack")
        targets = self.action("activate")
        self.assertEqual(targets["screen"], "combat.target")
        self.assertEqual(len(targets["items"]), 2)
        self.assertEqual(targets["items"][0]["label"], enemy)
        self.assertNotIn("combat.up", targets["actions"])
        self.assertEqual(self.key(38)["focused"], 0)
        self.assertEqual(self.key(39)["focused"], 1)
        self.assertEqual(self.key(36)["focused"], 0)
        self.assertEqual(self.key(35)["focused"], 1)
        self.assertEqual(self.focused(self.key(27))["id"], "attack")

        self.key(70, ctrl=True)
        for letter in "TACT":
            self.key(ord(letter))
        self.assertEqual(self.focused(self.key(13))["id"], "tactics")
        moves = self.action("activate")
        self.assertEqual(moves["screen"], "combat.picker.tactics")
        self.assertEqual(self.action("up")["focused"], 0)
        scan = self.action("down")
        self.assertTrue(self.focused(scan)["label"].startswith("Scan Foes,"))
        for _ in range(2):
            # Only activate a verified picker entry. Never activate in targeting.
            self.assertEqual(request("gui"), scan)
            targets = self.action("activate")
            self.assertEqual(targets["screen"], "combat.target")
            self.assertEqual([row["id"] for row in targets["items"]], ["group.1.foe.0", "group.1.foe.1"])
            self.assertEqual(self.action("right")["focused"], 1)
            self.assertTrue(self.focused(request("gui"))["label"].startswith("Target All Foes, "))
            self.assertEqual(self.action("back"), scan)
        self.assertEqual(self.focused(self.action("back"))["id"], "tactics")
        self.assertEqual(self.focused(self.action("first"))["id"], "recent")
        self.assertEqual(request("gui")["wave"], initial["wave"])
        self.assertEqual(request("state")["errors"], errors)


if __name__ == "__main__":
    unittest.main()
