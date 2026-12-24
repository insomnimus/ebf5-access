package {
    import flash.display.MovieClip;
    import flash.events.KeyboardEvent;

    public class Overworld {
        private var hud:MovieClip;
        private var locale:Localization;
        private var speak:Function;
        private var footsteps:Footsteps;
        private var entries:Object = {};
        private var pages:Object = {};
        private var shortcuts:Array = ["mod.open"];
        private var page:Object;

        public function Overworld(language:Localization, announce:Function, sounds:Footsteps) {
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
        public function get mode():String { return hud.currentMenu ? "menus" : "overworld"; }

        public function update(next:MovieClip, restore:Boolean):void {
            var old:Object = page;
            hud = next;
            page = hud ? pages[hud.currentMenu] : null;
            if (page && (page != old || restore)) speak(locale.pageName(page.id), true);
        }

        public function actions():Array {
            if (hud.currentMenu) return ["mod.open", "ui.back"];
            if (hud.gallery || hud.treasurebox.visible) return ["mod.open", "overworld.interact"];
            return shortcuts;
        }

        public function inspect():Object {
            var items:Array = [];
            if (page) items.push({id:page.id, role:"text", label:locale.pageName(page.id), value:""});
            return {screen:page ? page.id : "overworld", items:items,
                    focused:page ? 0 : -1, actions:actions()};
        }

        public function input(action:String, volume:int):void {
            if (action == "ui.back") {
                hud.closeMenus();
                return;
            }
            var entry:Object = entries[action];
            var map:Object = hud.maps;
            if (!map || !map.player) return;
            if (entry.menu) {
                hud[entry.open]();
                return;
            }
            // Use the native map handler directly. Never forward a rebound chord
            // to the stage or leave a direction pressed across a modal change.
            var code:uint = entry.gameKey;
            var player:Object = map.player;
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
                footsteps.bump(volume);
            }
        }
    }
}
