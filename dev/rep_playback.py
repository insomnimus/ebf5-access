"""Exercise Rep playback on an idle English overworld with default bindings.

The general cases never leave the player's tile. The map 177 case walks a
round trip on clear floor. No test opens a chest, pushes a block or saves.
"""
import time
import unittest

from client import request


def action(name):
    request("input", action=name)


def status():
    return request("rep.status")


def until(*states):
    deadline = time.monotonic() + 5
    while time.monotonic() < deadline:
        result = status()
        if result["state"] in states:
            return result
        if result["state"] not in ("running", "busy"):
            raise AssertionError(result)
        time.sleep(.015)
    raise AssertionError(status())


class Playback(unittest.TestCase):
    def setUp(self):
        self.world = request("state")
        self.assertEqual(self.world["nativeUI"]["screen"], "overworld")
        self.assertFalse(self.world["player"]["busy"])
        self.assertNotIn(status()["state"], ("paused", "running", "busy"))
        self.cursor = request("speech")["next"]

    def tearDown(self):
        if status()["state"] in ("paused", "running", "busy"):
            action("rep.cancel")
        self.assertEqual(request("state")["errors"], self.world["errors"])

    def load(self, body, checks="", level="quiet", offset=0):
        source = (f'name "Test"\ndescription ""\nmap {self.world["map"] + offset}\n'
                  f'{checks}\nstart\n{body}\nend')
        options = {} if level is None else {"verbosity": level}
        return request("rep.load", source=source, filename="test.rep", **options)

    def lines(self):
        return [(s["text"], s["interrupt"]) for s in request("speech", since=self.cursor)["lines"]]

    def test_requirements(self):
        self.load('fatal "body"', 'wait 5\nspeak -q "check"', "actions")
        action("rep.check")
        until("ready")
        action("rep.run")
        until("failed")
        preflight = [("Test", True), ("check", False)]
        self.assertEqual(self.lines(), preflight + [("Ready", False)] + preflight + [("body", True)])
        self.load('fatal "body"', "if true { exit }")
        action("rep.check")
        until("exited")

    def test_verbosity(self):
        body = 'wait 0\nspeak "Hello" # greeting\nspeak -q "Queued"\nactivate player'
        messages = [("Hello", True), ("Queued", False)]
        for level, expected in (
            ("quiet", []),
            ("default", messages),
            ("actions", messages + [("Activate player", False)]),
            ("verbose", [(line, False) for line in body.splitlines()]),
        ):
            with self.subTest(level=level):
                self.cursor = request("speech")["next"]
                loaded = self.load(body, level=None if level == "default" else level)
                self.assertEqual(loaded["verbosity"], level)
                action("rep.run")
                until("completed")
                self.assertEqual(self.lines(), [("Test", True)] + expected + [("Macro completed", False)])

    def test_validation(self):
        self.assertEqual(self.load("if false { wait -1 }\nassert-has NoSuchItem")["state"], "invalid")
        self.assertEqual(len(status()["errors"]), 2)
        action("rep.error")
        action("rep.error")
        self.assertEqual([x[0] for x in self.lines()[-2:]], [e["message"] for e in status()["errors"]])
        self.load("", 'fatal "preflight"', offset=1)
        action("rep.run")
        self.assertEqual(until("failed")["errors"][0]["line"], 3)
        self.assertNotIn(("preflight", True), self.lines())

    def test_keyboard_step(self):
        branch = "if false { exit } else if true { activate player } else { exit }"
        self.load(branch + "\nwait 0", "assert (true)", "verbose")
        request("key", code=117, ctrl=True)
        for text in ("assert (true)", "if false", "else if true", "activate player", "wait 0"):
            self.assertEqual(until("paused")["next"]["excerpt"], text)
            request("key", code=118, ctrl=True)
        until("completed")
        lines = self.lines()
        self.assertEqual(len(lines), 5)
        self.assertTrue(all(not interrupt for _, interrupt in lines[1:]))
        self.assertEqual([text for text, _ in lines[1:-1]], ["assert (true)", branch, "wait 0"])

    def test_predicates(self):
        p = self.world["player"]
        cell = f'{p["x"]},{p["y"]}'
        self.load(f'''assert-on player {cell}
assert (player.coords == tiles[ {cell} ].coords && walkable {cell})
assert (player.coords.x == {p["x"]} && player.coords.y == {p["y"]})
assert (!exists NoSuchEntity || NoSuchEntity.coords == 0,0)
assert (!(false && NoSuchEntity.flipped) && "A" != "a" && !!true)
step west 0
speak "silent"
activate player''')
        action("rep.run")
        until("completed")
        self.assertEqual(self.lines(), [("Test", True), ("Macro completed", False)])
        self.assertEqual(request("state")["player"], p)

    def test_failure(self):
        self.load('assert-has apple 2147483647 "bring more"\nexit', level="actions")
        action("rep.run")
        error, = until("failed")["errors"]
        self.assertIn("2147483647", error["reason"])
        self.assertEqual(self.lines(), [("Test", True), ("bring more", True)])
        self.load('assert (NoSuchEntity.coords != 0,0) "do not speak"')
        action("rep.run")
        error, = until("failed")["errors"]
        self.assertEqual(error["excerpt"], "NoSuchEntity.coords")
        self.assertNotIn("do not speak", self.lines()[-1][0])

    def test_busy_pause_cancel(self):
        self.load('wait 250\nwait 60000\nfatal "late"', level="actions")
        action("rep.run")
        until("busy")
        action("rep.pause")
        action("rep.advance")
        self.assertEqual(until("paused")["next"]["excerpt"], "wait 60000")
        action("rep.resume")
        until("busy")
        with self.assertRaises(RuntimeError):
            self.load("")
        request("key", code=71)
        until("cancelled")
        self.assertEqual(self.lines(), [("Test", True), ("Macro cancelled", True)])

    def test_activation_errors(self):
        self.load('activate NoSuchEntity\nfatal "late"')
        action("rep.run")
        error, = until("failed")["errors"]
        self.assertEqual(error["command"], "activate NoSuchEntity")
        self.assertEqual(request("state")["player"], self.world["player"])

    def test_walk(self):
        p = self.world["player"]
        if (self.world["map"], p["x"], p["y"]) != (177, 13, 4):
            self.skipTest("Requires map 177 at 13,4")
        face = dict(right="east", left="west", up="north", down="south")[p["facing"]]
        self.load(f"""step south 2
assert-on player 13,6
move 13,4
turn {face}""", """assert-on push0 12,4
assert (tiles[12,4].id == 8 && !walkable 12,4 && walkable 13,6)
assert (tiles[13,5].id == 0 && tiles[13,6].id == 0)""")
        action("rep.debug")
        for _ in range(4):
            action("rep.advance")
        self.assertEqual(until("busy")["pending"], "step")
        action("rep.advance")
        self.assertEqual(until("paused")["next"]["kind"], "assert-on")
        action("rep.resume")
        until("completed")
        self.assertEqual(request("state")["player"], p)


if __name__ == "__main__":
    unittest.main()
