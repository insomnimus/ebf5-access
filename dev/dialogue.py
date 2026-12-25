"""Exercise the opening story from the dev title screen with default bindings."""
import unittest

from client import request, wait


class DialogueTest(unittest.TestCase):
    def test_opening(self):
        wait("title")
        errors = request("state")["errors"]
        request("input", action="ui.first")
        cursor = request("speech")["next"]

        def key(code):
            self.assertEqual(request("key", code=code)["leaked"], [])

        def announcement(page=1):
            nonlocal cursor
            view = wait("dialogue")
            state = request("state")
            self.assertEqual(state["map"], 152)
            self.assertEqual(state["dialogue"]["page"], page)
            self.assertEqual(state["dialogue"]["more"], page < 11)
            speech = request("speech", since=cursor)
            cursor = speech["next"]
            line, = speech["lines"]
            self.assertTrue(line["interrupt"])
            self.assertEqual(line["text"], view["items"][0]["label"])
            self.assertNotIn("□", line["text"])
            return line["text"]

        request("input", action="ui.activate")
        first = announcement()
        self.assertEqual(request("state")["cues"]["dialogueBegin"], 1)
        self.assertGreater(len(first), 30)
        self.assertRegex(first, r"^.{1,16}(?:: |\. |。)")
        key(32)
        key(82)
        self.assertEqual(announcement(), first)
        request("reload")
        self.assertEqual(announcement(), first)
        request("input", action="dialogue.repeat")
        self.assertEqual(announcement(), first)

        previous = first
        for page in range(2, 12):
            key(13)
            current = announcement(page)
            self.assertNotEqual(current, previous)
            previous = current
        request("input", action="dialogue.advance")
        self.assertIsNone(request("state")["dialogue"])
        cues = request("state")["cues"]
        self.assertEqual(cues["dialogueBegin"], 0)  # Reload and page turns stay silent.
        self.assertEqual(cues["dialogueEnd"], 1)
        self.assertNotIn("dialogue.advance", request("gui")["actions"])
        line, = request("speech", since=cursor)["lines"]
        self.assertEqual(line["text"], "Matt's House")
        self.assertEqual(request("state")["errors"], errors)


if __name__ == "__main__":
    unittest.main()
