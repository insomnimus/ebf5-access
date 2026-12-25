package {
    import flash.display.MovieClip;
    import flash.system.ApplicationDomain;

    public class ItemsPage {
        private var hud:MovieClip;
        private var locale:Localization;
        private var speak:Function;
        private var sounds:InterfaceSounds;
        private var buffers:Buffers;
        private var selector:CharacterSelector;
        private var gui:Object;
        private var items:Object;
        private var itemType:Object;
        private var strings:Object;
        private var sellRate:Number;
        private var allAllies:String;
        private var tab:int;
        private var icons:Array;
        private var cells:Array;
        private var rows:Array;
        private var index:int;
        private var selected:Object;
        private var targets:Array;
        private var targetIndex:int;
        private var result:String = "";

        public function ItemsPage(domain:ApplicationDomain, language:Localization, announce:Function,
                                  cues:InterfaceSounds, reader:Buffers) {
            locale = language;
            speak = announce;
            sounds = cues;
            buffers = reader;
            selector = new CharacterSelector(domain);
            gui = domain.getDefinition("GUI");
            items = domain.getDefinition("Items");
            itemType = domain.getDefinition("Item");
            strings = domain.getDefinition("text.SetStrings");
            sellRate = domain.getDefinition("Constants").SELL_RATE;
            allAllies = domain.getDefinition("Target").ALL_ALLY;
        }

        public function update(next:MovieClip, restore:Boolean):void {
            if (!next) {
                if (hud) buffers.clear();
                hud = null;
                icons = cells = rows = targets = null;
                selected = null;
                result = "";
                tab = 0;
                return;
            }
            hud = next;
            if (!hud.itemMenu.visible) hud.selectItem(1);
            // The four category buttons select different frames of the same panel.
            var number:int = [0,3,4,2,1][hud.itemMenu.currentFrame];
            var held:Object = hud.cursor && hud.selectedItem && hud.selectedItem.quantity ? hud.selectedItem : null;
            if (!restore && number == tab && icons == gui.activeIcons && selected == held) return;
            var changed:Boolean = number != tab;
            if (changed && tab) sounds.play("tabChange");
            if (changed) index = -1;
            tab = number;
            icons = gui.activeIcons;
            cells = [];
            rows = [];
            buffers.clear();
            for each (var icon:Object in icons) {
                if (!icon || icon.parent != hud.itemMenu) continue;
                var item:Object = icon.data;
                var usable:Boolean = icon.onClick != null && (tab != 2 || selector.choices(int(item.target)).length > 0);
                if (item == held) index = rows.length;
                cells.push(icon);
                rows.push({id:item.SID, label:item.name, value:"×" + item.quantity, role:"choice", usable:usable});
            }
            // The Key catalogue is fixed. Keep the owned prefix in native order
            // and expose anonymous rows for the rest without revealing spoilers.
            if (tab == 4) {
                for each (var keyItem:Object in items.KEY_LIST) {
                    if (keyItem && !keyItem.quantity)
                        rows.push({id:"missing." + keyItem.SID, label:locale.text("missingKey"),
                                   value:"", role:"text", usable:false, missing:true});
                }
            }
            index = Math.min(index, rows.length - 1);
            if (held != selected) targetIndex = 0;
            selected = held;
            targets = null;
            if (held) {
                targets = choices(held);
                if (!targets.length) {
                    cancelTarget();
                    return;
                }
                if (result) speak(result, true);
                else MenuDriver.announceItem(locale, speak, targets, targetIndex, held.name + ", ");
            } else if (index >= 0) focusItem();
            else announceTab();
            result = "";
        }

        private function choices(item:Object):Array {
            if (tab == 2) return selector.choices(int(item.target));
            if (item.target == allAllies)
                return [{id:"party", number:6, label:locale.text("allAllies"), role:"choice", value:""}];
            return selector.choices(0, true);
        }

        private function tabName():String {
            return strings.getMenusFile()["itemMenu" + tab];
        }

        private function announceTab():void {
            var summary:String = "";
            if (tab == 4) summary = ", " + locale.format("missingCount", String(rows.length - cells.length));
            else if (!rows.length) summary = ", " + locale.text("noItems");
            speak(result + Tabs.label(locale, tabName(), tab, 4) + summary, true);
        }

        private function details(item:Object):void {
            var lines:Array = [item.description];
            var stock:Array = tab == 1 ? items.FOOD_SHOP : items.ITEM_SHOP_3;
            if ((tab == 1 || tab == 3) && item.cost > 0 && stock.indexOf(item) >= 0) {
                lines.push(strings.getMenusFile().shop2 + " " + gui.formatNumber(int(item.cost * sellRate)));
            }
            buffers.add(locale.text("details"), lines);
        }

        private function focusItem():void {
            buffers.clear();
            if (!rows[index].missing) details(cells[index].data);
            readItem();
        }

        private function readItem():void {
            var row:Object = rows[index];
            var label:String = row.label + (row.value ? " " + row.value : "");
            if (row.usable) label = locale.format("usableItem", label);
            speak(result + label + ", " + locale.position(index, rows.length), true);
        }

        public function actions():Array {
            var available:Array = ["mod.open","ui.back","ui.read","ui.up","ui.down","ui.first","ui.last","ui.previous","ui.next","ui.activate"];
            if (targets) return available;
            return available.concat(Tabs.ACTIONS);
        }

        public function inspect():Object {
            return {screen:targets ? "overworld.items.target" : "overworld.items", tab:tab, tabName:tabName(),
                    items:targets || rows, focused:targets ? targetIndex : index, actions:actions()};
        }

        private function cancelTarget():void {
            hud.selectItem(tab);
            if (tab == 1) hud.initFood();
            else hud.initBooster();
        }

        private function unavailable():String {
            var row:Object = rows[index];
            if (row.missing) return locale.text("missingKey");
            var reason:String;
            if (tab == 1) reason = locale.text("battleOnly");
            else if (tab == 2) reason = locale.format("absentTarget", strings.getPlayerName(int(cells[index].data.target) - 1));
            else reason = locale.text(tab == 3 ? "forgeMaterial" : "keyUse");
            return locale.format("cantUse", row.label) + ". " + reason;
        }

        // Match Player.eatItem's rejection conditions after the native attempt.
        private function failedUse():String {
            var reason:String = "fullHP";
            if (selected == items.coffee) reason = "aliveTarget";
            else if (selected == items.chili) reason = "fullLimit";
            else if (selected.type == itemType.COOLDOWN) reason = "noCooldown";
            else if (selected.type == itemType.HP_COOLDOWN) reason = "fullHPNoCooldown";
            return locale.format("cantUse", selected.name) + ". " + locale.text(reason);
        }

        private function targetInput(action:String):void {
            if (action == "ui.back") {
                cancelTarget();
            } else if (action == "ui.activate") {
                var number:int = targets[targetIndex].number;
                var quantity:int = selected.quantity;
                if (tab == 1) hud.feedPlayer(number);
                else hud.boostPlayer(number);
                if (selected.quantity == quantity) {
                    // feedPlayer rebuilds the native icons even on failure.
                    result = failedUse();
                    return;
                }
                result = locale.format("usedItem", selected.name, targets[targetIndex].label) + ", ";
                cancelTarget();
            } else {
                var old:int = targetIndex;
                targetIndex = MenuDriver.move(action, targetIndex, targets.length);
                if (old != targetIndex) sounds.play("selection");
                if (old != targetIndex || MenuDriver.shouldRead(action, targets.length))
                    MenuDriver.announceItem(locale, speak, targets, targetIndex);
            }
        }

        public function input(action:String):void {
            if (targets) {
                targetInput(action);
            } else if (action == "ui.back") {
                hud.closeMenus();
            } else if (Tabs.ACTIONS.indexOf(action) >= 0) {
                var number:int = Tabs.destination(action, tab, 4);
                if (number != tab) hud.selectItem(number);
                else {
                    index = -1;
                    buffers.clear();
                    announceTab();
                }
            } else if (!rows.length) {
                speak(locale.text("noItems"), true);
            } else if (action == "ui.read") {
                if (index < 0) announceTab();
                else readItem();
            } else if (action == "ui.activate" && index >= 0) {
                if (rows[index].usable) cells[index].onClick(cells[index].data);
                else speak(unavailable(), true);
            } else {
                var next:int = Math.max(0, MenuDriver.move(action, index, rows.length));
                if (next == index) {
                    if (MenuDriver.shouldRead(action, rows.length)) readItem();
                    return;
                }
                index = next;
                sounds.play("selection");
                focusItem();
            }
        }
    }
}
