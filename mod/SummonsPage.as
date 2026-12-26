package {
    import flash.events.MouseEvent;
    import flash.system.ApplicationDomain;

    public class SummonsPage {
        private static const FILTERS:Array = ["show all","hit one","hit all","buffs","debuffs","misc","recent"];
        private static const LISTS:Array = ["OWNED_SUMMONS","ATTACK_SINGLE","ATTACK_ALL","BUFF","DEBUFF","MISC","RECENT"];
        private var sorts:Array;
        private var summons:Object;
        private var gui:Object;
        private var maps:Object;
        private var empty:Object;
        private var strings:Object;
        private var options:Object;
        private var main:Object;
        private var locale:Localization;
        private var speak:Function;
        private var sounds:InterfaceSounds;
        private var buffers:ItemBuffers;
        private var details:SkillDetails;
        private var drag:MenuDrag;
        private var hud:Object;
        private var icons:Array;
        private var tab:int;
        private var indices:Array;
        private var picker:String;
        private var rows:Array;
        private var members:Array;

        public function SummonsPage(domain:ApplicationDomain, language:Localization, announce:Function,
                                    cues:InterfaceSounds, reader:ItemBuffers) {
            locale = language;
            speak = announce;
            sounds = cues;
            buffers = reader;
            details = new SkillDetails(domain, language, reader.equipment);
            drag = new MenuDrag(language, announce);
            summons = domain.getDefinition("Summons");
            gui = domain.getDefinition("GUI");
            maps = domain.getDefinition("Maps");
            empty = domain.getDefinition("Equips").empty;
            strings = domain.getDefinition("text.SetStrings");
            main = domain.getDefinition("Main");
            options = domain.getDefinition("Options");
            sorts = [summons.SORT_BY_SP, summons.SORT_BY_NAME, summons.SORT_BY_BESTIARY];
        }

        public function update(state:GameState, restore:Boolean):void {
            if (!state) {
                if (hud) buffers.clear();
                hud = icons = rows = members = null;
                drag.reset();
                return;
            }
            var opening:Boolean = hud != state.hud;
            if (!opening && !restore && icons == gui.activeIcons) return;
            hud = state.hud;
            if (opening) {
                tab = 1;
                indices = [0,0,0];
            }
            drag.reset();
            picker = null;
            rebuild();
            focus((opening ? locale.pageName("overworld.summons") + ", " : "") + Tabs.label(locale, tabName(), tab, 2) + ", ");
        }

        private function label(n:int):String {
            return strings.getMenusFile()["summons" + n].replace(/\s+/g, " ").replace(/^[\s:：]+|[\s:：]+$/g, "");
        }

        private function tabName():String { return label(tab == 1 ? 12 : 14); }

        private function get index():int { return indices[picker ? 0 : tab]; }

        private function rebuild():void {
            icons = gui.activeIcons;
            rows = [];
            members = [];
            var filter:int = Math.max(0, FILTERS.indexOf(hud.summonsMenu.typeToShow));
            var sort:int = Math.max(0, sorts.indexOf(summons.sortMethod));
            if (picker) {
                var filtering:Boolean = picker == "filter";
                for (var i:int = 0; i < (filtering ? 7 : 3); i++) {
                    rows.push({id:(filtering ? "show" : "sort") + (i + 1), role:"choice",
                               label:label((filtering ? 16 : 23) + i), value:"", tip:(filtering ? 1 : 8) + i});
                }
                indices[0] = filtering ? filter : sort;
                return;
            }
            if (tab == 1) {
                rows.push({id:"filter", role:"picker", label:locale.text("summon.filter"), value:label(16 + filter), tip:1 + filter},
                          {id:"sort", role:"picker", label:label(11), value:label(23 + sort), tip:8 + sort});
                members.push(null, null);
            }
            // Native icons only cover one page. The underlying category arrays
            // are already sorted by the game, including capture order for Recent.
            var source:Array = tab == 1 ? summons[LISTS[filter]] : summons.PARTY_SUMMONS;
            for each (var item:Object in source) {
                if (!item || item == empty || (item.premium && !main.hasPremium)) continue;
                if (tab == 1 && filter && summons.OWNED_SUMMONS.indexOf(item) < 0) continue;
                var info:Object = summons.info[item.fname];
                var name:String = info && info.nickname && !options.isCJK() ? info.nickname : item.name;
                members.push(item);
                rows.push({id:item.fname, role:"choice", label:name, draggable:tab == 2,
                           value:item.SP + "SP. " + item.description.replace(/\s+/g, " ").replace(/^ | $/g, "")});
            }
            indices[tab] = Math.max(0, Math.min(index, rows.length - 1));
        }

        private function focus(prefix:String = "", announce:Boolean = true):void {
            buffers.clear();
            if (!rows.length) {
                if (announce) speak(prefix + locale.text("noItems"), true);
                return;
            }
            var row:Object = rows[index];
            if (row.tip) {
                buffers.add(locale.text("details"), [label(row.tip)]);
            } else {
                var item:Object = members[index];
                buffers.add(locale.text("details"), details.summonLines(item, row.label + ", " + item.SP + "SP"));
            }
            if (announce) readRow(prefix);
        }

        private function readRow(prefix:String = ""):void {
            var row:Object = rows[index];
            if (row.tip) MenuDriver.announceItem(locale, speak, rows, index, prefix);
            else speak(prefix + row.label + ", " + row.value, true);
        }

        public function actions():Array {
            var result:Array = ["mod.open","ui.back","ui.read","ui.up","ui.down","ui.first","ui.last","ui.previous","ui.next","ui.activate"];
            if (rows.length && rows[index].draggable) result.push("ui.drag");
            if (drag.active) return result.concat("ui.left","ui.right");
            return picker ? result : result.concat(Tabs.ACTIONS.slice(0, 4));
        }

        public function inspect():Object {
            return {screen:picker ? "picker.summons." + picker : "overworld.summons", tab:tab, tabCount:2,
                    tabName:tabName(), items:rows, dragging:drag.active,
                    focused:drag.active ? drag.position : rows.length ? index : -1, actions:actions()};
        }

        public function input(action:String, destination:int = -1):void {
            if (drag.active) {
                drag.input(action, reorder);
                if (!drag.active) {
                    indices[tab] = drag.position;
                    focus("", false);
                }
            } else if (action == "ui.drag") {
                drag.pick(rows, index);
            } else if (picker && (action == "ui.activate" || action == "ui.back")) {
                if (action == "ui.activate")
                    hud.summonsMenu[rows[index].id].dispatchEvent(new MouseEvent(MouseEvent.MOUSE_DOWN, true));
                picker = null;
                sounds.play("menuClose");
                rebuild();
                focus();
            } else if (action == "ui.back") {
                hud.closeMenus();
            } else if (Tabs.ACTIONS.indexOf(action) >= 0) {
                var next:int = Tabs.destination(action, tab, 2);
                if (next == tab) return;
                tab = next;
                sounds.play("tabChange");
                rebuild();
                focus(Tabs.label(locale, tabName(), tab, 2) + ", ");
            } else if (!rows.length) {
                if (action == "ui.read" || action == "ui.activate") focus();
            } else if (action == "ui.activate") {
                if (rows[index].role == "picker") {
                    picker = rows[index].id;
                    sounds.play("menuOpen");
                    rebuild();
                    focus();
                } else toggle();
            } else {
                var to:int = MenuDriver.move(action, index, rows.length, destination);
                if (to != index) {
                    indices[picker ? 0 : tab] = to;
                    sounds.play("selection");
                    focus();
                } else if (MenuDriver.shouldRead(action, rows.length)) readRow();
            }
        }

        private function toggle():void {
            var item:Object = members[index];
            var name:String = rows[index].label;
            var party:Array = summons.PARTY_SUMMONS;
            var slot:int = party.indexOf(item);
            if (tab == 1) {
                if (slot >= 0) {
                    speak(locale.format("summon.already", name), true);
                    return;
                }
                slot = party.indexOf(empty);
                if (slot < 0) {
                    speak(locale.text("summon.full"), true);
                    return;
                }
            }
            party[slot] = tab == 1 ? item : empty;
            refresh(tab == 1 ? "equip" : "unequip");
            focus("", false);
            speak(locale.format(tab == 1 ? "summon.equip" : "summon.remove", name), true);
        }

        private function reorder(from:int, to:int):void {
            // Preserve gaps in the native grid and shift only occupied slots.
            var party:Array = summons.PARTY_SUMMONS;
            var slots:Array = [];
            for each (var item:Object in members) slots.push(party.indexOf(item));
            members.splice(to, 0, members.splice(from, 1)[0]);
            for (var i:int = 0; i < slots.length; i++) party[slots[i]] = members[i];
            refresh("equip");
        }

        private function refresh(sound:String):void {
            hud.summonsMenu.clearSelection();
            maps.playSound(sound);
            summons.checkWhichSummonsAreEquipped();
            hud.summonsMenu.update();
            rebuild();
        }
    }
}
