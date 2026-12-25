package {
    import flash.display.MovieClip;
    import flash.system.ApplicationDomain;

    public class StatsPage {
        // RESISTANCE_NAMES is in tooltip order, not Status.RESISTANCE order.
        public static const STATUS_KEYS:Array = ["burn","stun","freeze","poison","syphon","curse","stagger","wet","weight","weak","dispel","death"];
        private var hud:MovieClip;
        private var locale:Localization;
        private var speak:Function;
        private var sounds:InterfaceSounds;
        private var selector:CharacterSelector;
        private var strings:Object;
        private var elements:Array;
        private var status:Object;
        private var player:Object;
        private var rows:Array;
        private var index:int;

        public function StatsPage(domain:ApplicationDomain, language:Localization, announce:Function, cues:InterfaceSounds) {
            locale = language;
            speak = announce;
            sounds = cues;
            selector = new CharacterSelector(domain);
            strings = domain.getDefinition("text.SetStrings");
            elements = domain.getDefinition("Element").ELEMENTS;
            status = domain.getDefinition("Status");
        }

        public function update(next:MovieClip, restore:Boolean):void {
            if (!next) {
                hud = null;
                player = null;
                rows = null;
                return;
            }
            var selected:Object = next.statsMenu.visible ? next.prevPlayer : null;
            if (next == hud && selected == player && !restore) return;
            var opening:Boolean = next != hud;
            if (opening || selected != player) index = 0;
            hud = next;
            player = selected;
            if (player) buildStats();
            else rows = selector.choices();
            MenuDriver.announceItem(locale, speak, rows, index, opening ? locale.pageName("overworld.stats") + ", " : "");
        }

        private function line(id:String, label:String, value:String = ""):void {
            rows.push({id:id, role:"text", label:label, value:value});
        }

        private function buildStats():void {
            rows = [];
            var menu:Object = strings.getMenusFile();
            var view:Object = hud.statsMenu;
            line("name", strings.getPlayerName(player.playerNo - 1), menu.level + " " + player.level);
            line("exp", menu.EXP, player.EXP + "/" + player.EXPnext);
            line("ap", menu.AP, String(player.AP));
            for each (var stat:String in ["HP", "attack", "magicAttack", "defence", "magicDefence", "accuracy", "evade"]) {
                var value:String = stat == "HP" ? player.getHp() : view[stat].text;
                line(stat, stat == "HP" ? menu.HP : strings.getStatString(stat),
                     value + ", " + menu.statFormulaShort + " " + view[stat + "f"].text);
            }
            for each (var element:String in elements)
                line(element, menu.elementalResistance + " " + strings.getElementString(element), view[element].text || "0%");
            for (var i:int = 0; i < STATUS_KEYS.length; i++)
                line(STATUS_KEYS[i], menu.statusResistance + " " + status.resistanceNames[i], view[STATUS_KEYS[i]].text || "0%");
        }

        public function actions():Array {
            return ["mod.open","ui.back","ui.read","ui.up","ui.down","ui.first","ui.last","ui.previous","ui.next","ui.activate"];
        }

        public function inspect():Object {
            return {screen:player ? "overworld.stats.details" : "overworld.stats", items:rows, focused:index, actions:actions()};
        }

        public function input(action:String, destination:int = -1):void {
            if (action == "ui.back") {
                hud.closeMenus();
            } else if (action == "ui.activate") {
                if (player) MenuDriver.announceItem(locale, speak, rows, index);
                else hud.selectPlayer(rows[index].number);
            } else {
                var previous:int = index;
                index = MenuDriver.move(action, index, rows.length, destination);
                if (index != previous) sounds.play("selection");
                if (index != previous || MenuDriver.shouldRead(action, rows.length))
                    MenuDriver.announceItem(locale, speak, rows, index);
            }
        }
    }
}
