"""Run against a fresh development session, before selecting a language."""
from pathlib import Path
import unittest

from client import request, wait


class DevHostTest(unittest.TestCase):
    def test_navigation_and_reload(self):
        wait("language")
        cursor = request("speech")["next"]
        request("key", code=40)
        view = request("gui")
        self.assertEqual(view["items"][view["focused"]]["label"], "English")
        self.assertEqual(request("speech", since=cursor)["lines"][0]["text"], "English, 1 of 12")
        request("input", action="ui.activate")
        title = wait("title")
        self.assertIn("OPTIONS", [item["label"] for item in title["items"]])
        for _ in range(3):
            view = request("input", action="ui.next")
        self.assertEqual(view["items"][view["focused"]]["label"], "OPTIONS")
        request("key", code=13)
        wait("options")
        self.assertTrue(any(row["type"] == "MainMenu" for row in request("tree", path=".", depth=1)))
        image = Path(request("screenshot")["path"]).read_bytes()
        self.assertEqual(image[:8], b"\x89PNG\r\n\x1a\n")

        before = request("status")
        state = request("state")
        cursor = request("speech")["next"]
        for i in range(1, 4):
            self.assertEqual(request("reload")["generation"], before["generation"] + i)
        self.assertEqual(request("state")["rootName"], state["rootName"])
        self.assertGreaterEqual(request("status")["uptime"], before["uptime"])
        wait("options")
        request("key", code=40)
        page = request("speech", since=cursor)
        self.assertEqual(page["next"], cursor + 1)
        self.assertEqual(len(page["lines"]), 1)
        self.assertEqual(page["lines"][0]["text"], "BACK, 1 of 1")
        self.assertTrue(page["lines"][0]["interrupt"])
        self.assertEqual(request("speech", since=page["next"])["lines"], [])
        self.assertRaises(RuntimeError, request, "input", action="unknown")
        request("input", action="ui.back")
        wait("title")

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
