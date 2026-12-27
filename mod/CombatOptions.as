package {
    import flash.display.MovieClip;

    // The battle HUD has its own mini menu, independent of MapMenu.
    public class CombatOptions {
        private var panel:MovieClip;
        private var battle:Object;
        private var options:Object;
        private var strings:Object;
        private var locale:Localization;
        private var speak:Function;
        private var sounds:InterfaceSounds;
        private var buffers:ItemBuffers;
        private var index:int;
        private var choice:int = -1;
        private static const LEVELS:Array = ["low", "medium", "high"];

        public function CombatOptions(hud:MovieClip, combat:Object, settings:Object, gameStrings:Object,
                                      language:Localization, announce:Function, cues:InterfaceSounds,
                                      reader:ItemBuffers) {
            battle = combat;
            options = settings;
            strings = gameStrings;
            locale = language;
            speak = announce;
            sounds = cues;
            buffers = reader;
            for (var i:int = 0; i < hud.numChildren; i++) {
                var clip:MovieClip = hud.getChildAt(i) as MovieClip;
                if (clip && "bq" in clip && "bm" in clip && "bs" in clip) {
                    panel = clip;
                    break;
                }
            }
        }

        public function get available():Boolean { return panel && panel.visible && panel.bq; }

        private function get rows():Array {
            var menu:Object = strings.getMenusFile();
            var levels:Array = [menu.option1, menu.option2, menu.option3];
            var items:Array = [];
            if (choice >= 0) {
                for (var i:int = 0; i < levels.length; i++)
                    items.push({id:LEVELS[i], label:levels[i], role:"choice", value:""});
            } else {
                items.push({id:"quality", label:menu.options1.replace(/\s*[:：]$/, ""), role:"picker",
                            value:levels[LEVELS.indexOf(options.quality)]});
                if (panel.bf && panel.bf.visible)
                    items.push({id:"fullscreen", label:menu.option20, role:"checkbox",
                                value:locale.text(options.fullscreenMode ? "checked" : "unchecked")});
                items.push({id:"music", label:menu.options4.replace(/\s*[:：]$/, ""), role:"slider", value:options.music + "%"});
                items.push({id:"sound", label:menu.options5.replace(/\s*[:：]$/, ""), role:"slider", value:options.sound + "%"});
            }
            return items;
        }

        public function actions():Array {
            var result:Array = ["mod.open","ui.back","ui.activate","ui.up","ui.down","ui.first","ui.last","ui.previous","ui.next","ui.read"];
            if (choice < 0 && rows[index].role == "slider")
                result.push("ui.left","ui.right","ui.fineLeft","ui.fineRight");
            return result;
        }

        public function inspect():Object {
            return {screen:choice < 0 ? "combat.options" : "combat.options.quality",
                    focused:choice < 0 ? index : choice, items:rows, actions:actions()};
        }

        public function read(prefix:String = ""):void {
            buffers.clear();
            if (!index) buffers.add(locale.text("details"), [strings.getMenusFile().qualityTip]);
            MenuDriver.announceItem(locale, speak, rows, choice < 0 ? index : choice, prefix);
        }

        // Return false when Escape closes the outer list.
        public function input(action:String, destination:int):Boolean {
            var item:Object = rows[choice < 0 ? index : choice];
            if (item.role == "slider" && action in MenuDriver.VOLUME_DELTAS) {
                var delta:int = MenuDriver.VOLUME_DELTAS[action];
                if (!delta) MenuDriver.click(item.id == "music" ? panel.bm : panel.bs);
                else {
                    options[item.id] = Math.max(0, Math.min(100, options[item.id] + delta));
                    // Match toggleSound for clips already playing in the battle.
                    if (item.id == "sound" && battle.stage) {
                        for each (var target:MovieClip in battle.stage.targetMCs) options.setVolume(target, 2);
                        for each (var spell:MovieClip in battle.stage.spellMCs) options.setVolume(spell, 2);
                    }
                    panel.update();
                }
                speak(rows[index].value, true);
                return true;
            }
            if (action == "ui.back" || action == "ui.activate") {
                if (choice >= 0) {
                    if (action == "ui.activate") {
                        var steps:int = (choice - LEVELS.indexOf(options.quality) + LEVELS.length) % LEVELS.length;
                        for (var i:int = 0; i < steps; i++) options.toggleQuality();
                        if (steps) panel.update();
                    }
                    choice = -1;
                    sounds.play("menuClose");
                } else if (action == "ui.back") return false;
                else if (!index) {
                    choice = LEVELS.indexOf(options.quality);
                    sounds.play("menuOpen");
                } else {
                    MenuDriver.click(panel.bf);
                    speak(rows[index].value, true);
                    return true;
                }
            } else {
                var old:int = choice < 0 ? index : choice;
                var next:int = MenuDriver.move(action, old, rows.length, destination);
                if (next != old) sounds.play("selection");
                else if (action != "ui.read") return true;
                if (choice < 0) index = next;
                else choice = next;
            }
            read();
            return true;
        }
    }
}
