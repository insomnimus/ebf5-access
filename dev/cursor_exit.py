"""Run in English at (0, 1) outside Matt's House with the cursor on the player."""
import unittest
from time import monotonic, sleep

from client import request, wait


class CursorExitTest(unittest.TestCase):
    def test_enter_from_exit_tile(self):
        wait("overworld")
        initial = request("state")
        self.assertEqual(initial["map"], 22)
        cursor = initial["cursor"]
        self.assertTrue(cursor["onPlayer"])
        self.assertEqual((cursor["x"], cursor["y"]), (0, 1))

        start = request("speech")["next"]
        self.assertEqual(request("key", code=13, ctrl=True)["leaked"], [])
        deadline = monotonic() + 8
        while request("state")["map"] == initial["map"]:
            self.assertLess(monotonic(), deadline, "Ctrl+Enter stayed on the exit tile")
            sleep(0.05)
        wait("overworld")
        final = request("state")
        self.assertEqual(final["scanner"]["mapName"], "Jerry's House")
        self.assertEqual(final["errors"], initial["errors"])
        lines = request("speech", since=start)["lines"]
        self.assertEqual([line["interrupt"] for line in lines
                          if line["text"] == "Interacting with Jerry's House 1"], [True])


if __name__ == "__main__":
    unittest.main()
