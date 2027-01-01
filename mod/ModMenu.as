package {
    import flash.net.URLRequest;
    import flash.net.navigateToURL;

    public class ModMenu {
        private static const VERSION:String = "0.1.0";
        private var locale:Localization;
        private var config:ModConfig;
        private var bindings:KeyBindings;
        private var speak:Function;
        private var stack:Array = [];
        private var items:Array;
        private var target:Object;
        private var candidate:String;

        public function ModMenu(language:Localization, keys:KeyBindings, announce:Function, settings:ModConfig) {
            config = settings;
            locale = language;
            bindings = keys;
            speak = announce;
        }

        public function get active():Boolean { return stack.length > 0; }
        public function get depth():int { return stack.length + (target ? 1 : 0); }
        public function get focus():int { return active ? page.index : -1; }
        private function get page():Object { return stack[stack.length - 1]; }
        public function get recovery():Boolean {
            return active && (!bindings.binding("ui.activate") || !bindings.binding("ui.back") ||
                              !bindings.binding("ui.down") || !bindings.binding("ui.up"));
        }

        private function button(id:String):void {
            items.push({id:id, label:locale.text(id), role:"button", value:""});
        }

        private function build():void {
            items = [];
            var id:String = page.id;
            if (id == "mod") {
                button("bindings");
                button("settings");
                button("about");
            } else if (id == "settings") {
                items.push({id:"overworldSettings", label:locale.text("overworld"), role:"button", value:""});
                items.push({id:"combatSettings", label:locale.text("combat"), role:"button", value:""});
                button("macros");
                if (config.cheatsAvailable) button("cheats");
            } else if (id == "macros") {
                items.push({id:"macroVerbosity", label:locale.text("macroVerbosity"), role:"picker",
                            value:locale.text("macro." + config.macroVerbosity)});
            } else if (id == "macroVerbosity") {
                for each (var level:String in ModConfig.MACRO_LEVELS)
                    items.push({id:level, label:locale.text("macro." + level), role:"choice", value:""});
            } else if (id == "cheats") {
                items.push({id:"disableIceSlipping", label:locale.text("disableIceSlipping"), role:"checkbox",
                            value:locale.text(config.disableIceSlipping ? "checked" : "unchecked")});
                if (config.conveyorsAvailable)
                    items.push({id:"disableConveyorMovement", label:locale.text("disableConveyorMovement"), role:"checkbox",
                                value:locale.text(config.disableConveyorMovement ? "checked" : "unchecked")});
                items.push({id:"forceSeason", label:locale.text("forceSeason"), role:"picker",
                            value:locale.text("season." + config.forceSeason)});
            } else if (id == "forceSeason") {
                for each (var season:String in ModConfig.SEASONS)
                    items.push({id:season, label:locale.text("season." + season), role:"choice", value:""});
            } else if (id == "overworldSettings") {
                items.push({id:"cursorFollows", label:locale.text("followOn"), role:"checkbox",
                            value:locale.text(config.follows ? "checked" : "unchecked")});
                items.push({id:"skipGround", label:locale.text("skipGround"), role:"checkbox",
                            value:locale.text(config.skipGround ? "checked" : "unchecked")});
                items.push({id:"scannerSort", label:locale.text("scannerSort"), role:"picker", value:locale.text(config.scannerSort)});
                items.push({id:"announceFront", label:locale.text("announceFront"), role:"picker", value:locale.text(config.announceFront)});
            } else if (id == "combatSettings") {
                items.push({id:"announceCombatItems", label:locale.text("announceCombatItems"), role:"checkbox",
                            value:locale.text(config.announceCombatItems ? "checked" : "unchecked")});
                items.push({id:"announceWeatherEffects", label:locale.text("announceWeatherEffects"), role:"checkbox",
                            value:locale.text(config.announceWeatherEffects ? "checked" : "unchecked")});
                items.push({id:"announcePlayerActions", label:locale.text("announcePlayerActions"), role:"checkbox",
                            value:locale.text(config.announcePlayerActions ? "checked" : "unchecked")});
                button("enemyDamageVerbosity");
                button("allyDamageVerbosity");
                button("randomEffectAnnouncements");
            } else if (id == "randomEffectAnnouncements") {
                items.push({id:"announceAttackSkills", label:locale.text("announceAttackSkills"), role:"checkbox",
                            value:locale.text(config.announceAttackSkills ? "checked" : "unchecked")});
                items.push({id:"announceGearEffects", label:locale.text("announceGearEffects"), role:"checkbox",
                            value:locale.text(config.announceGearEffects ? "checked" : "unchecked")});
            } else if (id == "enemyDamageVerbosity" || id == "allyDamageVerbosity") {
                var side:String = id == "allyDamageVerbosity" ? "Ally" : "Enemy";
                for each (var detail:String in ["Type", "Element", "HitCount"]) {
                    var key:String = "announce" + side + "Damage" + detail;
                    items.push({id:key, label:locale.text("announceDamage" + detail), role:"checkbox",
                                value:locale.text(config[key] ? "checked" : "unchecked")});
                }
            } else if (id == "scannerSort" || id == "announceFront") {
                var choices:Array = id == "scannerSort" ? ModConfig.SCANNER_SORTS : ModConfig.FRONT_MODES;
                for each (var modeId:String in choices) button(modeId);
            } else if (id == "about") {
                button("homepage");
                items.push({id:"version", role:"text", label:locale.format("version", VERSION), value:""});
            } else if (id == "bindings") {
                for each (var mode:String in KeyBindings.MODES) button(mode);
                button("reset");
            } else {
                var groups:Object = {};
                for each (var action:Object in KeyBindings.actions) {
                    if (action.mode == id && action.group) {
                        if (!groups[action.group]) button(action.group);
                        groups[action.group] = true;
                    } else if ((action.group || action.mode) == id) {
                        items.push({id:action.id, role:"binding", label:locale.text(action.id),
                                    value:locale.keyName(bindings.binding(action.id))});
                    }
                }
                if (!items.length) items.push({id:"empty", role:"text", label:locale.text("empty"), value:""});
            }
        }

        private function push(id:String):void {
            var index:int = 0;
            if (id == "scannerSort") index = ModConfig.SCANNER_SORTS.indexOf(config.scannerSort);
            if (id == "announceFront") index = ModConfig.FRONT_MODES.indexOf(config.announceFront);
            if (id == "macroVerbosity") index = ModConfig.MACRO_LEVELS.indexOf(config.macroVerbosity);
            if (id == "forceSeason") index = ModConfig.SEASONS.indexOf(config.forceSeason);
            stack.push({id:id, index:index});
            refresh();
        }

        private function prompt():String {
            if (!candidate) return locale.format("press", locale.text(target.id));
            var names:Array = [];
            for each (var id:String in bindings.conflicts(target, candidate)) names.push(locale.text(id));
            var key:String = locale.keyName(candidate);
            return names.length ? locale.format("conflict", key, names.join(", ")) : locale.format("confirm", key);
        }

        public function refresh(prefix:String = ""):void {
            build();
            if (target) speak(prompt(), true);
            else {
                if (recovery) prefix += locale.text("recovery") + " ";
                MenuDriver.announceItem(locale, speak, items, page.index, prefix);
            }
        }

        public function actions():Array {
            var available:Array = ["mod.open", "ui.read"];
            if (!target) available.push("ui.activate", "ui.back", "ui.next", "ui.previous",
                                      "ui.down", "ui.up", "ui.first", "ui.last");
            else if (candidate) available.push("ui.activate", "ui.back");
            return available;
        }

        public function inspect():Object {
            if (target) return {screen:candidate ? "mod.confirm" : "mod.capture", focused:0,
                items:[{id:target.id, role:"text", label:prompt(), value:""}], actions:actions()};
            return {screen:page.id == "mod" ? "mod" : "mod." + page.id,
                    focused:page.index, items:items, actions:actions()};
        }

        public function keyAction(key:String):String {
            if (key == KeyBindings.OPEN_KEY) return KeyBindings.OPEN;
            if (!target) return bindings.lookup("menus", key, recovery);
            if (!key) return null;
            if (!candidate) {
                candidate = key;
                speak(prompt(), true);
            } else if (key == "13") return "ui.activate";
            else if (key == "27") return "ui.back";
            return null;
        }

        public function input(action:String, destination:int = -1):void {
            if (action == KeyBindings.OPEN) {
                if (!active) push("mod");
                else {
                    stack.length = 0;
                    target = null;
                    candidate = null;
                }
                return;
            }
            if (actions().indexOf(action) < 0) throw new Error("Unavailable action: " + action);
            if (action == "ui.read" && destination < 0) refresh();
            else if (target) {
                var ok:Boolean = action == "ui.back" || bindings.assign(target, candidate);
                target = null;
                candidate = null;
                refresh(ok ? "" : locale.text("saveError") + " ");
            } else if (action == "ui.back") {
                stack.pop();
                if (active) refresh();
            } else if (action == "ui.activate") {
                var item:Object = items[page.index];
                if (item.role == "text") refresh();
                else if (page.id == "scannerSort" || page.id == "announceFront" || page.id == "macroVerbosity" || page.id == "forceSeason") {
                    var setting:String = page.id;
                    stack.pop();
                    refresh(config.save(setting, item.id) ? "" : locale.text("settingError") + " ");
                } else if (item.role == "checkbox") {
                    var saved:Boolean;
                    if (item.id == "skipGround") saved = config.toggleGround();
                    else if (item.id == "cursorFollows") saved = config.toggleFollow();
                    else saved = config.save(item.id, !config[item.id]);
                    build();
                    speak(saved ? items[page.index].value : locale.text("settingError"), true);
                } else if (item.id == "homepage") navigateToURL(new URLRequest("https://github.com/insomnimus/ebf5-access"));
                else if (item.id == "reset") refresh(locale.text(bindings.reset() ? "restored" : "saveError") + " ");
                else if (item.role == "binding") {
                    for each (var entry:Object in KeyBindings.actions) if (entry.id == item.id) target = entry;
                    speak(prompt(), true);
                } else push(item.id);
            } else {
                var old:int = page.index;
                page.index = MenuDriver.move(action, old, items.length, destination);
                if (old != page.index || MenuDriver.shouldRead(action, items.length))
                    MenuDriver.announceItem(locale, speak, items, page.index);
            }
        }
    }
}
