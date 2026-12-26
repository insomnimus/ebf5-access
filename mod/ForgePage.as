package {
    import flash.display.MovieClip;
    import flash.events.MouseEvent;
    import flash.system.ApplicationDomain;

    public class ForgePage {
        private var hud:MovieClip;
        private var locale:Localization;
        private var speak:Function;
        private var sounds:InterfaceSounds;
        private var buffers:ItemBuffers;
        private var equipment:EquipmentDetails;
        private var gui:Object;
        private var strings:Object;
        private var summon:Class;
        private var summons:Object;
        private var icons:Array;
        private var selected:Object;
        private var level:int;
        private var choices:Array;
        private var listOpen:Boolean;
        private var rows:Array;
        private var help:Object;
        private var tab:int;
        private var indices:Array;

        public function ForgePage(domain:ApplicationDomain, language:Localization, announce:Function,
                                  cues:InterfaceSounds, reader:ItemBuffers) {
            locale = language;
            speak = announce;
            sounds = cues;
            buffers = reader;
            equipment = reader.equipment;
            gui = domain.getDefinition("GUI");
            strings = domain.getDefinition("text.SetStrings");
            summon = domain.getDefinition("Summon") as Class;
            summons = domain.getDefinition("Summons");
        }

        public function update(state:GameState, restore:Boolean):void {
            var next:MovieClip = state ? state.hud : null;
            if (!next) {
                if (hud) buffers.clear();
                hud = null;
                icons = choices = rows = null;
                help = null;
                selected = null;
                tab = 0;
                return;
            }
            var opening:Boolean = next != hud;
            hud = next;
            var item:Object = state.mapPath == "forge/list/detail" ? hud.forgeMenu2.data : null;
            var showingList:Boolean = state.mapPath != "forge";
            var changed:Boolean = opening || listOpen != showingList || icons != gui.activeIcons || selected != item ||
                                  (item && level != item.level);
            if (!changed) {
                if (restore) show(tab);
                return;
            }
            if (opening) indices = [0,0,0,0];
            icons = gui.activeIcons;
            selected = item;
            level = item ? item.level : 0;
            choices = [];
            listOpen = showingList;
            if (listOpen) {
                // Disabled icons still represent owned equipment that can be inspected.
                for each (var icon:Object in icons)
                    if (icon && icon.parent == hud.forgeMenu) choices.push(icon.data);
                indices[1] = hud.previousChoice - 1;
                indices[2] = Math.max(0, choices.indexOf(item));
            }
            indices[3] = 0;
            show(item ? 3 : listOpen ? 2 : 1, opening);
        }

        private function tabName():String {
            return locale.text(["","categories","equipmentList","upgrading"][tab]);
        }

        private function show(number:int, opening:Boolean = false):void {
            if (tab && tab != number) sounds.play("tabChange");
            tab = number;
            rows = [];
            var menu:Object = strings.getMenusFile();
            if (tab == 1) {
                for (var i:int = 1; i <= 12; i++) {
                    var label:String = menu["forge" + (i == 12 ? 22 : i)];
                    rows.push({id:"category" + i, role:"choice", label:clean(label), value:""});
                }
            } else if (tab == 2) {
                for each (var item:Object in choices)
                    rows.push({id:item.SID, role:"choice", label:item.name, value:equipment.level(item)});
            } else {
                upgradeRows(menu);
            }
            var prefix:String = opening ? locale.pageName("overworld.forge") + ", " : "";
            focus(prefix + Tabs.label(locale, tabName(), tab, populated) + ", ");
        }

        private function clean(text:String):String {
            return text.replace(/\s+/g, " ").replace(/^ | $/g, "");
        }

        private function line(id:String, text:String):void {
            text = clean(text);
            if (text) rows.push({id:id, role:"text", label:text, value:""});
        }

        private function upgradeRows(menu:Object):void {
            var canLevel:Boolean = selected.upgradable();
            line("name", selected.name + ", " + equipment.level(selected));
            // The game appends active specials to the flavour text in setEquipStrings.
            var effects:String = "";
            var i:int;
            for (i = 0; i < level; i++) effects += strings.getSpecialDesc(selected, i);
            line("description", selected.description.substr(0, selected.description.length - effects.length));
            help = {};
            var attributes:Array = equipment.attributes(selected, canLevel);
            for (i = 0; i < attributes.length; i++) {
                line("attribute" + i, attributes[i].label);
                help["attribute" + i] = equipment.attributeHelp(attributes[i]);
            }
            if (clean(effects)) {
                line("current", menu.forge15 + " " + effects);
                help.current = equipment.specialHelp(selected, 0, level);
            }
            if (!canLevel) {
                line("complete", menu.forge21);
                return;
            }
            var added:String = strings.getSpecialDesc(selected, level);
            if (clean(added)) {
                line("new", menu.forge16 + " " + added);
                help["new"] = equipment.specialHelp(selected, level, level + 1);
            }
            line("cost", locale.text("upgradeCost"));
            var materials:Array = selected.materials[level - 1];
            for (i = 0; i < materials.length; i += 2) {
                var material:Object = materials[i];
                var owned:int = material is summon ? (summons.OWNED_SUMMONS.indexOf(material) >= 0 ? 1 : 0) : material.quantity;
                line("material" + i, material.name + " Ã—" + materials[i + 1] + " (" + owned + ")");
            }
            var label:String = clean(menu.forge18);
            rows.push({id:"upgrade", role:"button", label:label.charAt(0) + label.substr(1).toLowerCase(),
                       value:"", disabled:!hud.forgeMenu2.enoughItems});
        }

        private function focus(prefix:String = ""):void {
            buffers.clear();
            if (!rows.length) {
                speak(prefix + locale.text("noItems"), true);
                return;
            }
            var index:int = indices[tab];
            if (tab == 2) buffers.addItem(choices[index]);
            if (tab == 3 && help[rows[index].id])
                buffers.add(locale.text("details"), help[rows[index].id]);
            MenuDriver.announceItem(locale, speak, rows, index, prefix);
        }

        private function get populated():int {
            return selected ? 3 : listOpen ? 2 : 1;
        }

        public function actions():Array {
            return ["mod.open","ui.back","ui.read","ui.up","ui.down","ui.first","ui.last","ui.previous","ui.next","ui.activate"]
                   .concat(Tabs.ACTIONS.slice(0, populated + 2));
        }

        public function inspect():Object {
            return {screen:"overworld.forge", tab:tab, tabCount:populated, tabName:tabName(), items:rows,
                    focused:rows.length ? indices[tab] : -1, actions:actions()};
        }

        public function input(action:String, destination:int = -1):void {
            var index:int = indices[tab];
            if (action == "ui.back") {
                hud.closeMenus();
            } else if (Tabs.ACTIONS.indexOf(action) >= 0) {
                var number:int = Tabs.destination(action, tab, populated);
                if (number != tab || (populated == 1 && (action == "tab.next" || action == "tab.previous")))
                    show(number);
            } else if (!rows.length) {
                if (MenuDriver.shouldRead(action, rows.length) || action == "ui.activate") focus();
            } else if (action == "ui.activate") {
                // Re-entering the same selection preserves its child tabs and their focus.
                // A new native selection rebuilds the dependent tabs in update().
                if (tab == 1) {
                    if (populated >= 2 && hud.previousChoice == index + 1) show(2);
                    else hud.selectForge(index + 1);
                } else if (tab == 2) {
                    if (choices[index] == selected) show(3);
                    else hud.selectForgeEquip(choices[index]);
                } else if (rows[index].id == "upgrade" && !rows[index].disabled &&
                           selected.upgradable() && selected.hasMaterials()) {
                    hud.forgeMenu2.p0.dispatchEvent(new MouseEvent(MouseEvent.MOUSE_DOWN, true));
                } else MenuDriver.announceItem(locale, speak, rows, index);
            } else {
                indices[tab] = MenuDriver.move(action, index, rows.length, destination);
                if (indices[tab] != index) {
                    sounds.play("selection");
                    focus();
                } else if (MenuDriver.shouldRead(action, rows.length))
                    MenuDriver.announceItem(locale, speak, rows, index);
            }
        }
    }
}
