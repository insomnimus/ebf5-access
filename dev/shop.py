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

    def select(self, row_id):
        view = request("input", action="ui.first")
        for row in view["items"]:
            if row["id"] == row_id:
                self.assertEqual(view["items"][view["focused"]]["id"], row_id)
                return
            view = request("input", action="ui.next")
        self.fail(f"Missing shop row {row_id}")

    def test_shop(self):
        wait("overworld")
        initial = request("state")
        self.assertEqual(initial["map"], 153)
        self.assertEqual(initial["player"]["facingObject"], "shop0")
        cursor = request("speech")["next"]
        request("input", action="overworld.interact")
        main = self.check_panel()["items"]
        self.assertEqual([row["id"] for row in main], ["name", "funds", "buy", "sell", "exit"])
        lines = request("speech", since=cursor)["lines"]
        self.assertEqual(sum(line["text"].startswith(main[0]["label"]) for line in lines), 1)
        self.assertEqual(request("key", code=40)["leaked"], [])
        self.assertEqual(self.check_panel()["focused"], 1)
        shop = next(row["path"] for row in request("tree", path=".", depth=2)
                    if row["name"] == "shopMenu")

        for button in ("buy", "sell"):
            self.select(button)
            request("input", action="ui.activate")
            suffix = "." + button
            rows = self.check_panel(suffix)["items"]
            icons = [row for row in request("tree", path=shop, depth=1) if row["type"] == "Icon"]
            self.assertEqual(len(icons), sum(row["role"] == "choice" for row in rows))
            if icons:
                disabled = next((row for row in rows if row.get("disabled")), None)
                if disabled:
                    self.select(disabled["id"])
                    request("input", action="ui.activate")
                    self.check_panel(suffix)
                selected = next(i for i, row in reversed(list(enumerate(rows))) if not row.get("disabled"))
                self.select(rows[selected]["id"])
                request("input", action="ui.activate")
                confirm = self.check_panel(suffix + ".confirm")
                ids = ["name", "owned", "quantity"] + (["max"] if button == "sell" else [])
                self.assertEqual([row["id"] for row in confirm["items"]],
                                 ids + ["total", "funds", "confirm", "cancel"])
                self.select("quantity")
                for code, fine in [(39, True), (39, False), (37, False)]:
                    request("key", code=code, shift=fine)
                    view = self.check_panel(suffix + ".confirm")
                    self.assertEqual(view["focused"], 2)
                    values = {row["id"]: row["value"] for row in view["items"]}
                    fields = {row["name"]: row["text"] for row in request("tree", path=shop, depth=1)
                              if "text" in row}
                    self.assertEqual(fields["tq"], "x" + values["quantity"])
                    self.assertIn(fields["tm"], values["total"])
                if button == "sell":
                    self.select("max")
                    view = request("input", action="ui.activate")
                    self.assertEqual(view["items"][2]["value"], view["items"][1]["value"])
                    self.select("cancel")
                    request("input", action="ui.activate")
                else:
                    request("key", code=27)
                self.assertEqual(self.check_panel(suffix)["focused"], selected)
            request("key", code=27)
            view = self.check_panel()
            self.assertEqual(view["items"][view["focused"]]["id"], button)
            self.assertEqual(view["items"][1], main[1])
        request("key", code=27)
        wait("overworld")
        final = request("state")
        self.assertTrue(final["nativeUI"]["allowsMovement"])
        self.assertEqual(initial["player"], final["player"])
        self.assertEqual(initial["errors"], final["errors"])


if __name__ == "__main__":
    unittest.main()
