package {
    import flash.system.ApplicationDomain;

    // Build the same buffer for a game object regardless of which menu owns focus.
    public class ItemBuffers extends Buffers {
        public var equipment:EquipmentDetails;
        private var language:Localization;
        private var itemType:Class;
        private var equipType:Class;
        private var cardType:Class;
        private var spellType:Class;
        private var skills:SkillDetails;
        private var items:Object;
        private var strings:Object;
        private var gui:Object;
        private var sellRate:Number;

        public function ItemBuffers(domain:ApplicationDomain, locale:Localization, announce:Function) {
            super(locale, announce);
            language = locale;
            equipment = new EquipmentDetails(domain, locale);
            itemType = domain.getDefinition("Item") as Class;
            equipType = domain.getDefinition("Equip") as Class;
            cardType = domain.getDefinition("Card") as Class;
            spellType = domain.getDefinition("Spell") as Class;
            skills = new SkillDetails(domain, locale, equipment);
            items = domain.getDefinition("Items");
            strings = domain.getDefinition("text.SetStrings");
            gui = domain.getDefinition("GUI");
            sellRate = domain.getDefinition("Constants").SELL_RATE;
        }

        private function category(item:Object):String {
            if (items.KEY_LIST.indexOf(item) >= 0) return language.text("keyItem");
            if (items.CRAFT_LIST.indexOf(item) >= 0) return language.text("craftingItem");
            if (items.STAT_LIST.indexOf(item) >= 0) return language.text("steroid");
            return strings.getMenusFile().itemMenu1;
        }

        public function itemLabel(item:Object):String {
            var kind:String = category(item);
            if (language.languageCode == "en") kind = kind.toLowerCase();
            return item.name + " ×" + item.quantity + ", " + kind + ", " + item.description.replace(/[.。]\s*$/, "");
        }

        public function addCard(card:Object, levelInLabel:Boolean = false, title:String = null):void {
            var lines:Array = [strings.getString("cards", card.effect + card.power),
                strings.getElementString(card.element), card.description];
            if (!levelInLabel) lines.unshift(strings.getString("cards", "lvl" + card.power));
            add(title || language.text("details"), lines);
        }

        public function addItem(item:Object, title:String = null):void {
            if (item is equipType) {
                add(title || item.name, equipment.details(item));
            } else if (item is cardType) {
                addCard(item, false, title);
            } else if (item is spellType) {
                // Reward icons have no selected caster.
                add(title || language.text("details"), "SP" in item ?
                    skills.summonLines(item) : skills.lines(skills.preview(item, null)));
            } else if (item is itemType) {
                var lines:Array = [item.name + ", " + category(item), item.description];
                if (item.cost > 0 && (items.FOOD_SHOP.indexOf(item) >= 0 || items.ITEM_SHOP_3.indexOf(item) >= 0))
                    lines.push(strings.getMenusFile().shop2 + " " + gui.formatNumber(int(item.cost * sellRate)));
                add(title || language.text("details"), lines);
            }
        }
    }
}
