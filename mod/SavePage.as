package {
    import flash.display.MovieClip;

    public class SavePage {
        // MapData.areaNo is the frame displayed by SaveSlot.area.
        private static const AREAS:Array = [
            null, null, "HOPE_HARBOR", "WILD_TROPICS", "GRAND_GALLERY", "ICE_CAVE",
            "THE_WASTELANDS", "IRON_FORTRESS", "GREENWOOD_VILLAGE", "MYSTIC_WOODS",
            "FORGOTTEN_RUINS", "RAINBOW_RIVER", "FROZEN_VALLEY", "REDPINE_TOWN",
            "THE_RAPTURE", "LAVA_LAKE", "UNKNOWN_LOCATION", "WARP_ZONE", "GLITCH_ZONE",
            "FREEZEFLAME_DUNGEON", "MINESHAFT_MAZE", "DEATHLY_HOLLOWS", "CRYSTAL_CAVERNS",
            "TEMPLE_OF_TRIALS", null, "GLITCH_ZONE_2", "WORMHOLE", null, null, null,
            "THE_SEA", "DATA_BUNKER", "BATTLE_ARENA", "LIBRARY"
        ];
        private var locale:Localization;
        private var speak:Function;
        private var sounds:InterfaceSounds;
        private var hud:MovieClip;
        private var menu:MovieClip;
        private var slots:Array;
        private var rows:Array;
        private var prompt:MainMenuItems;
        private var screen:String;
        private var index:int;
        private var selected:int;
        private var saving:Boolean;

        public function SavePage(language:Localization, announce:Function, cues:InterfaceSounds) {
            locale = language;
            speak = announce;
            sounds = cues;
        }

        public static function slotLabel(slot:MovieClip, locale:Localization):String {
            var title:String = slot.title.text + ", ";
            if (slot.currentFrame == 2) return title + slot.txt4.text;
            var area:String = locale.mapName(AREAS[slot.area.currentFrame] || "UNKNOWN_LOCATION");
            return title + area + ", " + slot.txt1.text + " " + slot.time.text
                + ", " + slot.txt2.text + " " + slot.levels.text;
        }

        public function update(state:GameState, restore:Boolean):void {
            var next:MovieClip = state ? state.hud : null;
            if (!next) {
                if (!hud) return;
                hud = menu = null;
                rows = slots = null;
                prompt = null;
                screen = null;
                saving = false;
                return;
            }
            var opening:Boolean = next != hud;
            hud = next;
            menu = hud.saveMenu.saves;
            if (opening) selected = 0;
            // Wrapper saves replace the slots only after saveConfirmed.
            if (menu.currentFrame == 2) {
                if (screen == "overworld.save.saving") return;
                screen = "overworld.save.saving";
                rows = [];
                index = -1;
                return;
            }
            var dialog:MovieClip = state.saveDialog;
            var changed:Boolean = slots != menu.slots;
            if (!restore && !changed && (prompt ? prompt.dialog : null) == dialog) return;
            slots = menu.slots;
            if (dialog) {
                selected = menu.selectedSave - 1;
                screen = dialog == menu.confirmMenu ? "overworld.save.overwrite" : "overworld.save.delete";
                prompt = new MainMenuItems(locale);
                prompt.dialog = dialog;
                prompt.confirmation(dialog, screen);
                rows = prompt.items;
                index = 0;
                MenuDriver.announceItem(locale, speak, rows, index, prompt.question + " ");
            } else {
                prompt = null;
                showSlots(opening);
            }
        }

        private function showSlots(opening:Boolean):void {
            screen = "overworld.save";
            rows = [];
            for each (var slot:MovieClip in slots) {
                rows.push({id:"slot." + slot.ID, role:"text", label:slotLabel(slot, locale),
                           value:"", disabled:slot.ID == 8});
            }
            index = selected;
            if (saving) {
                saving = false;
                var success:Boolean = slots[index].currentFrame != 2;
                if (success) hud.closeMenus();
                speak(locale.text(success ? "saved" : "cannotSave"), false);
            } else {
                MenuDriver.announceItem(locale, speak, rows, index, opening ? locale.pageName(screen) + ", " : "");
            }
        }

        public function actions():Array {
            if (!rows.length) return ["mod.open"];
            return ["mod.open", "ui.up", "ui.down", "ui.previous", "ui.next", "ui.first",
                    "ui.last", "ui.read", "ui.back", "ui.activate"];
        }

        public function inspect():Object {
            return {screen:screen, items:rows, focused:index, actions:actions()};
        }

        public function input(action:String, destination:int):void {
            if (action != "ui.activate" && action != "ui.back") {
                var next:int = MenuDriver.move(action, index, rows.length, destination);
                if (next == index && !MenuDriver.shouldRead(action, rows.length)) return;
                if (next != index) sounds.play("selection");
                index = next;
                if (screen == "overworld.save") selected = index;
                MenuDriver.announceItem(locale, speak, rows, index);
                return;
            }
            var id:String = action == "ui.back" ? "cancel" : rows[index].id;
            if (prompt) {
                if (id == "confirm" && prompt.dialog == menu.confirmMenu) save(true);
                else MenuDriver.click(prompt.targets[id]);
            } else if (id == "cancel") hud.closeMenus();
            else if (rows[index].disabled) MenuDriver.announceItem(locale, speak, rows, index);
            else if (slots[selected].currentFrame == 2) save(false);
            else if (menu.canSave()) menu.selectFile(selected + 1, true);
            else speak(locale.text("cannotSave"), true);
        }

        private function save(overwrite:Boolean):void {
            if (selected == 7 || !menu.canSave()) {
                speak(locale.text("cannotSave"), true);
                return;
            }
            saving = true;
            speak(locale.text("saving"), true);
            if (overwrite) menu.overwrite(true);
            else menu.selectFile(selected + 1, false);
        }
    }
}
