package {
    import flash.display.MovieClip;
    import flash.system.ApplicationDomain;

    public class EquipsPage {
        // Global.pos is one-based and follows this same slot order.
        internal static const SLOTS:Array = ["name","weapon","hat","armor","flair1","flair2","flair3"];
        // BattleMenu interleaves each piece of gear with a flair.
        private static const POSITIONS:Array = [-1,0,2,4,1,3,5];
        private var battle:Object;
        private var hud:MovieClip;
        private var locale:Localization;
        private var speak:Function;
        private var sounds:InterfaceSounds;
        private var buffers:ItemBuffers;
        private var selector:CharacterSelector;
        private var gui:Object;
        private var global:Object;
        private var empty:Object;
        private var strings:Object;
        private var equipment:EquipmentDetails;
        private var player:Object;
        private var slot:int;
        private var icons:Array;
        private var choices:Array;
        private var rows:Array;
        private var index:int;

        public function EquipsPage(domain:ApplicationDomain, language:Localization, announce:Function,
                                   cues:InterfaceSounds, reader:ItemBuffers, inCombat:Boolean = false) {
            locale = language;
            speak = announce;
            sounds = cues;
            buffers = reader;
            if (inCombat) battle = domain.getDefinition("Battle");
            else selector = new CharacterSelector(domain);
            gui = domain.getDefinition("GUI");
            global = domain.getDefinition("Global");
            empty = domain.getDefinition("Equips").empty;
            strings = domain.getDefinition("text.SetStrings");
            equipment = reader.equipment;
        }

        public function update(state:GameState, restore:Boolean):void {
            var next:MovieClip = state ? (battle ? state.battle : state.hud) : null;
            if (!next) {
                if (hud) buffers.clear();
                hud = null;
                player = null;
                rows = choices = icons = null;
                slot = 0;
                return;
            }
            var selected:Object = battle ? battle.currentPlayer : state.mapPath != "equips" ? next.prevPlayer : null;
            var picking:Boolean = battle ? next.currentMenu == "equip2" : selected && state.mapPath == "equips/list/equip";
            var changed:Boolean = next != hud || selected != player || picking != (choices != null) ||
                                  (selected && icons != gui.activeIcons);
            if (!changed && !restore) return;
            var opening:Boolean = !hud;
            if (selected != player) slot = 0;
            hud = next;
            player = selected;
            icons = gui.activeIcons;
            choices = null;
            if (!player) {
                rows = selector.choices();
                if (changed) index = 0;
            } else if (picking) {
                slot = battle ? POSITIONS.indexOf(hud.equipPos) : global.pos;
                choices = [];
                rows = [];
                for each (var icon:Object in icons) {
                    if (!available(icon)) continue;
                    choices.push(icon.data);
                    rows.push({id:icon.data.SID, role:"choice", label:icon.data.name, value:equipment.level(icon.data)});
                }
                if (changed) index = 0;
            } else {
                rows = [{id:"name", role:"text", label:strings.getPlayerName(player.playerNo - 1), value:""}];
                for (var i:int = 1; i < SLOTS.length; i++) {
                    var label:String = i < 4 ? locale.text(SLOTS[i]) : strings.getMenusFile().flair + " " + (i - 3);
                    rows.push({id:SLOTS[i], role:"choice", label:label, value:nameOf(worn(i))});
                }
                if (battle) rows.push({id:"confirm", role:"button", label:strings.getMenusFile().confirm,
                                       value:"", disabled:!hud.equipFlag});
                index = slot;
            }
            focus(opening ? locale.pageName("overworld.equips") + ", " : "");
        }

        private function available(icon:Object):Boolean {
            if (battle) return icon && !icon.disabled && (icon.parent == hud.equipMenu2 || icon.parent == hud.equipMenu3);
            return icon && !icon.disabled && (icon.parent == hud.equipList || icon.parent == hud.equipList2);
        }

        private function worn(i:int):Object {
            if (battle && hud.newEquips[POSITIONS[i]]) return hud.newEquips[POSITIONS[i]];
            return player[SLOTS[i]];
        }

        private function openSlot():void {
            if (battle) hud.equipPos = POSITIONS[slot];
            else global.pos = slot;
            hud.selectEquip(worn(slot));
            for each (var icon:Object in gui.activeIcons)
                if (available(icon)) return;

            // Keep the existing slot and its buffer when the native list has only disabled icons.
            hud.cancelEquipSelection();
            icons = gui.activeIcons;
            speak(locale.text("noEquip"), true);
        }

        private function nameOf(item:Object):String {
            return item == empty ? strings.getMenusFile().save8 : item.name;
        }

        private function focus(prefix:String = ""):void {
            buffers.clear();
            if (!rows.length) {
                speak(locale.text("noEquip"), true);
                return;
            }
            if (choices) {
                var candidate:Object = choices[index];
                var current:Object = worn(slot);
                buffers.addItem(candidate);
                buffers.addItem(current, strings.getMenusFile().equips3 + " " + nameOf(current));
                var changes:Array = [];
                if (!battle) hud.showStats(candidate);
                for each (var stat:String in equipment.stats) {
                    var delta:String = battle ? statChange(stat, candidate) : hud.equipsMenu[stat + "2"].text;
                    if (delta) changes.push(equipment.statName(stat) + " " + delta);
                }
                changes = changes.concat(equipment.resistanceChanges(current, candidate));
                buffers.add(locale.text("statChanges"), changes.length ? changes : [locale.text("noChanges")]);
            } else if (player && slot && slot < SLOTS.length) {
                current = worn(slot);
                buffers.addItem(current, nameOf(current));
            }
            MenuDriver.announceItem(locale, speak, rows, index, prefix);
        }

        // Mirror Target.getStat and Player.getEquipsStat without changing live gear.
        private function statChange(stat:String, candidate:Object):String {
            var base:Number = player[stat] * player.buffs[stat] / 100 * player.bonus[stat] / 100;
            var before:int = 100;
            var after:int = 100;
            for (var i:int = 1; i < SLOTS.length; i++) {
                var item:Object = worn(i);
                before += item.getStat(stat);
                after += (i == slot ? candidate : item).getStat(stat);
            }
            var delta:int = Math.floor(base * (after / 100)) - Math.floor(base * (before / 100));
            return delta > 0 ? "+" + delta : delta ? String(delta) : "";
        }

        public function actions():Array {
            var result:Array = ["mod.open","ui.back","ui.read","ui.up","ui.down","ui.first","ui.last","ui.previous","ui.next","ui.activate"];
            if (slot && slot < SLOTS.length) result.push("ui.remove");
            return result;
        }

        public function inspect():Object {
            return {screen:(battle ? "combat.equips" : "overworld.equips") + (choices ? ".choices" : player ? ".slots" : ""),
                    items:rows, focused:rows.length ? index : -1, actions:actions()};
        }

        public function input(action:String, destination:int = -1):void {
            if (action == "ui.back") {
                if (choices) hud.cancelEquipSelection();
                else if (battle) hud.openRecentMenu();
                else hud.closeMenus();
            } else if (action == "ui.remove") {
                if (slot < 4) speak(locale.text(["","needWeapon","needHat","needArmor"][slot]), true);
                else if (worn(slot) == empty) speak(nameOf(empty), true);
                else {
                    if (!battle) global.pos = slot;
                    else if (!choices) {
                        // removeFlair expects to return from the native flair picker.
                        hud.equipPos = POSITIONS[slot];
                        hud.selectEquip(worn(slot));
                    }
                    hud.removeFlair();
                }
            } else if (action == "ui.activate") {
                if (!player) hud.selectPlayer(rows[index].number);
                else if (battle && !choices && slot == SLOTS.length) {
                    if (hud.equipFlag) hud.acceptEquips();
                    else speak(locale.text("combat.unavailable"), true);
                }
                else if (choices && choices.length) hud.selectEquip2(choices[index]);
                else if (slot && !choices) openSlot();
                else focus();
            } else if (rows.length) {
                var previous:int = index;
                index = MenuDriver.move(action, index, rows.length, destination);
                if (index != previous) {
                    if (player && !choices) slot = index;
                    sounds.play("selection");
                    focus();
                } else if (MenuDriver.shouldRead(action, rows.length))
                    MenuDriver.announceItem(locale, speak, rows, index);
            } else if (MenuDriver.shouldRead(action, rows.length)) focus();
        }
    }
}
