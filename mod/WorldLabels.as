package {
    import flash.system.ApplicationDomain;

    public class WorldLabels {
        // Values are localization keys. Templates can wrap the game's own name.
        private static const BUILT_INS:Object = {
            "map:21":"map.outside",
            "map:151":"map.basement",
            "map:152:sign0":"mattConsole",
            "map:152:sign1":"mattPC",
            "map:152:sign2":"mattPC"
        };
        private static const TILES:Object = {
            1:"wall", 2:"ledge", 3:"sign", 4:"goal", 5:"chest", 7:"animal", 8:"block",
            9:"locked", 10:"lily", 11:"lava", 12:"cloud", 13:"switch", 14:"wall",
            15:"torch", 16:"ledge", 17:"ledge", 20:"ledge", 21:"rock", 22:"tree",
            23:"pedestal", 25:"iceBlock", 26:"gap", 30:"sign", 31:"shop", 32:"npc",
            33:"foe", 34:"foe", 35:"animal", 37:"foe", 41:"ice", 42:"teleporter",
            43:"teleporter", 44:"glow", 45:"door", 54:"crystal", 55:"snow", 56:"dirt",
            57:"hazard", 58:"teleporter", 59:"painting", 60:"water", 61:"pier", 62:"rapids", 63:"rapids",
            64:"rapids", 65:"rapids", 68:"wall", 69:"wall"
        };

        private var locale:Localization;
        private var items:Object;
        private var maps:Object;
        private var custom:Object;

        // Optional plain-text overrides. Ownership and persistence stay with the caller.
        public function WorldLabels(domain:ApplicationDomain, language:Localization, overrides:Object = null) {
            locale = language;
            items = domain.getDefinition("Items");
            maps = domain.getDefinition("Maps");
            custom = overrides || {};
        }

        public static function mapKey(mapNo:int):String {
            return "map:" + mapNo;
        }

        // Timeline names follow moving objects. Generated Flash names do not
        // survive reloads, so unnamed features are addressed by location.
        public static function keyAt(mapNo:int, x:int, y:int, ref:Object = null):String {
            var name:String = ref ? ref.name : "";
            if (!name || /^instance\d+$/.test(name)) name = "tile:" + x + "," + y;
            return mapKey(mapNo) + ":" + name;
        }

        public static function isWall(value:int):Boolean {
            return TILES[value] == "wall";
        }

        public function resolve(key:String, fallback:String):String {
            if (custom[key]) return custom[key];
            return BUILT_INS[key] ? locale.format(BUILT_INS[key], fallback) : fallback;
        }

        public function tileName(value:int, ref:Object = null, type:String = "", skipGround:Boolean = false):String {
            if (value == 32 || value == 7) {
                if (type == maps.WARP) return locale.text("tile.warpCat");
                if (type == maps.BUNNY) return locale.text("tile.bunny");
                if (type == maps.NPCMC && ref && ref.data && ref.data.name) return ref.data.name;
            }
            if (value == 5 && ref && ref.secret) return locale.text("secretChest");
            if (skipGround && !TILES[value]) return "";
            return locale.text("tile." + (TILES[value] || "ground"));
        }

        // State belongs to the interaction, even when the object has a custom name.
        public function describe(value:int, name:String):String {
            if (value != 26) return name;
            var ladder:Object = items.stepladder;
            return locale.format(ladder.quantity ? "gap.use" : "gap.requires", name, ladder.name);
        }
    }
}
