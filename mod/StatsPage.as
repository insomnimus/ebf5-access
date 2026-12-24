package {
    import flash.display.MovieClip;
    import flash.system.ApplicationDomain;

    public class StatsPage {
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
        private var character:int;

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
            if (opening) character = 0;
            if (opening || selected != player) index = selected ? 0 : character;
            hud = next;
            player = selected;
            rows = selector.choices();
            if (player) {
                for (var i:int = 0; i < rows.length; i++)
                    if (rows[i].number == player.playerNo) character = i;
                buildStats();
            }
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
            // RESISTANCE_NAMES is in tooltip order, not Status.RESISTANCE order.
            var keys:Array = ["burn","stun","freeze","poison","syphon","curse","stagger","wet","weight","weak","dispel","death"];
            for (var i:int = 0; i < keys.length; i++)
                line(keys[i], menu.statusResistance + " " + status.resistanceNames[i], view[keys[i]].text || "0%");
        }

        public function actions():Array {
            return ["mod.open","ui.back","ui.read","ui.up","ui.down","ui.first","ui.last","ui.previous","ui.next","ui.activate"];
        }

        public function inspect():Object {
            return {screen:player ? "overworld.stats.details" : "overworld.stats", items:rows, focused:index, actions:actions()};
        }

        public function input(action:String):void {
            if (action == "ui.back") {
                if (!player) hud.closeMenus();
                else {
                    hud.removePlayer();
                    hud.statsMenu.visible = false;
                }
            } else if (action == "ui.activate") {
                if (player) MenuDriver.announceItem(locale, speak, rows, index);
                else hud.selectPlayer(rows[index].number);
            } else {
                var previous:int = index;
                index = MenuDriver.move(action, index, rows.length);
                if (index != previous) sounds.play("selection");
                if (index != previous || action == "ui.read") MenuDriver.announceItem(locale, speak, rows, index);
            }
        }
    }
}
