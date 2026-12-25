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

        public function build(menu:MovieClip, page:String):void {
            screen = page;
            if (!menu) return;
            var i:int;
            if (page == "overworld.options") {
                options(menu.optionsMenu.menu);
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
                for each (var icon:MovieClip in menu.icons) {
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
        private function picker(panel:MovieClip, id:String, heading:int, names:Array, first:int = 0):void {
            var choices:MainMenuItems = new MainMenuItems(locale);
            choices.screen = "picker." + id;
            choices.back = "cancel";
            var value:String = "";
            for (var i:int = 0; i < names.length; i++) {
                var name:String = names[i];
                var label:String = first ? field(panel, "txt" + (first + i)) : LANGUAGES[i];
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

        private function options(panel:MovieClip):void {
            picker(panel, "quality", 1, ["low", "medium", "high"], 1);
            option(panel, "players", 4, 2);
            option(panel, "background", 5, 2);
            option(panel, "speed", 25);
            option(panel, "fullscreen", 20);
            add("music", headingText(panel, 4), null, "slider", field(panel, "text1"));
            add("sound", headingText(panel, 5), null, "slider", field(panel, "text2"));
            var filters:Array = ["tips", "blood", "flashes", "cleavage", "mature"];
            for (var i:int = 0; i < filters.length; i++) option(panel, filters[i], 7 + i, 6);
            option(panel, "shake", 24, 6);
            picker(panel, "difficulty", 7, ["zero", "easy", "normal", "hard", "epic"], 12);
            picker(panel, "skin", 12, ["brown", "blue", "black"], 21);
            picker(panel, "language", 9, CODES);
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
            button(prompt, prompt.getChildByName("b3") ? "b3" : "b1", field(prompt, "txt2"), back);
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
                var title:String = field(slot, "title");
                if (slot.currentFrame == 2) add("slot." + slot.ID, title + ", " + field(slot, "txt4"));
                else button(slot, "b", title + ", " + field(slot, "time") + ", " + field(slot, "txt2")
                    + " " + field(slot, "levels"), "slot." + slot.ID);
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
