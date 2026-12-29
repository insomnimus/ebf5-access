package {
    import flash.display.MovieClip;
    import flash.system.ApplicationDomain;

    public class PartyPage {
        private var game:Object;
        private var strings:Object;
        private var mapMenu:Object;
        private var empty:Object;
        private var hud:MovieClip;
        private var locale:Localization;
        private var speak:Function;
        private var sounds:InterfaceSounds;
        private var buffers:ItemBuffers;
        private var drag:SwappingMenuDrag;
        private var members:Array;
        private var rows:Array;
        private var slot:int;
        private var card:int = -1;
        private var shortcut:String;

        public function PartyPage(domain:ApplicationDomain, language:Localization, announce:Function,
                                  cues:InterfaceSounds, reader:ItemBuffers) {
            game = domain.getDefinition("Game");
            mapMenu = domain.getDefinition("MapMenu");
            strings = domain.getDefinition("text.SetStrings");
            empty = domain.getDefinition("Equips").empty;
            locale = language;
            speak = announce;
            sounds = cues;
            buffers = reader;
            drag = new SwappingMenuDrag(language, announce);
        }

        public function get inShortcut():Boolean { return shortcut != null; }

        public function leave(state:GameState):void {
            if (!hud) return;
            if (rows) buffers.clear();
            rows = null;
            drag.reset();
            if (inShortcut && state.hud == hud && state.mapRoot == shortcut) return;
            shortcut = null;
            hud = null;
            members = null;
        }

        public function update(state:GameState, restore:Boolean):void {
            var party:Array = game.party;
            var changed:Boolean = !members || members.length != party.length;
            for (var i:int = 0; !changed && i < party.length; i++)
                changed = members[i] != party[i];
            if (rows && hud == state.hud && !restore && !changed) return;
            if (hud != state.hud || changed) {
                slot = 0;
                card = -1;
            }
            hud = state.hud;
            shortcut = null;
            drag.reset();
            rebuild();
            focus();
        }

        private function rebuild():void {
            members = game.party.concat();
            rows = [];
            var menu:Object = strings.getMenusFile();
            if (card >= 0) {
                for each (var id:String in ["stats","skills","equips","items"])
                    rows.push({id:id, role:"button", value:"",
                        label:id == "items" ? menu.itemMenu1 : locale.pageName("overworld." + id)});
                return;
            }
            for each (var player:Object in members) {
                rows.push({id:"player" + player.playerNo, role:"choice", draggable:members.length > 1,
                    section:rows.length < 3 ? locale.text("party.active") : menu.backup,
                    label:strings.getPlayerName(player.playerNo - 1),
                    value:menu.level + " " + player.level + ", " + menu.HP + " " + (player.getHpPercent() - 1) + "%"});
            }
        }

        private function details():void {
            buffers.clear();
            var player:Object = members[slot];
            var menu:Object = strings.getMenusFile();
            buffers.add(locale.text("details"), [
                strings.getPlayerName(player.playerNo - 1) + " " + menu.level + " " + player.level,
                menu.HP + " " + player.getHp(),
                menu.EXP + " " + player.getExp() + ", " + (player.getExpPercent() - 1) + "%",
                menu.limit + " " + (player.getLimitPercent() - 1) + "%"
            ]);
            var gear:Array = [];
            for (var i:int = 1; i < EquipsPage.SLOTS.length; i++) {
                var key:String = EquipsPage.SLOTS[i];
                var item:Object = player[key];
                var label:String = i < 4 ? locale.text(key) : menu.flair + " " + (i - 3);
                gear.push(label + ", " + (item == empty ? menu.save8 : item.name + ", " + buffers.equipment.level(item)));
            }
            buffers.add(locale.pageName("overworld.equips"), gear);
            for (i = 1; i < EquipsPage.SLOTS.length; i++) {
                item = player[EquipsPage.SLOTS[i]];
                if (item != empty) buffers.addItem(item, gear[i - 1]);
            }
        }

        private function get index():int { return card >= 0 ? card : slot; }

        private function focus(previous:int = -1):void {
            var prefix:String = "";
            if (previous < 0 || card < 0) details();
            if (card >= 0) {
                if (previous < 0) prefix = strings.getPlayerName(members[slot].playerNo - 1) + ", ";
            } else if (previous < 0 || rows[previous].section != rows[slot].section) {
                prefix = rows[slot].section + ", ";
            }
            MenuDriver.announceItem(locale, speak, rows, index, prefix);
        }

        public function actions():Array {
            var result:Array = ["mod.open","ui.back","ui.read","ui.up","ui.down","ui.first","ui.last",
                                "ui.previous","ui.next","ui.activate"];
            if (card < 0 && members.length > 1) result.push("ui.drag");
            if (drag.active) result.push("ui.left","ui.right");
            return result;
        }

        public function inspect():Object {
            return {screen:card >= 0 ? "overworld.party.card" : "overworld.party", items:rows,
                    dragging:drag.active, focused:drag.active ? drag.position : index, actions:actions()};
        }

        private function reorder():void {
            // Native cardMove reads mouse coordinates. Use the keyboard destination.
            var party:Array = game.party;
            drag.applyTo(party);
            mapMenu.tipCompleteFlag[7] = true;
            hud.initPlayerMenu();
            hud.updatePlayerBars();
            hud.maps.player.player = party[0].playerNo;
            hud.maps.player.skin();
            rebuild();
        }

        public function input(action:String, destination:int = -1):void {
            if (drag.active) {
                drag.input(action, reorder);
                if (!drag.active) {
                    slot = drag.position;
                    details();
                }
            } else if (action == "ui.drag") {
                drag.pick(rows, slot);
            } else if (action == "ui.back" && card < 0) {
                hud.closeMenus();
            } else if (action == "ui.activate" && card >= 0) {
                shortcut = rows[card].id;
                switch (shortcut) {
                    case "stats": hud.cardStats(slot + 1); break;
                    case "skills": hud.cardSkills(slot + 1); break;
                    case "equips": hud.cardEquips(slot + 1); break;
                    case "items": hud.cardFood(); break;
                }
            } else if (action == "ui.activate" || action == "ui.back") {
                card = card < 0 ? 0 : -1;
                sounds.play(card < 0 ? "menuClose" : "menuOpen");
                rebuild();
                focus();
            } else {
                var old:int = index;
                var to:int = MenuDriver.move(action, old, rows.length, destination);
                if (to != old) {
                    if (card < 0) slot = to;
                    else card = to;
                    sounds.play("selection");
                    focus(old);
                } else if (action == "ui.read") focus();
            }
        }
    }
}
