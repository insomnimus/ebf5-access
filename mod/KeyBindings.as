package {
    import flash.events.KeyboardEvent;

    public class KeyBindings {
        public static const MODES:Array = ["global", "menus", "dialogues", "combat", "overworld", "inventory", "worldMap"];
        public static const OPEN:String = "mod.open";
        public static const OPEN_KEY:String = "Alt+121"; // Alt+F10

        // Registration order defines the menu order. IDs are stable config keys.
        public static const combatReads:Array = [];
        public static const readById:Object = {};
        public static const actions:Array = [
            {id:"buffer.previous", mode:"global", key:"Ctrl+37"},
            {id:"buffer.next", mode:"global", key:"Ctrl+39"},
            {id:"buffer.up", mode:"global", key:"Ctrl+38"},
            {id:"buffer.down", mode:"global", key:"Ctrl+40"},
            {id:"ui.activate", mode:"menus", key:"13"},
            {id:"ui.drag", mode:"menus", key:"32"},
            {id:"ui.back", mode:"menus", key:"27"},
            {id:"ui.down", mode:"menus", group:"navigation", key:"40"},
            {id:"ui.up", mode:"menus", group:"navigation", key:"38"},
            {id:"ui.first", mode:"menus", group:"navigation", key:"36"},
            {id:"ui.last", mode:"menus", group:"navigation", key:"35"},
            {id:"ui.right", mode:"menus", group:"sliders", key:"39"},
            {id:"ui.left", mode:"menus", group:"sliders", key:"37"},
            {id:"ui.fineRight", mode:"menus", group:"sliders", key:"Shift+39"},
            {id:"ui.fineLeft", mode:"menus", group:"sliders", key:"Shift+37"},
            {id:"tab.next", mode:"menus", group:"tabs", key:"9"},
            {id:"tab.previous", mode:"menus", group:"tabs", key:"Shift+9"},
            {id:"tab.1", mode:"menus", group:"tabs", key:"Ctrl+49"},
            {id:"tab.2", mode:"menus", group:"tabs", key:"Ctrl+50"},
            {id:"tab.3", mode:"menus", group:"tabs", key:"Ctrl+51"},
            {id:"tab.4", mode:"menus", group:"tabs", key:"Ctrl+52"},
            {id:"tab.5", mode:"menus", group:"tabs", key:"Ctrl+53"},
            {id:"search.start", mode:"menus", group:"search", key:"Ctrl+70"},
            {id:"search.finish", mode:"menus", group:"search", searchOnly:true, key:"13"},
            {id:"search.cancel", mode:"menus", group:"search", searchOnly:true, key:"27"},
            {id:"search.next", mode:"menus", group:"search", searchOnly:true, key:"40"},
            {id:"search.previous", mode:"menus", group:"search", searchOnly:true, key:"38"},
            {id:"search.first", mode:"menus", group:"search", searchOnly:true, key:"36"},
            {id:"search.last", mode:"menus", group:"search", searchOnly:true, key:"35"},
            {id:"ui.remove", mode:"menus", key:"46"},
            {id:"dialogue.advance", mode:"dialogues", key:"13"},
            {id:"dialogue.repeat", mode:"dialogues", key:"82"},
            {id:"combat.up", mode:"combat", key:"38"},
            {id:"combat.down", mode:"combat", key:"40"},
            {id:"combat.left", mode:"combat", key:"37"},
            {id:"combat.right", mode:"combat", key:"39"},
            {id:"combat.first", mode:"combat", key:"36"},
            {id:"combat.last", mode:"combat", key:"35"},
            {id:"combat.activate", mode:"combat", key:"13"},
            {id:"combat.back", mode:"combat", key:"27"},
            {id:"combat.log", mode:"combat", key:"76"},
            {id:"combat.wave", mode:"combat", key:"87"},
            {id:"combat.weather", mode:"combat", key:"Shift+87"},
        ].concat(readKeys("enemyHP", ""),
                 readKeys("partyHP", "Shift+"),
                 readKeys("enemyConditions", "Alt+"),
                 readKeys("partyConditions", "Alt+Shift+"),
                 readKeys("enemyNegative", "Ctrl+"),
                 readKeys("enemyPositive", "Ctrl+Alt+"), [
            {id:"combat.quick.recent", mode:"combat", group:"combat.quick", key:"82"},
            {id:"combat.quick.attack", mode:"combat", group:"combat.quick", key:"65"},
            {id:"combat.quick.skill", mode:"combat", group:"combat.quick", key:"83"},
            {id:"combat.quick.tactics", mode:"combat", group:"combat.quick", key:"84"},
            {id:"combat.quick.summon", mode:"combat", group:"combat.quick", key:"85"},
            {id:"combat.quick.equip", mode:"combat", group:"combat.quick", key:"69"},
            {id:"combat.quick.item", mode:"combat", group:"combat.quick", key:"73"},
            {id:"combat.quick.swap", mode:"combat", group:"combat.quick", key:"80"},
            {id:"combat.quick.scan", mode:"combat", group:"combat.quick", key:"79"},
            {id:"combat.search.start", mode:"combat", group:"combat.search", key:"Ctrl+70"},
            {id:"combat.search.finish", mode:"combat", group:"combat.search", searchOnly:true, key:"13"},
            {id:"combat.search.cancel", mode:"combat", group:"combat.search", searchOnly:true, key:"27"},
            {id:"combat.search.next", mode:"combat", group:"combat.search", searchOnly:true, key:"40"},
            {id:"combat.search.previous", mode:"combat", group:"combat.search", searchOnly:true, key:"38"},
            {id:"combat.search.first", mode:"combat", group:"combat.search", searchOnly:true, key:"36"},
            {id:"combat.search.last", mode:"combat", group:"combat.search", searchOnly:true, key:"35"},
            {id:"overworld.north", mode:"overworld", group:"movement", key:"87", dx:0, gameKey:38},
            {id:"overworld.south", mode:"overworld", group:"movement", key:"83", dx:0, gameKey:40},
            {id:"overworld.east", mode:"overworld", group:"movement", key:"68", dx:1, gameKey:39},
            {id:"overworld.west", mode:"overworld", group:"movement", key:"65", dx:-1, gameKey:37},
            {id:"cursor.north", direction:"north", mode:"overworld", group:"cursor", key:"Shift+38", move:"step", dx:0, dy:-1, dir:"up"},
            {id:"cursor.northUntil", direction:"north", mode:"overworld", group:"cursor", key:"Alt+38", move:"scan", dx:0, dy:-1, dir:"up"},
            {id:"cursor.northIgnore", direction:"north", mode:"overworld", group:"cursor", key:"38", move:"ignore", dx:0, dy:-1, dir:"up"},
            {id:"cursor.south", direction:"south", mode:"overworld", group:"cursor", key:"Shift+40", move:"step", dx:0, dy:1, dir:"down"},
            {id:"cursor.southUntil", direction:"south", mode:"overworld", group:"cursor", key:"Alt+40", move:"scan", dx:0, dy:1, dir:"down"},
            {id:"cursor.southIgnore", direction:"south", mode:"overworld", group:"cursor", key:"40", move:"ignore", dx:0, dy:1, dir:"down"},
            {id:"cursor.east", direction:"east", mode:"overworld", group:"cursor", key:"Shift+39", move:"step", dx:1, dy:0, dir:"right"},
            {id:"cursor.eastUntil", direction:"east", mode:"overworld", group:"cursor", key:"Alt+39", move:"scan", dx:1, dy:0, dir:"right"},
            {id:"cursor.eastIgnore", direction:"east", mode:"overworld", group:"cursor", key:"39", move:"ignore", dx:1, dy:0, dir:"right"},
            {id:"cursor.west", direction:"west", mode:"overworld", group:"cursor", key:"Shift+37", move:"step", dx:-1, dy:0, dir:"left"},
            {id:"cursor.westUntil", direction:"west", mode:"overworld", group:"cursor", key:"Alt+37", move:"scan", dx:-1, dy:0, dir:"left"},
            {id:"cursor.westIgnore", direction:"west", mode:"overworld", group:"cursor", key:"37", move:"ignore", dx:-1, dy:0, dir:"left"},
            {id:"cursor.walk", mode:"overworld", group:"cursor", key:"Shift+13"},
            {id:"cursor.toScanner", mode:"overworld", group:"cursor", key:"36"},
            {id:"cursor.center", mode:"overworld", group:"cursor", key:"67"},
            {id:"cursor.coordinates", mode:"overworld", group:"cursor", key:"89"},
            {id:"cursor.direction", mode:"overworld", group:"cursor", key:"Shift+89"},
            {id:"cursor.toggleEmpty", mode:"overworld", group:"cursor", key:null},
            {id:"cursor.follow", mode:"overworld", group:"cursor", key:"Ctrl+Shift+70"},
            {id:"labels.renameScanner", mode:"overworld", group:"customLabels", key:"Shift+75"},
            {id:"labels.resetScanner", mode:"overworld", group:"customLabels", key:"Ctrl+Shift+75"},
            {id:"labels.renameMap", mode:"overworld", group:"customLabels", key:"Shift+77"},
            {id:"labels.resetMap", mode:"overworld", group:"customLabels", key:"Ctrl+Shift+77"},
            {id:"labels.renameCursor", mode:"overworld", group:"customLabels", key:null},
            {id:"labels.resetCursor", mode:"overworld", group:"customLabels", key:null},
            {id:"scanner.nextCategory", mode:"overworld", group:"scanner", key:"Ctrl+34"},
            {id:"scanner.previousCategory", mode:"overworld", group:"scanner", key:"Ctrl+33"},
            {id:"scanner.next", mode:"overworld", group:"scanner", key:"34"},
            {id:"scanner.previous", mode:"overworld", group:"scanner", key:"33"},
            {id:"scanner.nextExit", mode:"overworld", group:"scanner", key:"69", category:"exits"},
            {id:"scanner.previousExit", mode:"overworld", group:"scanner", key:"Shift+69", category:"exits", previous:true},
            {id:"scanner.nextLoot", mode:"overworld", group:"scanner", key:"81", category:"loot"},
            {id:"scanner.previousLoot", mode:"overworld", group:"scanner", key:"Shift+81", category:"loot", previous:true},
            {id:"scanner.nextEnemy", mode:"overworld", group:"scanner", key:"82", category:"enemies"},
            {id:"scanner.previousEnemy", mode:"overworld", group:"scanner", key:"Shift+82", category:"enemies", previous:true},
            {id:"scanner.nextNPC", mode:"overworld", group:"scanner", key:"78", category:"npcs"},
            {id:"scanner.previousNPC", mode:"overworld", group:"scanner", key:"Shift+78", category:"npcs", previous:true},
            {id:"scanner.nextSign", mode:"overworld", group:"scanner", key:"84", category:"signs"},
            {id:"scanner.previousSign", mode:"overworld", group:"scanner", key:"Shift+84", category:"signs", previous:true},
            {id:"scanner.nextObject", mode:"overworld", group:"scanner", key:"79", category:"objects"},
            {id:"scanner.previousObject", mode:"overworld", group:"scanner", key:"Shift+79", category:"objects", previous:true},
            {id:"scanner.sort", mode:"overworld", group:"scanner", key:"Ctrl+Shift+80"},
            {id:"scanner.walk", mode:"overworld", group:"scanner", key:"Alt+70"},
            {id:"overworld.items", mode:"overworld", group:"pages", key:"Ctrl+73",
             menu:"items", open:"openItemsMenu", label:"hud1"},
            {id:"overworld.stats", mode:"overworld", group:"pages", key:"Ctrl+67",
             menu:"stats", open:"openStatsMenu", label:"hud2"},
            {id:"overworld.skills", mode:"overworld", group:"pages", key:"Ctrl+83",
             menu:"skills", open:"openSkillsMenu", label:"hud3"},
            {id:"overworld.summons", mode:"overworld", group:"pages", key:"Ctrl+85",
             menu:"summons", open:"openSummonsMenu", label:"hud4"},
            {id:"overworld.equips", mode:"overworld", group:"pages", key:"Ctrl+69",
             menu:"equips", open:"openEquipsMenu", label:"hud5"},
            {id:"overworld.forge", mode:"overworld", group:"pages", key:"Ctrl+82",
             menu:"forge", open:"openForgeMenu", label:"hud6"},
            {id:"overworld.map", mode:"overworld", group:"pages", key:"Ctrl+77",
             menu:"minimap", open:"openMapMenu", label:"hud7"},
            {id:"overworld.info", mode:"overworld", group:"pages", key:"Ctrl+78",
             menu:"goals", open:"openGoalsMenu", label:"hud8"},
            {id:"overworld.options", mode:"overworld", group:"pages", key:"27",
             menu:"options", open:"openOptionsMenu", label:"hud9"},
            {id:"overworld.save", mode:"overworld", group:"pages", key:"Ctrl+86",
             menu:"save", open:"openSaveMenu", label:"hud10"},
            {id:"overworld.party", mode:"overworld", group:"pages", key:"Ctrl+80",
             menu:"players", open:"openPlayersMenu", label:"party"},
            {id:"overworld.quit", mode:"overworld", group:"pages", key:"Ctrl+81",
             menu:"quit", open:"openQuitMenu", label:"hud11"},
            {id:"worldMap.north", mode:"worldMap", group:"worldNavigation", key:"38",
             direction:"north", move:"step", dx:0, dy:-1},
            {id:"worldMap.northConnected", mode:"worldMap", group:"worldNavigation", key:"Shift+38",
             direction:"north", move:"connected", dx:0, dy:-1},
            {id:"worldMap.west", mode:"worldMap", group:"worldNavigation", key:"37",
             direction:"west", move:"step", dx:-1, dy:0},
            {id:"worldMap.westConnected", mode:"worldMap", group:"worldNavigation", key:"Shift+37",
             direction:"west", move:"connected", dx:-1, dy:0},
            {id:"worldMap.east", mode:"worldMap", group:"worldNavigation", key:"39",
             direction:"east", move:"step", dx:1, dy:0},
            {id:"worldMap.eastConnected", mode:"worldMap", group:"worldNavigation", key:"Shift+39",
             direction:"east", move:"connected", dx:1, dy:0},
            {id:"worldMap.south", mode:"worldMap", group:"worldNavigation", key:"40",
             direction:"south", move:"step", dx:0, dy:1},
            {id:"worldMap.southConnected", mode:"worldMap", group:"worldNavigation", key:"Shift+40",
             direction:"south", move:"connected", dx:0, dy:1},
            {id:"worldMap.center", mode:"worldMap", key:"67"},
            {id:"worldMap.goal", mode:"worldMap", key:"71"},
            {id:"worldMap.coordinates", mode:"worldMap", key:"89"},
            {id:"worldMap.toScanner", mode:"worldMap", key:"36"},
            {id:"worldMap.nextQuest", mode:"worldMap", key:"81"},
            {id:"worldMap.previousQuest", mode:"worldMap", key:"Shift+81"},
            {id:"worldMap.nextMarker", mode:"worldMap", key:"77"},
            {id:"worldMap.previousMarker", mode:"worldMap", key:"Shift+77"},
            {id:"worldMap.nextCategory", mode:"worldMap", key:"Ctrl+34"},
            {id:"worldMap.previousCategory", mode:"worldMap", key:"Ctrl+33"},
            {id:"worldMap.next", mode:"worldMap", key:"34"},
            {id:"worldMap.previous", mode:"worldMap", key:"33"},
            {id:"worldMap.create", mode:"worldMap", key:"13"},
            {id:"worldMap.remove", mode:"worldMap", key:"46"},
            {id:"worldMap.back", mode:"worldMap", key:"27"},
            {id:"overworld.mapName", mode:"overworld", key:"90"},
            {id:"overworld.macros", mode:"overworld", group:"rep", key:"77"},
            {id:"rep.run", mode:"overworld", group:"rep", key:"Ctrl+116"},
            {id:"rep.debug", mode:"overworld", group:"rep", key:"Ctrl+117"},
            {id:"rep.advance", mode:"overworld", group:"rep", key:"Ctrl+118"},
            {id:"rep.pause", mode:"overworld", group:"rep", key:"Ctrl+119"},
            {id:"rep.resume", mode:"overworld", group:"rep", key:"Ctrl+120"},
            {id:"rep.cancel", mode:"overworld", group:"rep", key:"Ctrl+121"},
            {id:"rep.check", mode:"overworld", group:"rep", key:"Ctrl+122"},
            {id:"rep.error", mode:"overworld", group:"rep", key:"Ctrl+123"},
            {id:"overworld.stop", mode:"overworld", key:"71"},
            {id:"overworld.interactTarget", mode:"overworld", key:"Ctrl+13"},
            {id:"overworld.interact", mode:"overworld", key:"32", gameKey:13}
        ]);

        private static function readKeys(kind:String, prefix:String):Array {
            var list:Array = [];
            for (var n:int = 1; n <= 5; n++) {
                var id:String = "combat." + kind + "." + n;
                combatReads.push(id);
                readById[id] = {label:"combat." + kind, number:n, party:kind.indexOf("party") == 0, kind:kind};
                list.push({id:id, mode:"combat", key:prefix + (48 + n)});
            }
            return list;
        }

        private var config:ModConfig;
        private var keys:Object;

        public function KeyBindings(settings:ModConfig) {
            config = settings;
            resolveKeys();
        }

        public static function chord(event:KeyboardEvent):String {
            var code:uint = event.keyCode;
            if (!code || code == 16 || code == 17 || code == 18) return null;
            return (event.ctrlKey ? "Ctrl+" : "") + (event.altKey ? "Alt+" : "") +
                   (event.shiftKey ? "Shift+" : "") + code;
        }

        public function binding(id:String):String { return keys[id]; }

        // The Search folder lives under Menus, but its result controls are modal.
        private static function scope(action:Object):String {
            return action.searchOnly ? action.group : action.mode;
        }

        private static function overlaps(a:String, b:String):Boolean {
            if (a == "search" || b == "search" || a == "combat.search" || b == "combat.search") return a == b;
            return a == b || a == "global" || b == "global";
        }

        public function lookup(mode:String, key:String, defaults:Boolean = false):String {
            if (key == OPEN_KEY) return OPEN;
            if (key) for each (var action:Object in actions) {
                if ((scope(action) == mode || (mode != "search" && mode != "combat.search" && action.mode == "global")) &&
                    (defaults ? action.key : keys[action.id]) == key) return action.id;
            }
            return null;
        }

        public function conflicts(target:Object, key:String):Array {
            var result:Array = [];
            for each (var other:Object in actions) {
                if (other.id != target.id && keys[other.id] == key && overlaps(scope(target), scope(other)))
                    result.push(other.id);
            }
            return result;
        }

        // Resolve explicit choices first, even when a later release adds a
        // colliding default. An explicit null means the player displaced it.
        private function resolveKeys():void {
            var overrides:Object = config.bindings;
            keys = {};
            var action:Object;
            for each (action in actions) {
                if (!(action.id in overrides)) continue;
                var key:* = overrides[action.id];
                if (key === null) keys[action.id] = null;
                else if (key is String && /^(Ctrl\+)?(Alt\+)?(Shift\+)?[1-9]\d*$/.test(key) &&
                         key != OPEN_KEY && !conflicts(action, key).length) keys[action.id] = key;
            }
            for each (action in actions) {
                if (!(action.id in keys))
                    keys[action.id] = action.key && !conflicts(action, action.key).length ? action.key : null;
            }
        }

        public function assign(target:Object, key:String):Boolean {
            if (key == OPEN_KEY) return false;
            if (keys[target.id] == key) return true;
            var overrides:Object = config.bindings;
            var next:Object = {};
            for (var id:String in overrides) next[id] = overrides[id];
            for each (id in conflicts(target, key)) next[id] = null;
            if (key == target.key) delete next[target.id];
            else next[target.id] = key;
            return save(next);
        }

        public function reset():Boolean { return save({}); }

        private function save(next:Object):Boolean {
            if (!config.save("bindings", next)) return false;
            resolveKeys();
            return true;
        }
    }
}
