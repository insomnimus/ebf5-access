package {
    import flash.display.MovieClip;
    import flash.system.ApplicationDomain;
    import flash.events.KeyboardEvent;

    public class Overworld {
        private var hud:MovieClip;
        private var state:GameState;
        private var shopLabel:String;
        private var locale:Localization;
        private var speak:Function;
        private var cursor:MapCursor;
        private var scanner:MapScanner;
        private var footsteps:Footsteps;
        private var entries:Object = {};
        private var pages:Object = {};
        private var shortcuts:Array = ["mod.open"];
        private var page:Object;
        private var treasure:TreasurePage;
        private var inventory:ItemsPage;
        private var stats:StatsPage;
        private var skills:SkillsPage;
        private var equips:EquipsPage;
        private var saves:SavePage;
        private var forge:ForgePage;
        private var detail:Object;
        private var repeating:Object;
        private var heldKey:uint;
        private var heldPlayer:Object;
        private var frames:int;

        public function Overworld(language:Localization, announce:Function, sounds:Footsteps, pointer:MapCursor, reader:MapScanner,
                                  domain:ApplicationDomain, cues:InterfaceSounds, buffers:ItemBuffers) {
            treasure = new TreasurePage(language, announce, cues, buffers);
            inventory = new ItemsPage(domain, language, announce, cues, buffers);
            stats = new StatsPage(domain, language, announce, cues, buffers);
            skills = new SkillsPage(domain, language, announce, cues, buffers);
            equips = new EquipsPage(domain, language, announce, cues, buffers);
            saves = new SavePage(language, announce, cues);
            forge = new ForgePage(domain, language, announce, cues, buffers);
            scanner = reader;
            cursor = pointer;
            footsteps = sounds;
            locale = language;
            speak = announce;
            for each (var entry:Object in KeyBindings.actions) {
                if (entry.mode != "overworld") continue;
                shortcuts.push(entry.id);
                entries[entry.id] = entry;
                if (entry.menu) pages[entry.menu] = entry;
            }
        }

        public function get active():Boolean { return hud != null; }
        public function get mode():String { return state.mapRoot ? "menus" : "overworld"; }

        public function get treasureOpen():Boolean { return detail == treasure; }

        public function update(next:GameState, restore:Boolean, loaded:Boolean = false):void {
            var old:Object = page;
            var previous:String = state ? state.mapPath : "";
            state = next;
            hud = state.hud;
            var map:Object = state.allowsMovement ? hud.maps : null;
            if (repeating && (!map || map.player != heldPlayer)) release();
            cursor.update(map);
            scanner.update(map, false, !loaded);
            page = hud ? pages[state.mapRoot] : null;
            detail = state.mapRoot == "treasure" ? treasure : !page ? null : page.menu == "items" ? inventory :
                     page.menu == "stats" ? stats : page.menu == "equips" ? equips :
                     page.menu == "skills" ? skills : page.menu == "forge" ? forge : page.menu == "save" ? saves : null;
            skills.update(detail == skills ? state : null, restore);
            saves.update(detail == saves ? state : null, restore);
            equips.update(detail == equips ? state : null, restore);
            inventory.update(detail == inventory ? state : null, restore);
            forge.update(detail == forge ? state : null, restore);
            stats.update(detail == stats ? state : null, restore);
            treasure.update(treasureOpen ? hud.treasurebox : null, restore);
            if (state.shop) {
                var label:String = state.mapPath == "shop" ? state.shop.t.text : locale.shopAction(state.shop.buying);
                if (state.mapPath.indexOf("/confirm") >= 0) label += ", " + state.shop.choice.name;
                if (label && (restore || previous != state.mapPath || shopLabel != label)) speak(label, true);
                shopLabel = label;
            }
            if (!detail && page && (page != old || restore)) speak(locale.pageName(page.id), true);
        }

        public function actions():Array {
            if (detail) return detail.actions();
            if (state.mapRoot) return ["mod.open", "ui.back"];
            if (!state.allowsMovement) return ["mod.open", "overworld.interact"];
            return shortcuts;
        }

        public function inspect():Object {
            if (detail) return detail.inspect();
            var items:Array = [];
            if (state.shop) {
                var id:String = state.screen;
                return {screen:id, items:[{id:id, role:"text", label:shopLabel, value:""}],
                        focused:0, actions:actions()};
            }
            if (page) items.push({id:page.id, role:"text", label:locale.pageName(page.id), value:""});
            return {screen:page ? page.id : "overworld", items:items,
                    focused:page ? 0 : -1, actions:actions()};
        }

        public function release(code:uint = 0):void {
            if (!code || code == heldKey) {
                repeating = heldPlayer = null;
                heldKey = 0;
            }
        }

        public function handlesRepeat(action:String):Boolean {
            var entry:Object = entries[action];
            return entry && (entry.group == "movement" || entry.group == "cursor");
        }

        // Use the same cadence for clear steps and blocked attempts. A busy
        // player may finish an animation a frame later than the repeat timer.
        public function tick(volume:int):void {
            if (!repeating || --frames > 0) return;
            if (repeating.group == "movement" && (hud.maps.busy || heldPlayer.busy)) return;
            frames = 7;
            perform(repeating, volume);
        }

        public function input(action:String, volume:int, code:uint = 0, destination:int = -1):void {
            if (detail) {
                detail.input(action, destination);
                return;
            }
            if (action == "ui.back") {
                if (!state.shop) hud.closeMenus();
                else if (state.mapPath == "shop") state.shop.clickExit();
                else if (state.mapPath == "shop/buy" || state.mapPath == "shop/sell") state.shop.back();
                else state.shop.cancel();
                return;
            }
            var entry:Object = entries[action];
            if (!hud.maps || !hud.maps.player) return;
            if (action == "overworld.mapName") {
                scanner.announceMapName();
                return;
            }
            if (action == "overworld.stop") {
                cursor.stopTravel();
                return;
            }
            release();
            if (code && (entry.group == "movement" || entry.move == "step" || entry.move == "ignore")) {
                heldKey = code;
                heldPlayer = hud.maps.player;
                repeating = entry;
                frames = 15;
            }
            perform(entry, volume);
        }

        private function perform(entry:Object, volume:int):void {
            var map:Object = hud.maps;
            if (entry.group == "scanner" || entry.id == "cursor.toScanner") {
                scanner.input(entry);
                return;
            }
            if (entry.group == "cursor") {
                cursor.input(entry, scanner);
                return;
            }
            if (entry.menu) {
                hud[entry.open]();
                return;
            }
            // Use the native map handler directly. Never forward a rebound chord
            // to the stage or leave a direction pressed across a modal change.
            var code:uint = entry.gameKey;
            var player:Object = map.player;
            if (entry.id == "overworld.interact" && state.allowsMovement &&
                !map.busy && !player.busy && !map.moveMap) {
                var name:String = scanner.interactionName(player.facingTile(), player.facing);
                if (name) speak(locale.format("interacting", name), true);
            }
            var walking:Boolean = entry.group == "movement" && !map.busy && !player.busy;
            var x:int = player.X;
            var y:int = player.Y;
            try {
                map.keyDown(new KeyboardEvent(KeyboardEvent.KEY_DOWN, true, false, 0, code));
            } finally {
                map.keyUp(new KeyboardEvent(KeyboardEvent.KEY_UP, true, false, 0, code));
            }
            // The game changes coordinates immediately on success. Use its
            // result so equipment and directional restrictions apply too.
            if (walking && map.player == player && player.X == x && player.Y == y) {
                footsteps.bump(volume, entry.dx);
            }
        }
    }
}
