package {
    import flash.display.MovieClip;
    import flash.system.ApplicationDomain;

    public class ShopPage {
        private var locale:Localization;
        private var speak:Function;
        private var sounds:InterfaceSounds;
        private var buffers:ItemBuffers;
        private var gui:Object;
        private var save:Object;
        private var strings:Object;
        private var types:Object;
        private var rate:Number;

        private var shop:MovieClip;
        private var screen:String;
        private var rows:Array;
        private var index:int;
        private var icons:Array;
        private var goods:Array;
        private var catalogIndex:int;
        private var choice:Object;
        private var funds:Number;
        private var quantity:int;
        private var result:String = "";

        public function ShopPage(domain:ApplicationDomain, language:Localization, announce:Function,
                                 cues:InterfaceSounds, reader:ItemBuffers) {
            locale = language;
            speak = announce;
            sounds = cues;
            buffers = reader;
            gui = domain.getDefinition("GUI");
            save = domain.getDefinition("SaveData");
            strings = domain.getDefinition("text.SetStrings");
            types = domain.getDefinition("MapData");
            rate = domain.getDefinition("Constants").SELL_RATE;
        }

        private function gold(amount:Number):String {
            return locale.format("victoryGold", gui.formatNumber(amount));
        }

        // The game rounds the whole sale down, not the individual units.
        private function price(item:Object, count:int = 1):Number {
            if (!shop.buying) return int(item.cost * count * rate);
            if (shop.type == types.RARE_FOOD_SHOP) return item.cost * Math.pow(2, item.purchased);
            return item.cost * count;
        }

        private function add(id:String, label:String, role:String = "text", value:String = ""):Object {
            var row:Object = {id:id, label:label, role:role, value:value};
            rows.push(row);
            return row;
        }

        public function update(state:GameState, restore:Boolean):void {
            if (!state) {
                if (shop) buffers.clear();
                shop = null;
                rows = goods = icons = null;
                choice = null;
                screen = null;
                result = "";
                return;
            }
            shop = state.shop;
            var main:Boolean = state.mapPath == "shop";
            var confirming:Boolean = state.mapPath.indexOf("/confirm") >= 0;
            var catalog:Boolean = !main && !confirming;
            var same:Boolean = screen == state.screen;
            if (same && !restore && funds == save.money &&
                (!catalog || icons == gui.activeIcons) &&
                (!confirming || (choice == shop.choice && quantity == shop.quantity))) return;

            var previous:Object = goods && goods.length ? goods[index] : choice;
            if (goods) catalogIndex = index;
            var fromList:Boolean = goods != null;
            screen = state.screen;
            funds = save.money;
            icons = catalog ? gui.activeIcons : null;
            goods = catalog ? [] : null;
            choice = confirming ? shop.choice : null;
            quantity = confirming ? shop.quantity : 0;
            rows = [];
            if (!same) index = 0;
            var menu:Object = strings.getMenusFile();
            if (main) {
                add("name", shop.t.text);
                add("funds", menu.shop5, "text", gold(funds));
                add("buy", menu.shop1, "button");
                if (shop.type == types.ITEM_SHOP || shop.type == types.FOOD_SHOP)
                    add("sell", menu.shop2, "button");
                add("exit", menu.shop3, "button");
                if (fromList) index = shop.buying ? 2 : 3;
            } else if (catalog) {
                // Use the native matrix order. Empty cells have no icon, while
                // unaffordable items still have an icon and a tooltip.
                for each (var icon:Object in icons) {
                    if (!icon || icon.parent != shop) continue;
                    var item:Object = icon.data;
                    var cost:Number = price(item);
                    var name:String = item.name + (shop.buying ? ", " : " ×" + item.quantity + "; ");
                    var label:String = name + gold(cost);
                    if (item.description) label += ". " + item.description.replace(/\s+/g, " ");
                    var row:Object = add(item.SID, label, "choice");
                    if (shop.buying && cost > funds) row.disabled = true;
                    goods.push(item);
                }
                if (!goods.length) add("empty", locale.text("noItems"));
                // After a sale or equipment purchase the original cell may be gone.
                if (previous) index = goods.indexOf(previous);
                if (index < 0) index = catalogIndex;
            } else {
                add("name", choice.name);
                if (shop.type != types.EQUIP_SHOP) add("owned", menu.shop4, "text", String(choice.quantity));
                if (shop.type != types.EQUIP_SHOP && shop.type != types.RARE_FOOD_SHOP)
                    add("quantity", locale.text("shop.quantity"), "slider", String(quantity));
                if (!shop.buying) add("max", locale.text("shop.max"), "button");
                add("total", locale.text("shop.total"), "text", gold(price(choice, quantity)));
                add("funds", menu.shop5, "text", gold(funds));
                add("confirm", shop.buying ? menu.shop1 : menu.shop2, "button");
                add("cancel", menu.cancel, "button");
            }
            index = Math.min(index, rows.length - 1);
            focus();
        }

        private function focus():void {
            buffers.clear();
            if (goods && goods.length) buffers.addItem(goods[index]);
            if (choice && index == 0) buffers.addItem(choice);
            MenuDriver.announceItem(locale, speak, rows, index, result);
            result = "";
        }

        public function actions():Array {
            var available:Array = ["mod.open","ui.back","ui.read","ui.up","ui.down","ui.first","ui.last","ui.previous","ui.next"];
            var row:Object = rows[index];
            if (row.role == "slider") available.push("ui.left","ui.right","ui.fineLeft","ui.fineRight");
            if (row.role == "button" || row.role == "choice") available.push("ui.activate");
            return available;
        }

        public function inspect():Object {
            return {screen:screen, items:rows, focused:index, actions:actions()};
        }

        private function adjust(action:String):void {
            var step:int = action == "ui.fineRight" || action == "ui.fineLeft" ? 1 : 10;
            var limit:int = shop.buying ? Math.floor(save.money / choice.cost) : choice.quantity;
            if (action == "max") shop.maxQuantity();
            else if (action == "ui.right" || action == "ui.fineRight") {
                step = Math.min(step, limit - quantity);
                if (step <= 0) return;
                if (shop.buying) shop.addQuantity(step);
                else shop.addQuantity2(step);
            } else {
                if (shop.buying) shop.subQuantity(step);
                else shop.subQuantity2(step);
            }
            if (quantity == shop.quantity) return;
            quantity = shop.quantity;
            for each (var row:Object in rows) {
                if (row.id == "quantity") row.value = String(quantity);
                if (row.id == "total") row.value = gold(price(choice, quantity));
            }
            speak(String(quantity), true);
        }

        private function confirm():void {
            // Native transaction methods assume the UI already checked limits.
            if (choice != shop.choice || quantity != shop.quantity || quantity < 1) return;
            if (shop.buying) {
                if (price(choice, quantity) > save.money || (shop.type == types.EQUIP_SHOP && choice.owned)) return;
            } else if (quantity > choice.quantity) return;
            result = locale.format(shop.buying ? "shop.bought" : "shop.sold", choice.name, String(quantity)) + ". ";
            if (shop.buying) shop.buyItem();
            else shop.sellItem();
        }

        public function input(action:String, destination:int = -1):void {
            var row:Object = rows[index];
            if (action == "ui.back") {
                if (choice) shop.cancel();
                else if (goods) shop.back();
                else shop.clickExit();
            } else if (action == "ui.activate") {
                if (goods) {
                    if (row.disabled) speak(locale.text("disabled") + ". " + gold(funds), true);
                    else shop.clickItem(goods[index]);
                } else if (row.id == "buy") shop.clickBuy();
                else if (row.id == "sell") shop.clickSell();
                else if (row.id == "exit") shop.clickExit();
                else if (row.id == "cancel") shop.cancel();
                else if (row.id == "max") adjust("max");
                else if (row.id == "confirm") confirm();
            } else if (row.role == "slider" && (action == "ui.left" || action == "ui.right" ||
                       action == "ui.fineLeft" || action == "ui.fineRight")) {
                adjust(action);
            } else {
                var old:int = index;
                index = MenuDriver.move(action, index, rows.length, destination);
                if (old != index) sounds.play("selection");
                if (old != index || MenuDriver.shouldRead(action, rows.length)) focus();
            }
        }
    }
}
