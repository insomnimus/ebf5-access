package {
    import flash.system.ApplicationDomain;

    public class WorldLabels {
        private static const TRACK_DIRECTIONS:Array = ["south", "north", "west", "east"];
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
        private var maps:Object;
        private var config:ModConfig;

        public function WorldLabels(domain:ApplicationDomain, language:Localization, settings:ModConfig) {
            locale = language;
            maps = domain.getDefinition("Maps");
            config = settings;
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
            var label:String = config.label(locale.languageCode, key);
            return label ? label.split("{0}").join(fallback) : fallback;
        }

        public static function isMusicSwitch(ref:Object):Boolean {
            return ref && ref.id >= 201 && ref.id <= 209;
        }

        public function tileName(value:int, ref:Object = null, type:String = "", skipGround:Boolean = false):String {
            if (value >= 50 && value <= 53)
                return locale.format("tile.track", locale.text(TRACK_DIRECTIONS[value - 50]));
            if (value == 32 || value == 7) {
                if (type == maps.WARP) return locale.text("tile.warpCat");
                if (type == maps.BUNNY) return locale.text("tile.bunny");
                if (type == maps.NPCMC && ref && ref.data) return Localization.npcName(ref.data.name);
            }
            if (value == 5 && ref && ref.secret) return locale.text("secretChest");
            if (value == 13 && type == maps.SWITCH && isMusicSwitch(ref))
                return locale.text("tile.musicSwitch");
            if (skipGround && !TILES[value]) return "";
            return locale.text("tile." + (TILES[value] || "ground"));
        }

        // State belongs to the interaction, even when the object has a custom name.
        public function describe(value:int, name:String, ref:Object = null):String {
            if (value == 9 && ref && ref.item && ref.item.name)
                return name + " (" + ref.item.name + ")";
            return name;
        }
    }
}
