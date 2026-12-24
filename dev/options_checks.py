"""Shared title and overworld Options checks."""
from client import request, wait


class OptionsChecks:
    options_screen = "options"

    def check_options(self):
        def key(code, shift=False):
            request("key", code=code, shift=shift)

        def feedback(cursor):
            lines = request("speech", since=cursor)["lines"]
            self.assertTrue(all(line["interrupt"] for line in lines))
            return [line["text"] for line in lines]

        options = wait(self.options_screen)
        items = options["items"]
        self.assertEqual([it["id"] for it in items if it["role"] == "picker"],
                         ["quality", "difficulty", "skin", "language"])
        key(35)
        key(38)
        cues = request("state")["cues"]
        key(13)
        choices = wait("picker.language")
        self.assertEqual(len(choices["items"]), 12)
        self.assertEqual(choices["items"][choices["focused"]]["label"], items[-2]["value"])
        key(40)
        key(27)
        self.assertEqual(wait(self.options_screen), dict(options, focused=len(items)-2))

        for cue in ("menuOpen", "selection", "menuClose"):
            cues[cue] += 1
        self.assertEqual(request("state")["cues"], cues)
        key(36)
        key(13)
        quality = wait("picker.quality")
        move, undo = (38, 40) if quality["focused"] else (40, 38)
        key(move)
        key(13)
        changed = wait(self.options_screen)
        key(13)
        key(undo)
        key(13)
        self.assertNotEqual(changed["items"][0]["value"], items[0]["value"])
        self.assertEqual(wait(self.options_screen)["items"], items)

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
        self.assertEqual(wait(self.options_screen)["items"], items)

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
            view = wait(self.options_screen)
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
