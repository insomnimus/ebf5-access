package {
    import flash.display.MovieClip;
    import flash.system.ApplicationDomain;
    import flash.events.KeyboardEvent;
    import flash.text.StaticText;

    public class Overworld {
        private var hud:MovieClip;
        private var state:GameState;
        private var shop:ShopPage;
        private var locale:Localization;
        private var speak:Function;
        private var cursor:MapCursor;
        private var scanner:MapScanner;
        private var targetScanner:Boolean;
        private var footsteps:Footsteps;
        private var entries:Object = {};
        private var pages:Object = {};
        private var shortcuts:Array = ["mod.open"];
        private var page:Object;
        private var gallery:MovieClip;
        private var paintingLabel:String;
        private var treasure:TreasurePage;
        private var info:InfoPage;
        private var inventory:ItemsPage;
        private var stats:StatsPage;
        private var skills:SkillsPage;
        private var summons:SummonsPage;
        private var party:PartyPage;
        private var equips:EquipsPage;
        private var saves:SavePage;
        private var forge:ForgePage;
        private var worldMap:WorldMapPage;
        private var detail:Object;
        private var repeating:Object;
        private var heldKey:uint;
        private var heldPlayer:Object;
        private var attempted:Boolean;
        private var bumped:Boolean;
        private var keyRepeating:Boolean;
        private var pendingBump:Boolean;
        private var frames:int;

        public function Overworld(language:Localization, announce:Function, sounds:Footsteps, pointer:MapCursor, reader:MapScanner,
                                  domain:ApplicationDomain, cues:InterfaceSounds, buffers:ItemBuffers) {
            shop = new ShopPage(domain, language, announce, cues, buffers);
            treasure = new TreasurePage(language, announce, cues, buffers);
            info = new InfoPage(domain, language, announce, cues, buffers, reader.worldLabels);
            inventory = new ItemsPage(domain, language, announce, cues, buffers);
            stats = new StatsPage(domain, language, announce, cues, buffers);
            skills = new SkillsPage(domain, language, announce, cues, buffers);
            summons = new SummonsPage(domain, language, announce, cues, buffers);
            party = new PartyPage(domain, language, announce, cues, buffers);
            equips = new EquipsPage(domain, language, announce, cues, buffers);
            saves = new SavePage(language, announce, cues);
            forge = new ForgePage(domain, language, announce, cues, buffers);
            scanner = reader;
            worldMap = new WorldMapPage(domain, language, announce, reader);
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
        public function get mode():String {
            if (detail == worldMap) return "worldMap";
            return state.mapRoot ? "menus" : "overworld";
        }

        public function get treasureOpen():Boolean { return detail == treasure; }

        public function update(next:GameState, restore:Boolean, loaded:Boolean = false):void {
            var old:Object = page;
            state = next;
            hud = state.hud;
            var map:Object = state.allowsMovement ? hud.maps : null;
            if (repeating && (!map || map.player != heldPlayer)) release();
            cursor.update(map);
            scanner.update(map, false, !loaded);
            cursor.checkArrival(scanner);
            page = hud ? pages[state.mapRoot] : null;
            var painting:MovieClip = state.mapRoot == "gallery" ? hud.gallery : null;
            if (painting && (painting != gallery || restore)) {
                paintingLabel = locale.text("tile.painting");
                for (var i:int = 0; i < painting.numChildren; i++) {
                    var caption:StaticText = painting.getChildAt(i) as StaticText;
                    if (caption && caption.visible && caption.text) paintingLabel += ". " + caption.text;
                }
                speak(paintingLabel, true);
            }
            gallery = painting;
            detail = state.shop ? shop : state.mapRoot == "treasure" ? treasure : !page ? null : page.menu == "items" ? inventory :
                     page.menu == "minimap" ? worldMap :
                     page.menu == "goals" ? info : page.menu == "stats" ? stats : page.menu == "equips" ? equips :
                     page.menu == "players" ? party : state.mapPath == "summons" ? summons :
                     page.menu == "skills" ? skills : page.menu == "forge" ? forge : page.menu == "save" ? saves : null;
            if (detail != party) party.leave(state);
            worldMap.update(detail == worldMap ? hud : null, restore);
            info.update(detail == info ? state : null, restore);
            skills.update(detail == skills ? state : null, restore);
            summons.update(detail == summons ? state : null, restore);
            saves.update(detail == saves ? state : null, restore);
            equips.update(detail == equips ? state : null, restore);
            inventory.update(detail == inventory ? state : null, restore);
            forge.update(detail == forge ? state : null, restore);
            stats.update(detail == stats ? state : null, restore);
            treasure.update(treasureOpen ? hud.treasurebox : null, restore, state.textbox != null);
            shop.update(detail == shop ? state : null, restore);
            if (detail == party) party.update(state, restore);
            if (!detail && page && (page != old || restore)) speak(locale.pageName(page.id), true);
        }

        public function actions():Array {
            if (detail) return detail.actions();
            if (state.mapRoot) return ["mod.open", "ui.back"];
            return shortcuts;
        }

        public function inspect():Object {
            if (detail) return detail.inspect();
            if (gallery) return {screen:state.screen, focused:0, actions:actions(),
                items:[{id:"painting", role:"text", label:paintingLabel, value:""}]};
            var items:Array = [];
            if (page) items.push({id:page.id, role:"text", label:locale.pageName(page.id), value:""});
            return {screen:page ? page.id : "overworld", items:items,
                    focused:page ? 0 : -1, actions:actions()};
        }

        public function keyRepeated(code:uint):void {
            if (code == heldKey) keyRepeating = true;
        }

        public function release(code:uint = 0):void {
            if (!code || code == heldKey) {
                if (code && pendingBump) cursor.announceFront(scanner, "frontBump");
                if (code && attempted) cursor.announceFront(scanner, "frontStop");
                keyRepeating = pendingBump = false;
                attempted = bumped = false;
                repeating = heldPlayer = null;
                heldKey = 0;
            }
        }

        public function handlesRepeat(action:String):Boolean {
            var entry:Object = entries[action];
            return entry && (entry.group == "movement" || entry.group == "cursor" || entry.group == "customLabels");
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
                if (action == "ui.back" && !hud.currentMenu && party.inShortcut)
                    hud.openPlayersMenu();
                return;
            }
            if (action == "ui.back") {
                if (gallery) hud.maps.clearText();
                else hud.closeMenus();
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
            // Named actions represent a tap without a separate key-up event.
            if (!code && attempted) {
                cursor.announceFront(scanner, "frontStop");
                attempted = false;
            }
        }

        internal static function tap(map:Object, code:uint):void {
            try {
                map.keyDown(new KeyboardEvent(KeyboardEvent.KEY_DOWN, true, false, 0, code));
            } finally {
                map.keyUp(new KeyboardEvent(KeyboardEvent.KEY_UP, true, false, 0, code));
            }
        }

        private function perform(entry:Object, volume:int):void {
            var map:Object = hud.maps;
            if (entry.group == "cursor" || entry.group == "scanner" || entry.id == "overworld.interactTarget") {
                if (entry.group) targetScanner = entry.group == "scanner";
                if (targetScanner || entry.id == "cursor.toScanner") scanner.input(entry);
                else cursor.input(entry, scanner);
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
            tap(map, code);
            // The game changes coordinates immediately on success. Use its
            // result so equipment and directional restrictions apply too.
            if (!walking || map.player != player) return;
            attempted = true;
            if (player.X == x && player.Y == y) {
                footsteps.bump(volume, entry.dx);
                // OS key repeats can interrupt screen reader speech even when
                // the game ignores them. Wait for key-up in that case.
                if (!bumped) {
                    pendingBump = keyRepeating;
                    if (!pendingBump) cursor.announceFront(scanner, "frontBump");
                }
                bumped = true;
            } else {
                pendingBump = bumped = false;
                cursor.announceFront(scanner, "frontStep");
            }
        }
    }
}
