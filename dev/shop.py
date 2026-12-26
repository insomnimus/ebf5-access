"""Run facing the Material Shop on map 153. Never confirm a transaction."""
import unittest

from client import request, wait


class ShopTest(unittest.TestCase):
    def check_panel(self, suffix=""):
        screen = "overworld.shop" + suffix
        view = wait(screen)
        native = request("state")["nativeUI"]
        self.assertEqual(native["screen"], screen)
        self.assertFalse(native["allowsMovement"])
        self.assertNotIn("overworld.north", view["actions"])
        self.assertIn("ui.back", view["actions"])
        return view

    def test_shop(self):
        wait("overworld")
        initial = request("state")
        self.assertEqual(initial["map"], 153)
        self.assertEqual(initial["player"]["facingObject"], "shop0")
        cursor = request("speech")["next"]
        request("input", action="overworld.interact")
        label = self.check_panel()["items"][0]["label"]
        lines = request("speech", since=cursor)["lines"]
        self.assertEqual([line["text"] for line in lines].count(label), 1)
        self.assertEqual(request("key", code=40)["leaked"], [])
        self.check_panel()
        shop = next(row["path"] for row in request("tree", path=".", depth=2)
                    if row["name"] == "shopMenu")

        def children():
            return request("tree", path=shop, depth=1)

        for button, suffix in (("b3", ".buy"), ("b4", ".sell")):
            request("click", path=next(row["path"] for row in children() if row["name"] == button))
            self.check_panel(suffix)
            icons = [row for row in children() if row["type"] == "Icon"]
            if icons:
                request("click", path=icons[0]["path"])
                self.check_panel(suffix + ".confirm")
                request("key", code=27)
                self.check_panel(suffix)
            request("key", code=27)
            self.check_panel()
        request("key", code=27)
        wait("overworld")
        final = request("state")
        self.assertTrue(final["nativeUI"]["allowsMovement"])
        self.assertEqual(initial["player"], final["player"])
        self.assertEqual(initial["errors"], final["errors"])


if __name__ == "__main__":
    unittest.main()
