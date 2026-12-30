"""Exercise the reloadable Rep parser without executing any game actions."""
from pathlib import Path
import unittest

from client import request


HEADER = 'name "Macro"\ndescription ""\nmap 214\n'


def parse(source):
    return request("rep.parse", filename="test.rep", source=source)


def script(actions="", checks=""):
    return f"{HEADER}{checks}\nstart\n{actions}\nend"


class RepTests(unittest.TestCase):
    def valid(self, source):
        result = parse(source)
        self.assertEqual(result["errors"], [])
        return result["program"]

    def invalid(self, source):
        result = parse(source)
        self.assertIsNone(result["program"])
        self.assertTrue(result["errors"])
        return result["errors"]

    def test_examples(self):
        spec = Path("REP.md").read_text(encoding="utf-8")
        examples = [s.split("```", 1)[0] for s in spec.split("```rep\n")[1:]]
        self.assertEqual(self.valid(examples[0])["header"]["map"], 214)
        for fragment in examples[1:]:
            self.valid(script(fragment))

    def test_lexing(self):
        source = ('\ufeff# header\r\nMaP 00019\r\nDESCRIPTION ""\r\nname "Test"\r\n'
                  'START\r\n\tSpEaK --QUEUE "A # B\\n\\t\\r\\"\\\\" # comment\r\nEND')
        program = self.valid(source)
        self.assertEqual(program["header"], dict(map=19, description="", name="Test"))
        speak, = program["actions"]
        self.assertTrue(speak["queue"])
        self.assertEqual(speak["text"], 'A # B\n\t\r"\\')
        self.assertEqual((speak["line"], speak["column"]), (6, 2))
        self.assertEqual(source[speak["start"]:speak["end"]], source.splitlines()[5][1:].split(" # comment")[0])

    def test_branches(self):
        source = script('if exists Push0\n# note\n{\nif false {} else { exit }\n}\n'
                        'ELSE IF true { turn EAST } else\n{}\nspeak -Q "done"')
        branch, speak = self.valid(source)["actions"]
        first, second = branch["tests"]
        self.assertEqual(first["condition"]["target"]["name"], "Push0")
        self.assertEqual(first["body"][0]["otherwise"][0]["kind"], "exit")
        self.assertEqual(source[second["start"]:second["end"]], "ELSE IF true")
        self.assertEqual(second["body"][0]["direction"], "east")
        self.assertEqual(branch["otherwise"], [])
        self.assertTrue(speak["queue"])

    def test_precedence(self):
        source = script('assert (!switch0.flipped == !false || true && !!false)\n'
                        'if !(push0.coords == 14,7) { exit }')
        assertion, branch = self.valid(source)["actions"]
        expr = assertion["condition"]
        self.assertEqual(expr["kind"], "||")
        eq, logical = expr["terms"]
        self.assertEqual(eq["kind"], "==")
        self.assertEqual(eq["left"]["kind"], "!")
        self.assertEqual(eq["right"]["kind"], "!")
        self.assertEqual(logical["kind"], "&&")
        self.assertEqual(logical["terms"][1]["count"], 2)
        self.assertEqual(branch["tests"][0]["condition"]["operand"]["kind"], "==")
        error, = self.invalid(script("if !push0.coords == 14,7 {}"))
        self.assertIn("Boolean", error["message"])

    def test_arguments(self):
        noop, = self.valid(script("activate player"))["actions"]
        self.assertEqual((noop["kind"], noop["target"]["kind"]), ("activate", "player"))
        self.valid(script('assert (true) "message"'))
        self.invalid(script("assert(true)"))
        self.invalid(script('assert(true)"message"'))
        self.invalid(script('assert (true)"message"'))
        self.invalid(script('assert-on tiles[0,0]0,0'))
        checks = ('assert-has apple 3 "Bring apples"\nassert-on push0 0,0\n'
                  'assert (has-item shovel && walkable 12,7)\n'
                  'assert (player.coords == tiles[ 13 , 7 ].coords)\n'
                  'assert (-2147483648 != 2147483647)')
        actions = ('step north\nstep WeSt 0\nactivate\nactivate tiles[0,0]\nactivate key0\n'
                   'activate 19,11\nwait 0\nwait 60000\nmove 2,3')
        program = self.valid(script(actions, checks))
        self.assertEqual(program["preflight"][0]["amount"], 3)
        self.assertEqual(program["preflight"][2]["condition"]["terms"][0]["amount"], 1)
        nodes = program["actions"]
        self.assertEqual([n["amount"] for n in nodes[:2]], [1, 0])
        self.assertIsNone(nodes[2]["target"])
        self.assertEqual([n["target"]["kind"] for n in nodes[3:6]], ["tile", "entity", "coord"])

    def test_invalid_statements(self):
        for line in [
            "step west -1", "turn up", "wait -1", "wait 60001", "wait 2147483648",
            "assert (-2147483649 == 0)", "move 0,12", "activate -1,0", "move push0.coords",
            "assert has-item shovel", "assert (move 12,7)", "assert-has apple 0",
            "assert-has Apple", "assert (has-item unknownItem)", "assert (exists tiles)",
            "assert (exists tiles[20,0])", "if player.coords == 3 {}", "if push0.Coords.x == 1 {}",
            "if player.coords.x.y {}", "if false == true == false {}", "if true && 3 {}",
            "if player {}", "if true { exit exit }", "if true exit", "exit;", "start",
            'speak"hi"', 'speak -q --queue "hi"', 'speak "a\\b"', 'speak "open',
            'fatal "  "', 'assert (false) "\\t"', "step east-1", "wait ١",
        ]:
            with self.subTest(line=line):
                self.invalid(script(line))

    def test_preflight_safety(self):
        checks = ('assert (true)\nassert-has apple\nassert-on player 1,2\n'
                  'speak "check"\nwait 5\nexit\nfatal "stop"')
        program = self.valid(script(checks=f"if true {{\n{checks}\n}}"))
        test, = program["preflight"][0]["tests"]
        self.assertTrue(test["safe"])
        self.assertTrue(all(node["safe"] for node in test["body"]))
        for line in ("move 1,2", "step west 0", "turn east", "activate", "activate player"):
            with self.subTest(line=line):
                node, = self.valid(script(line))["actions"]
                self.assertFalse(node["safe"])
                error, = self.invalid(script(checks=f"if false {{ if true {{ {line} }} }}"))
                self.assertIn("after start", error["message"])

    def test_phases(self):
        self.valid(script())
        for source in [script() + "\nexit", HEADER + "end", HEADER + "start",
                       script().replace('name "Macro"', 'name " "'), "map 1\nstart\nend"]:
            self.invalid(source)
        duplicate, = self.invalid("map 2\n" + script())
        self.assertIn("line 1", duplicate["message"])
        self.assertEqual(duplicate["line"], 4)

    def test_recovery(self):
        condition, wait = self.invalid(script("if true == {\nwait -1\n}"))
        self.assertEqual((condition["line"], wait["line"]), (6, 7))
        for line in ["assert (", "if exists tiles[", "assert (true", "activate tiles[1,2"]:
            error, = self.invalid(script(line))
            self.assertIn("at line 6", error["message"])
        source = HEADER + 'start\nmove 12,\nwait 60001\n\tspeak "😀\\z"\nif true {\nend'
        errors = self.invalid(source)
        self.assertEqual([(e["line"], e["column"]) for e in errors], [(5, 9), (6, 6), (7, 11), (9, 1)])
        self.assertEqual(errors[2]["excerpt"], '\tspeak "😀\\z"')
        self.assertIn("line 8", errors[-1]["message"])
        for e in errors:
            self.assertEqual(e["filename"], "test.rep")
            self.assertIn(e["token"], e["message"])


if __name__ == "__main__":
    unittest.main()
