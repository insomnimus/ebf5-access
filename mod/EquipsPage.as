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
        private var gear:Object;
        private var saves:Object;
        private var players:Object;
        private var presetMode:String;
        private var resultPrefix:String = "";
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
            gear = domain.getDefinition("Equips");
            empty = gear.empty;
            saves = domain.getDefinition("SaveData");
            players = domain.getDefinition("Players");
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
                presetMode = null;
                resultPrefix = "";
                slot = 0;
                return;
            }
            var selected:Object = battle ? battle.currentPlayer : state.mapPath != "equips" ? next.prevPlayer : null;
            var picking:Boolean = battle ? next.currentMenu == "equip2" : selected && state.mapPath == "equips/list/equip";
            var mode:String = next.setsMenu.visible ? next.setsMenu.mode : null;
            var changed:Boolean = mode != presetMode || next != hud || selected != player || picking != (choices != null) ||
                                  (selected && icons != gui.activeIcons);
            if (!changed && !restore) return;
            var opening:Boolean = !hud;
            if (selected != player) slot = 0;
            if (mode && (mode != presetMode || selected != player)) index = 0;
            hud = next;
            player = selected;
            icons = gui.activeIcons;
            choices = null;
            presetMode = mode;
            if (!player) {
                rows = selector.choices();
                if (changed) index = 0;
            } else if (presetMode) {
                slot = SLOTS.length + (battle || presetMode == "save" ? 0 : 1);
                rows = [];
                for each (var ids:Array in saves.equipSets[player.playerNo - 1]) {
                    var names:Array = [];
                    for each (var id:int in ids) names.push(nameOf(gear.get(id)));
                    rows.push({id:"preset" + (rows.length + 1), role:"choice",
                               label:names.length ? names.join(", ") : nameOf(empty), value:""});
                }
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
                for each (var button:String in (battle ? ["loadPreset"] : ["savePreset","presets"]))
                    rows.push({id:button, role:"button", label:locale.text(button), value:""});
                if (battle) rows.push({id:"confirm", role:"button", label:strings.getMenusFile().confirm,
                                       value:"", disabled:!hud.equipFlag});
                index = slot;
            }
            focus(opening ? locale.pageName("overworld.equips") + ", " : resultPrefix);
            resultPrefix = "";
        }

        private function presetItems():Array {
            var items:Array = [];
            for each (var id:int in saves.equipSets[player.playerNo - 1][index]) items.push(gear.get(id));
            return items;
        }

        private function applyPreset(remove:Boolean):void {
            var menu:Object = hud.setsMenu;
            var items:Array = presetItems();
            if (presetMode == "save") {
                menu.clickSlot(index + 1);
                resultPrefix = locale.text("presetSaved") + ", ";
            } else if (!items.length) {
                speak(nameOf(empty), true);
                return;
            } else if (remove) {
                menu.clickDelete(index + 1);
                resultPrefix = locale.text("presetDeleted") + ", ";
            } else {
                var clashes:Array = [];
                for each (var item:Object in items) {
                    if (item == empty) continue;
                    for each (var other:Object in players.PLAYERS) {
                        if (other == player) continue;
                        for (var i:int = 1; i < SLOTS.length; i++) {
                            if (other[SLOTS[i]] != item) continue;
                            clashes.push(locale.format("presetWorn", item.name, strings.getPlayerName(other.playerNo - 1)));
                            break;
                        }
                    }
                }
                if (clashes.length) {
                    speak(locale.format("presetFailed", clashes.join(", ")), true);
                    return;
                }
                if (battle) {
                    // Native clickSlot clears live flairs before Confirm. Stage the complete set instead.
                    for (i = 1; i < SLOTS.length; i++) hud.newEquips[POSITIONS[i]] = items[i - 1];
                    hud.equipFlag = true;
                    menu.update();
                } else menu.clickSlot(index + 1);
                resultPrefix = locale.text("loaded") + ", ";
            }
            if (!battle && !remove) menu.clickBack();
            icons = null;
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
            if (presetMode) {
                var items:Array = presetItems();
                if (items.length) {
                    var totals:Array = [];
                    for each (var key:String in equipment.stats) {
                        var total:Number = 0;
                        for each (var piece:Object in items) total += piece.getStat(key);
                        if (total) totals.push(equipment.statName(key) + " " + total + "%");
                    }
                    if (totals.length) buffers.add(locale.pageName("overworld.stats"), totals);
                    for each (piece in items) if (piece != empty) buffers.addItem(piece);
                }
            } else if (choices) {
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
            if ((slot && slot < SLOTS.length) || (!battle && presetMode == "load")) result.push("ui.remove");
            return result;
        }

        public function inspect():Object {
            var suffix:String = presetMode ? (presetMode == "save" ? ".savePreset" : ".presets") :
                                choices ? ".choices" : player ? ".slots" : "";
            return {screen:(battle ? "combat.equips" : "overworld.equips") + suffix,
                    items:rows, focused:rows.length ? index : -1, actions:actions()};
        }

        public function input(action:String, destination:int = -1):void {
            if (action == "ui.back") {
                if (presetMode) {
                    if (battle) hud.setsMenu.update();
                    else hud.setsMenu.clickBack();
                } else if (choices) hud.cancelEquipSelection();
                else if (battle) hud.openRecentMenu();
                else hud.closeMenus();
            } else if (action == "ui.remove") {
                if (presetMode) {
                    if (!battle && presetMode == "load") applyPreset(true);
                } else if (!slot || slot >= SLOTS.length) return;
                else if (slot < 4) speak(locale.text(["","needWeapon","needHat","needArmor"][slot]), true);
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
                else if (presetMode) applyPreset(false);
                else if (!choices && rows[index].id == "confirm") {
                    if (hud.equipFlag) hud.acceptEquips();
                    else speak(locale.text("combat.unavailable"), true);
                }
                else if (choices && choices.length) hud.selectEquip2(choices[index]);
                else if (slot >= SLOTS.length) {
                    if (battle) hud.openSetsMenu();
                    else hud.openSetsMenu(rows[index].id == "savePreset" ? "save" : "load", player.playerNo);
                }
                else if (slot && !choices) openSlot();
                else focus();
            } else if (rows.length) {
                var previous:int = index;
                index = MenuDriver.move(action, index, rows.length, destination);
                if (index != previous) {
                    if (player && !choices && !presetMode) slot = index;
                    sounds.play("selection");
                    focus();
                } else if (MenuDriver.shouldRead(action, rows.length))
                    MenuDriver.announceItem(locale, speak, rows, index);
            } else if (MenuDriver.shouldRead(action, rows.length)) focus();
        }
    }
}
