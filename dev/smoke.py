"""Run against a fresh development session, before selecting a language."""
from pathlib import Path
import json
import os
import unittest

from client import request, wait


class DevHostTest(unittest.TestCase):
    def test_navigation_and_reload(self):
        language = wait("language")
        self.assertEqual(language["focused"], 0)
        self.assertEqual([line["text"] for line in request("speech")["lines"]], ["English button 1 of 12"])
        cursor = request("speech")["next"]
        self.assertEqual(request("key", code=87)["leaked"], [])  # Unbound W
        self.assertEqual(request("gui"), language)
        for key, index in [(38, 0), (39, 0), (40, 1), (38, 0), (37, 0), (35, 11), (40, 11), (36, 0), (36, 0)]:
            self.assertEqual(request("key", code=key)["leaked"], [])
            self.assertEqual(request("gui")["focused"], index)
        self.assertEqual([line["text"] for line in request("speech", since=cursor)["lines"]],
                         [f"{language['items'][i]['label']} button {i+1} of 12" for i in [1, 0, 11, 0]])
        request("key", code=13)
        wait("intro")
        request("input", action="ui.activate")
        title = wait("title")
        self.assertEqual(title["focused"], 0)
        self.assertEqual(request("speech")["lines"][-1]["text"], f"NEW GAME button 1 of {len(title['items'])}")
        for _ in range(3):
            view = request("input", action="ui.next")
        self.assertEqual(view["items"][view["focused"]]["label"], "OPTIONS")
        request("key", code=13)
        options = wait("options")
        self.assertEqual(options["focused"], 0)
        self.assertIn("Anti-aliasing", options["items"][0]["label"])
        self.assertTrue(any(row["type"] == "MainMenu" for row in request("tree", path=".", depth=1)))
        image = Path(request("screenshot")["path"]).read_bytes()
        self.assertEqual(image[:8], b"\x89PNG\r\n\x1a\n")

        before = request("status")
        state = request("state")
        for i in range(1, 4):
            self.assertEqual(request("reload")["generation"], before["generation"] + i)
            wait("options")
        self.assertEqual(request("state")["rootName"], state["rootName"])
        self.assertGreaterEqual(request("status")["uptime"], before["uptime"])
        cursor = request("speech")["next"]
        request("key", code=40)
        page = request("speech", since=cursor)
        self.assertEqual(page["next"], cursor + 1)
        self.assertEqual(len(page["lines"]), 1)
        item = options["items"][1]
        self.assertEqual(page["lines"][0]["text"],
                         f"{item['label']} checkbox {item['value']}, 2 of {len(options['items'])}")
        self.assertTrue(page["lines"][0]["interrupt"])
        self.assertEqual(request("speech", since=page["next"])["lines"], [])
        self.assertRaises(RuntimeError, request, "input", action="unknown")
        self.check_options()
        self.check_languages()
        request("key", code=35)
        request("key", code=13)
        self.assertEqual(wait("title")["focused"], 3)
        for position, screen in [(1, "continue"), (2, "custom"), (4, "medals"), (5, "credits")]:
            request("input", action="ui.first")
            for _ in range(position):
                request("input", action="ui.down")
            request("key", code=13)
            self.assertEqual(wait(screen)["focused"], 0)
            request("key", code=40)
            self.assertEqual(request("gui")["focused"], 1)
            request("key", code=27)
            self.assertEqual(wait("title")["focused"], position)
        self.assertEqual(request("state")["errors"], state["errors"])
        self.check_bindings()

    def check_bindings(self):
        config = Path(os.environ["APPDATA"], "org.ebf5access.dev", "Local Store", "ebf5-access.json")
        if config.exists() and json.loads(config.read_text(encoding="utf-8")).get("bindings"):
            self.fail("Binding tests require a dev profile with default bindings")

        def keys(*codes, **modifiers):
            for code in codes:
                request("key", code=code, **modifiers)
            return request("gui")

        def overrides():
            return json.loads(config.read_text(encoding="utf-8"))["bindings"]

        title = wait("title")
        self.assertEqual(keys(121), title)
        root = keys(121, alt=True)
        self.assertEqual(keys(121), root)
        self.assertEqual([it["label"] for it in root["items"]], ["Key Bindings", "About"])
        about = keys(40, 13, 40)
        self.assertEqual(about["items"][1]["role"], "text")
        self.assertRegex(about["items"][1]["label"], r"^Version: \d+\.\d+\.\d+$")
        self.assertEqual(keys(13, 27), dict(root, focused=1))
        modes = keys(36, 13)
        self.assertEqual([it["id"] for it in modes["items"]],
                         ["global", "menus", "dialogues", "combat", "overworld", "inventory", "reset"])
        self.assertEqual(keys(13)["items"][0]["role"], "text")
        nav = keys(27, 40, 13, 40, 40, 13)
        self.assertEqual([it["value"] for it in nav["items"]], ["Arrow down", "Arrow up", "Home", "End"])
        cursor = request("speech")["next"]
        self.assertEqual(keys(13, 16, 17, 18)["screen"], "mod.capture")
        line, = request("speech", since=cursor)["lines"]
        self.assertEqual(line["text"], "Press a key or key combination for Next item")
        self.assertTrue(line["interrupt"])
        self.assertIn("will unbind Previous item", keys(38)["items"][0]["label"])
        self.assertEqual(keys(27), nav)
        chord = dict(ctrl=True, alt=True, shift=True)
        keys(13)
        self.assertIn("Ctrl + Alt + Shift + K", keys(75, **chord)["items"][0]["label"])
        keys(13)
        self.assertEqual(overrides(), {"ui.down": "Ctrl+Alt+Shift+75"})
        self.assertEqual(keys(121, alt=True), title)
        request("reload")
        wait("title")
        self.assertEqual(keys(36, 40)["focused"], 0)
        self.assertEqual(keys(75, **chord)["focused"], 1)
        # Enter can itself be the candidate. Confirm it with a separate press.
        keys(121, alt=True)
        keys(13)
        keys(75, **chord)
        keys(13, 35, 13, 13, 13, 13)
        self.assertIsNone(overrides()["ui.activate"])
        self.assertEqual(keys(27)["items"][0]["value"], "Unbound")
        keys(27, 35, 13)
        self.assertEqual(overrides(), {})
        keys(121, alt=True)
        self.assertEqual(keys(36, 40)["focused"], 1)
        keys(36)

    def check_options(self):
        def key(code, shift=False):
            request("key", code=code, shift=shift)

        def feedback(cursor):
            lines = request("speech", since=cursor)["lines"]
            self.assertTrue(all(line["interrupt"] for line in lines))
            return [line["text"] for line in lines]

        options = wait("options")
        items = options["items"]
        self.assertEqual([it["id"] for it in items if it["role"] == "picker"],
                         ["quality", "difficulty", "skin", "language"])
        key(35)
        key(38)
        key(13)
        choices = wait("picker.language")
        self.assertEqual(len(choices["items"]), 12)
        self.assertEqual(choices["items"][choices["focused"]]["label"], items[-2]["value"])
        key(40)
        key(27)
        self.assertEqual(wait("options"), dict(options, focused=len(items)-2))

        key(36)
        key(13)
        quality = wait("picker.quality")
        move, undo = (38, 40) if quality["focused"] else (40, 38)
        key(move)
        key(13)
        changed = wait("options")
        key(13)
        key(undo)
        key(13)
        self.assertNotEqual(changed["items"][0]["value"], items[0]["value"])
        self.assertEqual(wait("options")["items"], items)

        key(40)
        cursor = request("speech")["next"]
        key(13)
        key(13)
        state = items[1]["value"]
        self.assertEqual(feedback(cursor), ["Unchecked" if state == "Checked" else "Checked", state])

        music = next(i for i, item in enumerate(items) if item["id"] == "music")
        for _ in range(music - 1):
            key(40)
        start = int(items[music]["value"].rstrip("%"))
        step = 1 if start <= 94 else -1
        cursor = request("speech")["next"]
        for code, fine in [(38+step, False), (38+step, True), (38-step, True), (38-step, False)]:
            key(code, fine)
        self.assertEqual(feedback(cursor), [f"{start + step*n}%" for n in (5, 6, 5, 0)])
        self.assertEqual(wait("options")["items"], items)

    def check_languages(self):
        def action(name):
            return request("input", action="ui." + name)

        options = action("last")
        action("up")
        total = len(options["items"])
        current = total - 1
        # Walk the picker in display order, then restore English.
        expected = [
            ("spa", "selector", f"{current} de {total}"),
            ("por", "seletor", f"{current} de {total}"),
            ("fre", "sélecteur", f"{current} sur {total}"),
            ("ger", "Auswahlliste", f"{current} von {total}"),
            ("pol", "lista wyboru", f"{current} z {total}"),
            ("rus", "список выбора", f"{current} из {total}"),
            ("chs", "选择器", f"第{current}项，共{total}项"),
            ("cht", "選擇器", f"第{current}項，共{total}項"),
            ("vie", "danh sách lựa chọn", f"{current} trên {total}"),
            ("kor", "선택 목록", f"총 {total}개 중 {current}번째"),
            ("jap", "選択リスト", f"全{total}件中{current}件目"),
            ("eng", "picker", f"{current} of {total}"),
        ]
        for code, role, position in expected:
            action("activate")
            choices = action("first" if code == "eng" else "down")
            choice = choices["items"][choices["focused"]]
            self.assertEqual(choice["id"], code)
            cursor = request("speech")["next"]
            action("activate")
            view = wait("options")
            item = view["items"][view["focused"]]
            self.assertEqual(item["id"], "language")
            line, = request("speech", since=cursor)["lines"]
            self.assertEqual(line["text"], f"{item['label']} {role} {choice['label']}, {position}")
            self.assertTrue(line["interrupt"])
            cursor = request("speech")["next"]
            overlay = request("input", action="mod.open")
            label = overlay["items"][0]["label"]
            self.assertEqual(label == "Key Bindings", code == "eng")
            line, = request("speech", since=cursor)["lines"]
            self.assertTrue(line["text"].startswith(label + " "))
            action("activate")
            action("down")
            self.assertEqual(action("down")["items"][2]["id"], "dialogues")
            bindings = action("activate")
            self.assertEqual(bindings["screen"], "mod.dialogues")
            self.assertEqual(bindings["items"][1]["value"], "R")
            for item in bindings["items"]:
                self.assertNotEqual(item["label"], item["id"])
            action("back")
            action("back")
            self.assertEqual(action("back"), view)
            if code == "spa":
                action("first")
                action("down")
                cursor = request("speech")["next"]
                action("activate")
                action("activate")
                lines = request("speech", since=cursor)["lines"]
                self.assertCountEqual([line["text"] for line in lines], ["Marcada", "Desmarcada"])
                action("last")
                action("up")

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
