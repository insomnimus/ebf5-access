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
        private var items:Object;
        private var maps:Object;
        private var config:ModConfig;

        public function WorldLabels(domain:ApplicationDomain, language:Localization, settings:ModConfig) {
            locale = language;
            items = domain.getDefinition("Items");
            maps = domain.getDefinition("Maps");
            config = settings;
        }

        public static function mapKey(mapNo:int):String {
            return "map:" + mapNo;
        }

        // MapData.initNPC assigns these map numbers and timeline slots. Quest
        // records retain only a localized region, which may span several maps.
        private static const QUEST_SLOTS:Object = {
            bessie:[25,1], molly:[25,0], mungus:[35,3], indy:[31,0], osho:[38,3],
            wohehiv:[32,0], moody:[28,0], jorma:[45,0], erika:[47,0], aniki:[96,0],
            rebel:[57,0], xavi:[57,1], akira:[56,2], kiev:[323,0], jerry:[21,0],
            pablo:[63,0], randy:[65,0], lenk:[68,1], izumi:[71,0], rami:[85,0],
            angela:[180,0], goth:[77,0], weeb:[60,0], maya:[98,0], fizz:[61,0],
            king:[105,0], gina:[89,0], shione:[185,1], jessica:[185,2], kirsan:[92,0],
            maka:[114,0], albrecht:[116,1], roku:[116,0], wakizashi:[123,0], canela:[113,0],
            sam:[126,0], sparky:[126,1], amy:[17,1], bunni:[17,0], jack:[17,3],
            sally:[17,2], lunar:[17,7]
        };

        public function quest(npc:Object):Object {
            var slot:Array = QUEST_SLOTS[npc.nameID];
            if (!slot) return {name:npc.name, location:npc.location};
            var key:String = mapKey(slot[0]);
            return {name:resolve(key + ":npc" + slot[1], npc.name), location:resolve(key, npc.location)};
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
            var custom:String = config.userLabels(locale.languageCode).data[key];
            var builtIn:String = config.modLabels[key];
            if (custom || !builtIn) return custom || fallback;
            var separator:int = builtIn.indexOf(":");
            if (separator < 0) return locale.format(builtIn, fallback);
            return locale.format(builtIn.substring(0, separator), fallback, builtIn.substr(separator + 1));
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
                if (type == maps.NPCMC && ref && ref.data && ref.data.name) return ref.data.name;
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
            if (value != 26) return name;
            var ladder:Object = items.stepladder;
            return locale.format(ladder.quantity ? "gap.use" : "gap.requires", name, ladder.name);
        }
    }
}
