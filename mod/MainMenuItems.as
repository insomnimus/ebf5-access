package {
    import flash.display.*;
    import flash.events.MouseEvent;
    import flash.text.StaticText;
    import flash.text.TextField;
    import flash.utils.getQualifiedClassName;

    // Build one ordered list for speech, keyboard input and the dev inspector.
    public class MainMenuItems {
        private var locale:Localization;

        public function MainMenuItems(localization:Localization) {
            locale = localization;
        }

        private static const LANGUAGES:Array = ["English", "Español", "Português", "Français",
            "Deutsch", "Polski", "Русский", "简体中文", "繁體中文", "Tiếng Việt", "한국어", "日本語"];
        private static const CODES:Array = "eng spa por fre ger pol rus chs cht vie kor jap".split(" ");
        public var items:Array = [];
        public var targets:Object = {};
        public var pickers:Object = {};
        public var help:Object = {};
        public var selected:String;
        public var dialog:MovieClip;
        public var question:String;
        public var back:String;
        public var screen:String;

        private static function field(parent:MovieClip, id:String):String {
            var t:TextField = parent.getChildByName(id) as TextField;
            return t && t.visible ? t.text.replace(/\s+/g, " ").replace(/^ | $/g, "") : "";
        }

        private function checked(tick:MovieClip):String {
            return locale.text(tick.currentLabel == "on" ? "checked" : "unchecked");
        }

        private function add(id:String, label:String, target:DisplayObject = null, role:String = "text", value:String = ""):void {
            if (!label) return;
            items.push({id:id, label:label, role:role, value:value});
            targets[id] = target;
        }


        private function button(parent:MovieClip, name:String, label:String, id:String = null):void {
            var target:DisplayObject = parent.getChildByName(name);
            if (target && target.visible && target.alpha && target.hasEventListener(MouseEvent.MOUSE_DOWN))
                add(id || name, label, target, "button");
        }

        public function naming(box:MovieClip):void {
            screen = "combat.naming";
            back = "cancel";
            add("nickname", locale.text("combat.nickname"), box.inputBox, "editable", box.inputBox.text);
            add("confirm", field(box, "tf1"), box.confirm, "button");
            add("cancel", field(box, "tf2"), box.cancel, "button");
        }

        public function victory(box:MovieClip, battle:Object, players:Object, strings:Object, noRewards:Boolean):void {
            screen = "combat.victory";
            var labels:Object = strings.getMenusFile();
            question = noRewards ? labels.victory6 : labels.victory2;
            // The counters animate from zero. The game has already applied the final rewards.
            if (!noRewards) {
                add("exp", Math.floor(battle.experiencePool) + " " + labels.victory4.replace(/^\s+/, ""));
                add("ap", Math.floor(battle.abilityPool) + " " + labels.victory5.replace(/^\s+/, ""));
                add("gold", locale.format("victoryGold", String(Math.floor(battle.goldPool))));
                for (var i:int = 1; i <= 5; i++) {
                    var player:Object = players["player" + i];
                    if (!player || !player.inParty()) continue;
                    // The second bar endpoint includes the extra frame for crossing a level.
                    var progress:Array = box.a[i];
                    var value:String = progress && progress[1] >= 101 ? labels.levelUp + " " : "";
                    value += labels.level + " " + player.level + ", " + labels.EXP + " " + player.EXP + "/" + player.EXPnext;
                    add("player." + i, strings.getPlayerName(i - 1), null, "text", value);
                }
            }
            if (box.cheats.visible) add("cheats", labels.collect7, null, "text", locale.text("checked"));
            if (box.challenges.visible) add("challenges", labels.collect8, null, "text", locale.text("checked"));
            back = "continue";
            add(back, labels.victory3, box.done, "button");
        }

        public function build(menu:MovieClip, page:String):void {
            screen = page;
            if (!menu) return;
            var i:int;
            if (page == "overworld.options" || page == "overworld.options.cheats") {
                if (page == "overworld.options") options(menu.optionsMenu.menu, menu.optionsMenu);
                else cheats(menu.cheatsMenu);
                back = "b0";
                add(back, locale.backLabel(), menu.back, "button");
                return;
            }
            if (page == "intro") {
                // The intro's full-screen mouse target is transparent.
                var skip:DisplayObject = menu.getChildByName("skip");
                if (skip && skip.hasEventListener(MouseEvent.MOUSE_DOWN)) add("skip", locale.text("skipIntro"), skip, "button");
                return;
            }
            if (page == "language" || page == "title") {
                var language:Boolean = page == "language";
                var order:Array = language ? [1,2,3,4,5,6,7,8,9,10,11,12] : [1,2,7,3,4,5,6];
                for each (i in order) {
                    button(menu, "b" + i, language ? LANGUAGES[i-1] : field(menu, "t" + i));
                }
                return;
            }
            if (page == "medals" && menu.icons) {
                add("syncAll", locale.text("syncAll"), null, "button");
                for each (var icon:MovieClip in MenuDriver.orderedMedals(menu.icons)) {
                    var medal:Object = icon.data;
                    add("medal." + medal.SID, medal.name + ", " + locale.text(medal.unlocked ? "unlocked" : "locked") + ". " + medal.desc,
                        medal.unlocked ? icon : null);
                }
            }
            for (i = 0; i < menu.numChildren; i++) {
                var child:MovieClip = menu.getChildAt(i) as MovieClip;
                if (!child || !child.visible || !child.alpha) continue;
                if (page == "options" && getQualifiedClassName(child) == "optionsMenu2") options(child);
                if (page == "custom" && child.getChildByName("ot1")) custom(child);
                if (page == "continue" && child.getChildByName("saves")) {
                    saves(child);
                    if (screen == "delete") return;
                }
                if (page == "credits") credits(child);
            }
            button(menu, "b0", field(menu, "t0"));
            if (page == "custom") button(menu, "b1", field(menu, "t2"));
            if (targets.b0) back = "b0";
        }

        // A picker keeps the real game buttons as targets, but only clicks on confirmation.
        private function picker(panel:MovieClip, id:String, heading:int, names:Array, first:int = 0, labels:Array = null):void {
            var choices:MainMenuItems = new MainMenuItems(locale);
            choices.screen = "picker." + id;
            choices.back = "cancel";
            var value:String = "";
            for (var i:int = 0; i < names.length; i++) {
                var name:String = names[i];
                var label:String = labels ? labels[i] : first ? field(panel, "txt" + (first + i)) : LANGUAGES[i];
                choices.add(name, label, panel[name], "choice");
                if (panel[name + "t"].currentLabel == "on") {
                    choices.selected = name;
                    value = label;
                }
            }
            pickers[id] = choices;
            add(id, headingText(panel, heading), null, "picker", value);
        }

        private static function headingText(panel:MovieClip, number:int):String {
            return field(panel, "tx" + number).replace(/\s*[:：]$/, "");
        }

        private function options(panel:MovieClip, outer:MovieClip = null):void {
            picker(panel, "quality", 1, ["low", "medium", "high"], 1);
            option(panel, "players", 4, 2);
            option(panel, "background", 5, 2);
            option(panel, "speed", 25);
            option(panel, "fullscreen", 20);
            if (panel.res1.visible) {
                var sizes:Array = [];
                for (var size:int = 1; size <= 6; size++) sizes.push(field(panel, "txtW" + size));
                picker(panel, "windowSize", 10, ["res1","res2","res3","res4","res5","res6"], 0, sizes);
            }
            if (panel.fs1.visible) {
                // The wrapper's resolution table is drawn as artwork in the game.
                picker(panel, "fullscreenResolution", 11, ["fs1","fs2","fs3","fs4","fs5","fs6","fs7"], 0,
                    ["1024 × 576","1152 × 648","1280 × 720","1366 × 768","1600 × 900","1920 × 1080",field(panel, "txt26")]);
            }
            add("music", headingText(panel, 4), null, "slider", field(panel, "text1"));
            add("sound", headingText(panel, 5), null, "slider", field(panel, "text2"));
            var filters:Array = ["tips", "blood", "flashes", "cleavage", "mature"];
            for (var i:int = 0; i < filters.length; i++) option(panel, filters[i], 7 + i, 6);
            option(panel, "shake", 24, 6);
            picker(panel, "difficulty", 7, ["zero", "easy", "normal", "hard", "epic"], 12);
            // The game embeds the button in an unnamed sibling of the settings.
            if (outer) {
                for (i = 0; i < outer.numChildren; i++) {
                    var child:MovieClip = outer.getChildAt(i) as MovieClip;
                    if (child && child.visible && child.getChildByName("chb"))
                        button(child, "chb", field(child, "cht"), "cheats");
                }
            }
            picker(panel, "skin", 12, ["brown", "blue", "black"], 21);
            picker(panel, "language", 9, CODES);
            for each (var id:String in filters.concat(["shake", "quality", "difficulty"]))
                help[id] = panel[id + "i"].tip.text;
            help.players = help.background = panel.idlei.tip.text;
            help.speed = panel.frameskipi.tip.text;
        }

        private function cheats(panel:MovieClip):void {
            add("warning", field(panel, "txt1"));
            for each (var group:String in ["c", "h"]) {
                var heading:String = field(panel, group == "c" ? "txt2" : "txt3");
                for (var i:int = 1; i <= 15; i++) {
                    var id:String = group + i;
                    var row:MovieClip = panel[id];
                    if (!row.visible || !row.butt.visible) continue;
                    var label:String = heading + " " + field(row, "txt");
                    // Some translations omit the star and speech may skip punctuation.
                    if (id == "c6" || id == "c11" || id == "c13")
                        label = label.replace(/[*＊]/g, "") + ". " + locale.text("medalException");
                    add(id, label, row.butt, "checkbox", checked(row.tick));
                    help[id] = row.info.tip.text;
                }
            }
        }

        private function option(panel:MovieClip, id:String, number:int, heading:int = 0):void {
            var prefix:String = heading ? field(panel, "tx" + heading) + " " : "";
            var tick:MovieClip = panel[id == "fullscreen" ? "fst" : id + "t"];
            if (panel[id].visible && panel[id].alpha)
                add(id, prefix + field(panel, "txt" + number), panel[id], "checkbox", checked(tick));
        }

        private function custom(panel:MovieClip):void {
            for (var i:int = 1; i <= 8; i++) {
                add("custom." + i, field(panel, "ot" + i) + ". " + field(panel, "dt" + Math.min(i, 6)),
                    panel["b" + i], "checkbox", checked(panel["tick" + i]));
            }
        }

        public function confirmation(prompt:MovieClip, page:String):void {
            screen = page;
            question = field(prompt, "txt1");
            back = "cancel";
            button(prompt, "b3", field(prompt, "txt2"), back);
            if (!targets[back]) button(prompt, "b1", field(prompt, "txt2"), back);
            button(prompt, "b2", field(prompt, "txt3"), "confirm");
        }

        private function saves(panel:MovieClip):void {
            var list:MovieClip = panel.saves;
            dialog = list.deleteMenu;
            if (dialog && dialog.visible) {
                confirmation(dialog, "delete");
                return;
            }
            for each (var slot:MovieClip in list.slots) {
                var label:String = SavePage.slotLabel(slot, locale);
                if (slot.currentFrame == 2) add("slot." + slot.ID, label);
                else button(slot, "b", label, "slot." + slot.ID);
            }
            for each (slot in list.slots) {
                button(slot, "d", field(slot, "txt3") + " " + field(slot, "title"), "delete." + slot.ID);
            }
            button(panel, "backup", field(panel, "txt3"));
        }

        private function credits(scroll:MovieClip):void {
            for (var i:int = 0; i < scroll.numChildren; i++) {
                var roll:MovieClip = scroll.getChildAt(i) as MovieClip;
                if (!roll || !roll.getChildByName("t20")) continue;
                var lines:Array = [];
                for (var j:int = 0; j < roll.numChildren; j++) {
                    var node:DisplayObject = roll.getChildAt(j);
                    if (node is TextField || node is StaticText) lines.push(node);
                }
                lines.sortOn("y", Array.NUMERIC);
                for each (node in lines) {
                    add("credit." + node.name, node is StaticText ? StaticText(node).text : field(roll, node.name));
                }
            }
        }
    }
}
