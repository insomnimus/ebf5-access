package {
    import flash.system.ApplicationDomain;
    import flash.utils.Dictionary;

    public class MapScanner {
        private static const CATEGORIES:Array = ["all", "loot", "npcs", "enemies", "exits", "signs", "objects"];
        private static const GROUP:Object = {
            5:1, 7:2, 31:2, 32:2, 35:2, 33:3, 34:3, 37:3,
            42:4, 43:4, 45:4, 58:4, 3:5, 30:5, 59:5,
            4:6, 8:6, 9:6, 13:6, 15:6, 21:6, 22:6, 23:6, 25:6, 26:6, 44:6, 54:6, 55:6, 56:6
        };
        private var maps:Object;
        private var options:Object;
        private var width:int;
        private var height:int;
        private var locale:Localization;
        private var speak:Function;
        private var config:ModConfig;
        private var cursor:MapCursor;
        private var map:Object;
        private var cells:Array = [];
        private var objects:Array;
        private var objectCount:int;
        private var identities:Dictionary;
        private var nextId:int;
        private var tracked:Array = [];
        private var items:Array = [];
        private var category:int;
        private var selected:String;
        private var index:int = -1;
        private var px:int;
        private var py:int;
        private var language:int;
        private var sort:String;

        public function MapScanner(domain:ApplicationDomain, language:Localization, announce:Function,
                                   settings:ModConfig, pointer:MapCursor) {
            maps = domain.getDefinition("Maps");
            options = domain.getDefinition("Options");
            width = domain.getDefinition("Constants").gridWidth;
            height = domain.getDefinition("Constants").gridHeight;
            locale = language;
            speak = announce;
            config = settings;
            cursor = pointer;
        }

        // Compare the small, fixed-size grid without allocating on idle frames.
        // Player movement alone only changes distances in the active list.
        public function update(next:Object, force:Boolean = false):void {
            if (!next || !next.player || maps.outOfGrid(next.player.X, next.player.Y)) {
                if (map && !map.stage) dispose();
                return;
            }
            if (next != map) {
                map = next;
                identities = new Dictionary(true);
                nextId = 0;
                selected = null;
                force = true;
            }
            if (objects != map.objectData) {
                objects = map.objectData;
                force = true;
            }
            var grid:Array = map.grid;
            var changed:Boolean = force || language != options.language || objectCount != objects.length;
            // Actors can exchange tiles without changing either tile type.
            for each (var actor:Object in tracked) {
                if (actor.ref.X != actor.x || actor.ref.Y != actor.y) {
                    changed = true;
                    break;
                }
            }
            if (!changed) {
                for (var i:int = 0; i < width * height; i++) {
                    if (cells[i] !== grid[i]) {
                        changed = true;
                        break;
                    }
                }
            }
            var moved:Boolean = px != map.player.X || py != map.player.Y;
            if (!changed && !moved && sort == config.scannerSort) return;
            px = map.player.X;
            py = map.player.Y;
            language = options.language;
            if (changed) {
                cells = grid.slice(0, width * height);
                rebuild();
            }
            for each (var item:Object in items)
                item.distance = Math.abs(item.x - px) + Math.abs(item.y - py);
            if (!changed && sort == "alphabetical" && sort == config.scannerSort) return;
            sort = config.scannerSort;
            if (sort == "nearest") items.sortOn(["distance","id"], [Array.NUMERIC,0]);
            else items.sortOn(["name","id"], [Array.CASEINSENSITIVE,0]);
            index = -1;
            for (i = 0; i < items.length; i++) if (items[i].id == selected) index = i;
        }

        // Instance names need not be unique. Keep a per-map ID even when
        // two actors of the same type trade places or the list is rebuilt.
        private function identity(ref:Object):String {
            if (!identities[ref]) identities[ref] = ref.name + "#" + (++nextId);
            return identities[ref];
        }

        private function add(group:int, id:String, x:int, y:int, name:String, usable:Boolean, edge:String = ""):void {
            if (!category || category == group)
                items.push({id:id, x:x, y:y, name:name, usable:usable, edge:edge});
        }

        private function rebuild():void {
            items = [];
            objectCount = objects.length;
            tracked.length = 0;
            var refs:Object = {};
            var doors:Object = {};
            var signs:Object = {};
            for each (var entry:Object in objects) {
                if (entry.type == maps.SCENE) continue;
                var ref:Object = entry.ref || (entry.mc ? map.getChildByName(entry.mc) : null);
                if (!ref) continue;
                if (entry.type == maps.CHEST && ref.state == -1) {
                    var cx:int = ref.x / 50;
                    var cy:int = (ref.y - 15) / 40;
                    if (!maps.outOfGrid(cx, cy)) add(1, identity(ref), cx, cy, locale.text("hiddenChest"), false);
                    continue;
                }
                if (ref.X == null || ref.Y == null || maps.outOfGrid(ref.X, ref.Y)) continue;
                var tile:int = ref.Y * width + ref.X;
                refs[tile] = ref;
                if (entry.type == maps.SIGN2 && (entry.data == "mattConsole" || entry.data == "mattPC"))
                    signs[tile] = locale.text(entry.data);
                if (entry.type == maps.NPCMC || entry.type == maps.FOE || entry.type == maps.ANIMAL)
                    tracked.push({ref:ref, x:ref.X, y:ref.Y});
            }
            // Ambushers register their interaction only after jumping out.
            for (var n:int = 0; n < maps.foeJumps.length; n++) {
                if (!maps.foeJumps[n]) continue;
                ref = map.getChildByName("foe" + n);
                if (ref && ref.i && !maps.outOfGrid(ref.X, ref.Y) && cells[ref.Y * width + ref.X] != 33)
                    add(3, identity(ref), ref.X, ref.Y, locale.text("tile.foe"), false);
            }
            for (var i:int = 0; i < cells.length; i++) {
                var value:int = cells[i];
                var group:int = GROUP[value];
                var x:int = i % width;
                var y:int = i / width;
                if (group) {
                    if (category && category != group) continue;
                    ref = refs[i];
                    // Several trigger tiles can lead through the same door.
                    if (value == 45 && ref) {
                        if (doors[ref.name]) continue;
                        doors[ref.name] = true;
                    }
                    if (value == 5 && ref && ref.state != 0) continue;
                    var name:String = signs[i] || cursor.label(value, x, y);
                    if (value == 5 && ref && ref.secret) name = locale.text("secretChest");
                    var id:String = ref ? identity(ref) : "tile" + i + "-" + value;
                    if (value == 45 && ref) id = ref.name;
                    add(group, id, x, y, name, value != 4 && value != 42);
                } else if ((!category || category == 4) && (x == 0 || y == 0 || x == width-1 || y == height-1)) {
                    var edge:String = x == 0 ? "left" : x == width-1 ? "right" : y == 0 ? "up" : "down";
                    if (map.isEdge(x, y, edge)) add(4, "edge" + i, x, y, locale.text("exitName"), true, edge);
                }
            }
        }

        public function dispose():void {
            map = objects = null;
            identities = null;
            tracked.length = 0;
        }

        public function inspect():Object {
            if (!map || !map.stage) return null;
            return {category:CATEGORIES[category], sort:sort, index:index, items:items};
        }

        public function input(action:String):void {
            if (!map || !map.stage || !map.player || maps.outOfGrid(map.player.X, map.player.Y)) return;
            if (action == "scanner.sort") {
                if (!config.save("scannerSort", config.scannerSort == "nearest" ? "alphabetical" : "nearest")) {
                    speak(locale.text("settingError"), true);
                    return;
                }
                update(map);
                speak(locale.text(sort), true);
                return;
            }
            var change:Boolean = action == "scanner.nextCategory" || action == "scanner.previousCategory";
            if (change) {
                category = (category + (action == "scanner.nextCategory" ? 1 : -1) + CATEGORIES.length) % CATEGORIES.length;
                selected = null;
            }
            update(map, change);
            var prefix:String = change ? locale.text("scan." + CATEGORIES[category]) + ", " : "";
            if (!items.length) {
                speak(prefix + locale.text("noItems"), true);
                return;
            }
            if (action == "scanner.walk" || action == "scanner.interact" || action == "cursor.toScanner") {
                if (index < 0) {
                    speak(locale.text("noSelection"), true);
                    return;
                }
                var target:Object = items[index];
                if (action == "cursor.toScanner") {
                    cursor.moveToItem(target);
                    return;
                }
                var interact:Boolean = action == "scanner.interact";
                if (interact && !target.usable) speak(locale.format("cantInteract", target.name), true);
                else cursor.travel(target.x, target.y, interact, true, interact ? target.edge : "");
                return;
            }
            var previous:Boolean = action == "scanner.previous";
            if (index < 0) index = previous ? items.length - 1 : 0;
            else index = (index + (previous ? -1 : 1) + items.length) % items.length;
            var item:Object = items[index];
            selected = item.id;
            speak(prefix + item.name + ", " + cursor.bearing(item.x, item.y, true) + ", " +
                  locale.position(index, items.length), true);
        }
    }
}
