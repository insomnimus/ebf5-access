package {
    import flash.display.MovieClip;
    import flash.system.ApplicationDomain;

    public class EquipsPage {
        // Global.pos is one-based and follows this same slot order.
        private static const SLOTS:Array = ["name","weapon","hat","armor","flair1","flair2","flair3"];
        private var hud:MovieClip;
        private var locale:Localization;
        private var speak:Function;
        private var sounds:InterfaceSounds;
        private var buffers:Buffers;
        private var selector:CharacterSelector;
        private var gui:Object;
        private var global:Object;
        private var empty:Object;
        private var strings:Object;
        private var stats:Array;
        private var elements:Array;
        private var status:Object;
        private var player:Object;
        private var slot:int;
        private var icons:Array;
        private var choices:Array;
        private var rows:Array;
        private var index:int;

        public function EquipsPage(domain:ApplicationDomain, language:Localization, announce:Function,
                                   cues:InterfaceSounds, reader:Buffers) {
            locale = language;
            speak = announce;
            sounds = cues;
            buffers = reader;
            selector = new CharacterSelector(domain);
            gui = domain.getDefinition("GUI");
            global = domain.getDefinition("Global");
            empty = domain.getDefinition("Equips").empty;
            strings = domain.getDefinition("text.SetStrings");
            stats = domain.getDefinition("Stats").STATS;
            elements = domain.getDefinition("Element").ELEMENTS;
            status = domain.getDefinition("Status");
        }

        public function update(next:MovieClip, restore:Boolean):void {
            if (!next) {
                if (hud) buffers.clear();
                hud = null;
                player = null;
                rows = choices = icons = null;
                slot = 0;
                return;
            }
            var selected:Object = next.equipsMenu.visible ? next.prevPlayer : null;
            var picking:Boolean = selected && (next.equipList.visible || next.equipList2.visible);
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
                slot = global.pos;
                choices = [];
                rows = [];
                for each (var icon:Object in icons) {
                    if (!available(icon)) continue;
                    choices.push(icon.data);
                    rows.push({id:icon.data.SID, role:"choice", label:icon.data.name, value:level(icon.data)});
                }
                if (changed) index = 0;
            } else {
                rows = [{id:"name", role:"text", label:strings.getPlayerName(player.playerNo - 1), value:""}];
                for (var i:int = 1; i < SLOTS.length; i++) {
                    var label:String = i < 4 ? locale.text(SLOTS[i]) : strings.getMenusFile().flair + " " + (i - 3);
                    rows.push({id:SLOTS[i], role:"choice", label:label, value:nameOf(player[SLOTS[i]])});
                }
                index = slot;
            }
            focus(opening ? locale.pageName("overworld.equips") + ", " : "");
        }

        private function available(icon:Object):Boolean {
            return icon && !icon.disabled && (icon.parent == hud.equipList || icon.parent == hud.equipList2);
        }

        private function openSlot():void {
            global.pos = slot;
            hud.selectEquip(player[SLOTS[slot]]);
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

        private function level(item:Object):String {
            return strings.getMenusFile().level + " " + item.level;
        }

        private function focus(prefix:String = ""):void {
            buffers.clear();
            if (!rows.length) {
                speak(locale.text("noEquip"), true);
                return;
            }
            if (choices) {
                var candidate:Object = choices[index];
                var current:Object = player[SLOTS[slot]];
                buffers.add(candidate.name, details(candidate));
                buffers.add(strings.getMenusFile().equips3 + " " + nameOf(current), details(current));
                var changes:Array = [];
                hud.showStats(candidate);
                for each (var stat:String in stats) {
                    var delta:String = hud.equipsMenu[stat + "2"].text;
                    if (delta) changes.push(statName(stat) + " " + delta);
                }
                buffers.add(locale.text("statChanges"), changes.length ? changes : [locale.text("noChanges")]);
            } else if (player && slot) {
                current = player[SLOTS[slot]];
                buffers.add(nameOf(current), details(current));
            }
            MenuDriver.announceItem(locale, speak, rows, index, prefix);
        }

        private function statName(stat:String):String {
            return stat == "HP" ? strings.getMenusFile().HP : strings.getStatString(stat);
        }

        private function details(item:Object):Array {
            if (item == empty) return [nameOf(item)];
            var lines:Array = item.description.split(/\r?\n/);
            lines.push(level(item));
            for each (var stat:String in stats) {
                var value:Number = item.getStat(stat);
                if (value) lines.push(statName(stat) + " " + (value > 0 ? "+" : "") + value + "%");
            }
            if (item.elementDegree && elements.indexOf(item.element) >= 0)
                lines.push(strings.getElementString(item.element) + " " + item.elementDegree + "%");
            var menu:Object = strings.getMenusFile();
            var effect:int = status.LIST.indexOf(item.statusEffect);
            if (effect >= 0 && item.statusDegree)
                lines.push(menu.status + " " + status.descriptions[effect][0] + " +" +
                           item.getStat("statusDegree") + ", " + item.getStat("statusChance") + "%");
            if (stats.indexOf(item.buffEffect) >= 0 && item.buffDegree)
                lines.push(menu.buff + " " + statName(item.buffEffect) + " " +
                           item.getStat("buffDegree") + "%, " + item.getStat("buffChance") + "%");
            for each (var pair:Array in item.getResistance()) {
                var key:String = pair[0];
                var label:String;
                if (elements.indexOf(key) >= 0) label = strings.getElementString(key);
                else if (stats.indexOf(key) >= 0) label = statName(key);
                else label = status.resistanceNames[StatsPage.STATUS_KEYS.indexOf(key)];
                lines.push(locale.format("equipResist", label, pair[1] + "%"));
            }
            return lines;
        }

        public function actions():Array {
            var result:Array = ["mod.open","ui.back","ui.read","ui.up","ui.down","ui.first","ui.last","ui.previous","ui.next","ui.activate"];
            if (slot) result.push("ui.remove");
            return result;
        }

        public function inspect():Object {
            return {screen:"overworld.equips" + (choices ? ".choices" : player ? ".slots" : ""),
                    items:rows, focused:rows.length ? index : -1, actions:actions()};
        }

        public function input(action:String):void {
            if (action == "ui.back") {
                if (choices) hud.cancelEquipSelection();
                else hud.closeMenus();
            } else if (action == "ui.remove") {
                if (slot < 4) speak(locale.text(["","needWeapon","needHat","needArmor"][slot]), true);
                else if (player[SLOTS[slot]] == empty) speak(nameOf(empty), true);
                else {
                    global.pos = slot;
                    hud.removeFlair();
                }
            } else if (action == "ui.activate") {
                if (!player) hud.selectPlayer(rows[index].number);
                else if (choices && choices.length) hud.selectEquip2(choices[index]);
                else if (slot && !choices) openSlot();
                else focus();
            } else if (rows.length) {
                var previous:int = index;
                index = MenuDriver.move(action, index, rows.length);
                if (index != previous) {
                    if (player && !choices) slot = index;
                    sounds.play("selection");
                    focus();
                } else if (action == "ui.read") MenuDriver.announceItem(locale, speak, rows, index);
            }
        }
    }
}
