package {
    import flash.system.ApplicationDomain;
    import flash.utils.Dictionary;

    public class MapScanner {
        private static const CATEGORIES:Array = ["all", "loot", "npcs", "enemies", "exits", "signs", "objects"];
        private static const GROUP:Object = {
            5:1, 7:2, 31:2, 32:2, 35:2, 33:3, 34:3, 37:3,
            42:4, 43:4, 45:4, 58:4, 3:5, 30:5, 59:5,
            4:6, 8:6, 9:6, 13:6, 15:6, 21:6, 22:6, 23:6, 25:6, 26:6, 54:6, 55:6, 56:6
        };
        private var maps:Object;
        private var options:Object;
        private var width:int;
        private var height:int;
        private var locale:Localization;
        private var labels:WorldLabels;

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
            var name:String = Localization.npcName(npc.name);
            if (!slot) return {name:name, location:npc.location};
            var key:String = WorldLabels.mapKey(slot[0]);
            return {name:labels.resolve(key + ":npc" + slot[1], name), location:destinationName(slot[0], npc.location)};
        }
        private var cursorItems:Object = {};
        private var itemLabels:Object = {};
        private var speak:Function;
        private var config:ModConfig;
        private var cursor:MapCursor;
        private var map:Object;
        private var cells:Array = [];
        private var objects:Array;
        private var objectCount:int;
        private var identities:Dictionary;
        private var numbers:Object;
        private var mapData:Object;
        private var area:String;
        private var mazeIndex:int = -1;
        private var footprints:Object;
        private var tracked:Array = [];
        private var glowTiles:Object;
        private var litCount:int;
        private var stateful:Array = [];
        private var items:Array = [];
        private var category:int;
        private var available:Array = [];
        private var targets:Object = {};
        private var exitTargets:Object = {};
        private var mapPlayer:Object;
        private var selected:String;
        private var index:int = -1;
        private var originX:int;
        private var originY:int;
        private var language:int;
        private var sort:String;

        public function MapScanner(domain:ApplicationDomain, language:Localization, announce:Function,
                                   settings:ModConfig, pointer:MapCursor) {
            maps = domain.getDefinition("Maps");
            mapPlayer = domain.getDefinition("MapPlayer");
            mapData = domain.getDefinition("MapData");
            options = domain.getDefinition("Options");
            width = domain.getDefinition("Constants").gridWidth;
            height = domain.getDefinition("Constants").gridHeight;
            locale = language;
            labels = new WorldLabels(domain, language, settings);
            speak = announce;
            config = settings;
            cursor = pointer;
        }

        // Compare the small, fixed-size grid without allocating on idle frames.
        // Moving the sort origin alone only changes distances in the active list.
        public function update(next:Object, force:Boolean = false, announceEntry:Boolean = true):void {
            if (!next || !next.player || maps.outOfGrid(next.player.X, next.player.Y)) {
                if (map && !map.stage) dispose();
                return;
            }
            var room:int = mapData.mapNo == 207 ? mapData.MY * 9 + mapData.MX : -1;
            var entered:Boolean = next != map || room != mazeIndex;
            if (entered) {
                mazeIndex = room;
                map = next;
                identities = new Dictionary(true);
                numbers = {};
                selected = null;
                force = true;
            }
            if (objects != map.objectData) {
                objects = map.objectData;
                force = true;
            }
            if (!entered && glowTiles) updateGlowTiles();
            var grid:Array = map.grid;
            var changed:Boolean = force || language != options.language || objectCount != objects.length;
            // Actors can exchange tiles without changing either tile type.
            for each (var actor:Object in tracked) {
                if (actor.ref.X != actor.x || actor.ref.Y != actor.y) {
                    changed = true;
                    break;
                }
            }
            // Levers and pedestals can change state without changing their grid tile.
            for each (var object:Object in stateful) {
                if (object.ref.state != object.state) {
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
            var mode:String = config.scannerSort;
            var x:int = mode == "nearestCursor" ? cursor.column : map.player.X;
            var y:int = mode == "nearestCursor" ? cursor.row : map.player.Y;
            if (!changed && sort == mode && originX == x && originY == y) return;
            originX = x;
            originY = y;
            language = options.language;
            if (changed) {
                area = currentName();
                if (entered && announceEntry) announceMapName();
                cells = grid.slice(0, width * height);
                rebuild();
            }
            for each (var item:Object in items) {
                item.distance = Math.abs(item.x - originX) + Math.abs(item.y - originY);
                // Keep one identity for a wide exit or block but target its closest tile.
                if (footprints[item.id]) {
                    item.distance = int.MAX_VALUE;
                    for each (var tile:Object in footprints[item.id]) {
                        var distance:int = Math.abs(tile.x - originX) + Math.abs(tile.y - originY);
                        if (distance >= item.distance) continue;
                        item.distance = distance;
                        item.x = tile.x;
                        item.y = tile.y;
                    }
                }
            }
            if (!changed && sort == "alphabetical" && sort == mode) return;
            sort = mode;
            if (sort != "alphabetical") items.sortOn(["distance","id"], [Array.NUMERIC,0]);
            else items.sortOn(["name","id"], [Array.CASEINSENSITIVE,0]);
            index = -1;
            for (i = 0; i < items.length; i++) if (items[i].id == selected) index = i;
        }

        public function worldMapName(x:int, y:int):String {
            return labels.resolve(WorldLabels.mapKey(maps.mapMatrix[y][x]), nameAt(x, y));
        }

        private function nameAt(x:int, y:int):String {
            // Map 50 shares its generic dungeon entrance label with maps 36 and 117.
            if (x == 8 && y == 5) return locale.mapName(mapData.MINESHAFT_MAZE);
            var row:Array = maps.mapNames[y];
            return row && row[x] ? locale.mapName(row[x]) : "";
        }

        public function announceMapName():void {
            if (area) speak(area, true);
        }

        private function currentName():String {
            if (mapData.mapNo == 207) return mazeName(mapData.MX, mapData.MY);
            var coords:Array = maps.minimapCoords;
            var name:String = nameAt(coords[0], coords[1]) || locale.mapName(mapData.area);
            return labels.resolve(WorldLabels.mapKey(mapData.mapNo), name);
        }

        // Map 207 reuses one timeline for the entire wrapping 9 by 9 grid.
        private static function mazeCoordinate(x:int, y:int):String {
            return "ABCDEFGHI".charAt(x) + (y + 1);
        }

        private function roomKey():String {
            if (mapData.mapNo == 207) return "map:207:" + mazeCoordinate(mapData.MX, mapData.MY);
            return WorldLabels.mapKey(mapData.mapNo);
        }

        private function mazeName(x:int, y:int):String {
            var coordinate:String = mazeCoordinate(x, y);
            var name:String = labels.resolve("map:207", locale.mapName(mapData.MINESHAFT_MAZE));
            return labels.resolve("map:207:" + coordinate, locale.format("map.mazeRoom", name, coordinate));
        }

        // Interior maps set their minimap location only after entry in MapData.
        private static const INTERIORS:Object = {
            18:[3,5], 19:[3,4], 20:[4,3], 59:[4,3], 137:[4,0],
            150:[0,5], 151:[0,5], 152:[1,5], 153:[2,4], 154:[2,4], 155:[2,4],
            156:[2,2], 157:[2,2], 159:[0,0], 160:[2,0], 161:[0,0], 162:[2,0],
            163:[1,0], 164:[1,0], 165:[1,0], 166:[2,3], 167:[2,3], 168:[3,8],
            169:[10,3], 170:[9,3], 171:[10,3], 172:[9,4], 173:[9,1], 174:[9,0],
            175:[10,4], 177:[10,2], 178:[5,1], 179:[5,0], 180:[8,1], 181:[7,0],
            182:[7,1], 183:[5,7], 184:[3,7], 185:[3,7], 186:[5,7], 187:[4,7],
            189:[8,7], 197:[10,7], 198:[10,7], 322:[10,0], 323:[7,5], 324:[2,3],
            326:[8,7], 327:[0,8], 329:[5,1], 330:[5,1], 331:[2,2], 332:[10,2],
            335:[0,0], 336:[2,0], 337:[9,3], 338:[9,3], 339:[9,3]
        };

        public function macroMapName(id:int):String {
            if (id == mapData.mapNo) return currentName();
            var fallback:String = id == 17 ? locale.mapName(mapData.WARP_ZONE)
                : id == 310 ? locale.mapName(mapData.THE_SEA) : String(id);
            return destinationName(id, fallback);
        }

        private function destinationName(id:int, fallback:String):String {
            if (id <= 0) return fallback;
            var coords:Array = INTERIORS[id];
            var name:String;
            // The entrance and side rooms set MX and MY to their return ladder.
            if (id == 207) return mazeName(mapData.MX, mapData.MY);
            if (id >= 200 && id <= 206) name = locale.mapName(mapData.FREEZEFLAME_DUNGEON);
            else if (id >= 208 && id <= 210) name = locale.mapName(mapData.MINESHAFT_MAZE);
            else if (id == 333) name = locale.mapName(mapData.RAINBOW_RIVER);
            else if (coords) name = nameAt(coords[0], coords[1]);
            else {
                for (var y:int = 0; y < maps.mapNames.length; y++) {
                    var x:int = maps.mapMatrix[y].indexOf(id);
                    if (x >= 0) {
                        name = nameAt(x, y);
                        break;
                    }
                }
            }
            return labels.resolve(WorldLabels.mapKey(id), name || fallback);
        }

        // Maps.warp indexes these destinations by the cat's ID. Outside the
        // Warp Zone every cat returns there. Maps 17 and 310 lack minimap names.
        private static const WARP_DESTINATIONS:Array = [38,22,32,47,83,104,113,66,60,125,197,310];

        private function warpCatName(cat:Object, fallback:String):String {
            if (!cat || cat.ID < 0 || cat.ID >= WARP_DESTINATIONS.length) return fallback;
            var id:int = mapData.mapNo == 17 ? WARP_DESTINATIONS[cat.ID] : 17;
            var areaName:String = id == 17 ? locale.mapName(mapData.WARP_ZONE)
                : id == 310 ? locale.mapName(mapData.THE_SEA) : "";
            var destination:String = destinationName(id, areaName);
            return destination ? locale.format("warpCatTo", destination) : fallback;
        }

        private function exitName(edge:String):String {
            var x:int = maps.mapX;
            var y:int = maps.mapY;
            if (mapData.mapNo == 207) {
                x = mapData.MX + (edge == "left" ? -1 : edge == "right" ? 1 : 0);
                y = mapData.MY + (edge == "up" ? -1 : edge == "down" ? 1 : 0);
                return mazeName((x + 9) % 9, (y + 9) % 9);
            }
            if (!(y == 6 && x >= 11 && x <= 16) && y < 10) {
                x += edge == "left" ? -1 : edge == "right" ? 1 : 0;
                y += edge == "up" ? -1 : edge == "down" ? 1 : 0;
                var row:Array = maps.mapMatrix[y];
                if (row) return destinationName(row[x], locale.text("exitName"));
            }
            return locale.text("exitName");
        }

        // Timeline names carry game IDs. Flash's generated instance numbers
        // change across runs, so use the first tile for unnamed objects instead.
        private function identity(ref:Object, tile:int):String {
            if (!identities[ref]) {
                var key:String = ref.name;
                if (!key || /^instance\d+$/.test(key)) key = "object";
                identities[ref] = key + "#" + tile;
            }
            return identities[ref];
        }

        private function add(group:int, ref:Object, x:int, y:int, name:String, usable:Boolean,
                             value:int = 0, generic:Boolean = true, edge:String = ""):Object {
            var tile:int = y * width + x;
            var id:String = ref ? identity(ref, tile) : (edge ? "edge" + tile : "tile" + value + "#" + tile);
            var key:String = WorldLabels.keyAt(mapData.mapNo, x, y, ref);
            if (group == 4 && ref && /^door\d+$/.test(ref.name)) {
                var link:Array = mapData.doorLinks[int(ref.name.substr(4))];
                if (link) name = destinationName(link[0], name);
            }
            var base:String = labels.resolve(key, name);
            var description:String = labels.describe(value, base, ref);
            itemLabels[id] = {labelKey:key, base:base, fallback:name, cursorName:description, value:value};
            var item:Object = {id:id, labelKey:key, x:x, y:y, name:description, usable:usable, edge:edge, group:group, generic:generic};
            items.push(item);
            return item;
        }

        private static function compareIds(a:Object, b:Object):Number {
            var left:Array = /^(.*?)(\d*)(?:#(\d+))?$/.exec(a.id);
            var right:Array = /^(.*?)(\d*)(?:#(\d+))?$/.exec(b.id);
            if (left[1] != right[1]) return left[1] < right[1] ? -1 : 1;
            return int(left[2]) - int(right[2]) || int(left[3]) - int(right[3]);
        }

        private function assignNumbers(candidates:Array):void {
            var groups:Object = {};
            for each (var item:Object in candidates) {
                var key:String = ":" + item.name;
                if (!groups[key]) groups[key] = [];
                groups[key].push(item);
            }
            // Assign in game ID order on entry, then append new arrivals without
            // reusing a removed item's number, even when only one item remains.
            for (key in groups) {
                var group:Array = groups[key];
                // A wide exit's first open tile can change as the grid updates.
                // Number edge exits only when there are names to distinguish.
                if (group.length == 1 && group[0].edge) continue;
                if (!numbers[key]) numbers[key] = {count:0};
                var slots:Object = numbers[key];
                group.sort(compareIds);
                for each (item in group) {
                    if (!slots[item.id]) slots[item.id] = ++slots.count;
                }
                if (slots.count > 1) {
                    for each (item in group) item.name += " " + slots[item.id];
                }
            }
        }

        private function numberItems(candidates:Array):void {
            var filtered:Array = [];
            available = [true];
            // Keep the numbered names available even outside the selected category.
            targets = {};
            exitTargets = {};
            for each (var item:Object in items) {
                if (item.generic) candidates.push(item);
                // Every tile of a wide exit or block shares its final numbered name.
                for each (var point:Object in (footprints[item.id] || [item])) {
                    var pos:int = point.y * width + point.x;
                    if (item.group == 4) exitTargets[pos] = item;
                    if (itemLabels[item.id].value || item.edge) cursorItems[pos] = itemLabels[item.id];
                    if (item.usable && !item.edge) targets[pos] = item;
                }
                available[item.group] = true;
                if (!category || category == item.group) filtered.push(item);
                delete item.group;
                delete item.generic;
            }
            assignNumbers(candidates);
            // Keep both lever positions in the same numbering group.
            for each (var entry:Object in stateful) {
                if (!entry.lever) continue;
                item = entry.lever;
                item.name = locale.format(entry.state == 1 ? "lever.flipped" : "lever.unflipped", item.name);
                itemLabels[item.id].cursorName = item.name;
            }
            // Availability controls category cycling, not the current filter.
            items = filtered;
            if (!items.length) selected = null;
        }

        // An edge direction selects a single destination on a given map.
        // Doors use the game's destination map and landing coordinates.
        private function mergeExits():void {
            var tiles:Object = {};
            for each (var item:Object in items) {
                if (item.edge) item.route = item.edge;
                else if (item.group == 4 && /^door\d/.test(item.id)) {
                    var link:Array = mapData.doorLinks[int(item.id.split("#")[0].substr(4))];
                    item.route = link ? link.slice(0, 3).join(",") : item.id.split("#")[0];
                }
                if (item.route) tiles[item.y * width + item.x] = item;
            }
            var merged:Array = [];
            for each (item in items) {
                if (!item.route) {
                    merged.push(item);
                    continue;
                }
                var start:int = item.y * width + item.x;
                if (!tiles[start]) continue;
                var run:Array = [item];
                delete tiles[start];
                for (var j:int = 0; j < run.length; j++) {
                    var tile:Object = run[j];
                    var pos:int = tile.y * width + tile.x;
                    for each (var step:int in [-width, width, -1, 1]) {
                        var other:Object = tiles[pos + step];
                        if (!other || other.route != item.route || Math.abs(other.x - tile.x) > 1) continue;
                        run.push(other);
                        delete tiles[pos + step];
                    }
                }
                if (run.length > 1) {
                    // The representative moves as the player moves. Keep the original tile.
                    run[0] = {x:item.x, y:item.y};
                    footprints[item.id] = run;
                }
                delete item.route;
                merged.push(item);
            }
            items = merged;
        }

        private function enemyLabel(ref:Object, defeated:Boolean = false):String {
            // Mirror gridfoe's FoeIcon selection. Never infer hidden enemies from battle waves.
            var icons:Array = options.altFoes && mapData.battleIconsAlt ? mapData.battleIconsAlt : mapData.battleIcons;
            if (icons && ref && /^foe\d+$/.test(ref.name) && ref.holder) {
                var slot:int = int(ref.name.substring(3));
                if (defeated && maps.foeJumps[slot]) return locale.text("tile.ambush");
                if (defeated || (ref.visible && ref.i && ref.holder.visible)) {
                    if (icons[slot] === "mimic") return locale.text("tile.mimic");
                    if (icons[slot] is Class) return locale.foeName(icons[slot]);
                }
            }
            return locale.text("tile.foe");
        }

        // These objects still register in objectData after their tile is cleared.
        internal static const REMOVABLE:Object = {
            "key block":9, torch:15, rock:21, tree:22, pedestal:23, crystal:54, snow:55, dirt:56
        };

        private function reserve(list:Array, ref:Object, x:int, y:int, value:int, name:String = null):void {
            var tile:int = y * width + x;
            var key:String = WorldLabels.keyAt(mapData.mapNo, x, y, ref);
            var base:String = labels.resolve(key, name || labels.tileName(value, ref));
            list.push({id:ref ? identity(ref, tile) : "tile" + value + "#" + tile,
                       name:labels.describe(value, base, ref)});
        }

        // Bridged gaps and defeated foes skip addObject on subsequent visits.
        // Match saved slots to actual map instances, including respawning foes.
        private function reserveCleared(list:Array, data:Array, prefix:String, value:int):void {
            if (!data) return;
            for (var n:int = 0; n < data.length; n++) {
                if (data[n] != 2 && !(value == 33 && data[n] == 3)) continue;
                var ref:Object = map.getChildByName(prefix + n);
                if (!ref || maps.outOfGrid(ref.X, ref.Y)) continue;
                reserve(list, ref, ref.X, ref.Y, value, value == 33 ? enemyLabel(ref, true) : null);
            }
        }

        // The game clears every lit tile on a repeat. Speak one result per step.
        private function updateGlowTiles():void {
            var lit:int = 0;
            var total:int = 0;
            for each (var tile:Object in glowTiles) {
                total++;
                if (tile.state) lit++;
            }
            if (lit == litCount) return;
            litCount = lit;
            if (!lit) speak(locale.text("glow.reset"), true);
            else if (maps.puzzleData[mapData.mapNo]) speak(locale.text("glow.done"), true);
            else speak(locale.format("glow.progress", String(lit), String(total)), true);
        }

        private function rebuild():void {
            glowTiles = null;
            litCount = 0;
            footprints = {};
            cursorItems = {};
            itemLabels = {};
            var covered:Object = {};
            items = [];
            objectCount = objects.length;
            tracked.length = 0;
            stateful.length = 0;
            var refs:Object = {};
            var types:Object = {};
            var reserved:Array = [];
            reserveCleared(reserved, maps.ladderData[mapData.mapNo], "ladder", 26);
            reserveCleared(reserved, maps.foeData[mapData.mapNo], "foe", 33);
            for each (var entry:Object in objects) {
                if (entry.type == maps.SCENE) continue;
                var ref:Object = entry.ref || (entry.mc ? map.getChildByName(entry.mc) : null);
                if (!ref) continue;
                if (entry.type == maps.CHEST && (ref.state != 0 || !ref.visible)) {
                    var cx:int = ref.x / 50;
                    var cy:int = (ref.y - 15) / 40;
                    if (maps.outOfGrid(cx, cy)) continue;
                    // Opened chests can lack grid coordinates on re-entry. Reserve
                    // their place by timeline ID without creating a scanner target.
                    var chestName:String = ref.secret || ref.alpha == 0 ? locale.text("secretChest") : locale.text("tile.chest");
                    reserve(reserved, ref, cx, cy, 5, chestName);
                    if (cells[cy * width + cx] == 5) covered[cy * width + cx] = true;
                    if (ref.state == -1) stateful.push({ref:ref, state:ref.state});
                    continue;
                }
                if (ref.X == null || ref.Y == null || maps.outOfGrid(ref.X, ref.Y)) continue;
                var tile:int = ref.Y * width + ref.X;
                if (entry.type == maps.GLOW_TILE) {
                    if (!glowTiles) glowTiles = {};
                    glowTiles[tile] = ref;
                    if (ref.state) litCount++;
                    continue;
                }
                var original:int = REMOVABLE[entry.type];
                if (original && cells[tile] != original) {
                    reserve(reserved, ref, ref.X, ref.Y, original);
                    continue;
                }
                if (entry.type == maps.PED && ref.type) {
                    // A reusable pedestal can belong to either group on entry.
                    reserve(reserved, ref, ref.X, ref.Y, 23,
                            locale.text(ref.state == 1 ? "tile.emptyPedestal" : "tile.pedestal"));
                }
                refs[tile] = ref;
                types[tile] = entry.type;
                // The game's shape is a mask anchored at the block's origin.
                if (entry.type == maps.PUSH_BLOCK && ref.shape && cells[tile] == 8) {
                    var parts:Array = [];
                    for (var dy:int = 0; dy < ref.shape.length; dy++) {
                        for (var dx:int = 0; dx < ref.shape[dy].length; dx++) {
                            if (!ref.shape[dy][dx]) continue;
                            var pos:int = tile + dy * width + dx;
                            if (cells[pos] != 8) continue;
                            if (pos != tile) covered[pos] = true;
                            parts.push({x:ref.X + dx, y:ref.Y + dy});
                        }
                    }
                    if (parts.length > 1) footprints[identity(ref, tile)] = parts;
                }
                if (entry.type == maps.NPCMC || entry.type == maps.FOE || entry.type == maps.ANIMAL)
                    tracked.push({ref:ref, x:ref.X, y:ref.Y});
            }
            // Ambushers register their interaction only after jumping out.
            for (var n:int = 0; n < maps.foeJumps.length; n++) {
                if (!maps.foeJumps[n]) continue;
                ref = map.getChildByName("foe" + n);
                if (ref && ref.i && !maps.outOfGrid(ref.X, ref.Y) && cells[ref.Y * width + ref.X] != 33)
                    add(3, ref, ref.X, ref.Y, locale.text("tile.ambush"), false);
            }
            // Both push spaces and goals use tile 4. Only goals register in blockPuzzle.
            var marks:Object = {};
            for each (var goal:Array in map.blockPuzzle) {
                tile = goal[1] * width + goal[0];
                marks[tile] = true;
                if (cells[tile] != 4) reserve(reserved, null, goal[0], goal[1], 4, locale.text("tile.xMark"));
            }
            for (var i:int = 0; i < cells.length; i++) {
                if (covered[i] || (cells[i] == 4 && !marks[i])) continue;
                var value:int = cells[i];
                var group:int = GROUP[value];
                var x:int = i % width;
                var y:int = i / width;
                if (group) {
                    ref = refs[i];
                    if (value == 5 && ref && ref.state != 0) continue;
                    if (value == 23 && types[i] == maps.PED) {
                        stateful.push({ref:ref, state:ref.state});
                        // Only reusable pedestals remain interactive when empty.
                        if (ref.state == 1) add(1, ref, x, y, locale.text("tile.pedestal"), true, value);
                        else if (ref.type) add(group, ref, x, y, locale.text("tile.emptyPedestal"), true, value);
                        continue;
                    }
                    var name:String = value == 4 ? locale.text("tile.xMark")
                        : group == 3 && types[i] == maps.FOE
                        ? enemyLabel(ref) : labels.tileName(value, ref, types[i]);
                    if (types[i] == maps.WARP) name = warpCatName(ref, name);
                    var named:Boolean = (value == 32 || value == 7) && ref && ref.data &&
                        (types[i] == maps.NPCMC || ref.data.name);
                    var item:Object = add(group, ref, x, y, name, value != 4 && value != 42, value, !named);
                    if (value == 13 && types[i] == maps.SWITCH && !WorldLabels.isMusicSwitch(ref))
                        stateful.push({ref:ref, state:ref.state, lever:item});
                } else if (x == 0 || y == 0 || x == width-1 || y == height-1) {
                    var edge:String = x == 0 ? "left" : x == width-1 ? "right" : y == 0 ? "up" : "down";
                    if (map.isEdge(x, y, edge)) add(4, null, x, y, exitName(edge), true, 0, true, edge);
                }
            }
            mergeExits();
            numberItems(reserved);
        }

        public function cursorLabel(value:int, x:int, y:int, skipGround:Boolean):String {
            var tile:int = y * width + x;
            if (value == 8 && targets[tile]) return targets[tile].name;
            if (cursorItems[tile]) return cursorItems[tile].cursorName;
            var key:String = WorldLabels.keyAt(mapData.mapNo, x, y);
            var name:String = labels.resolve(key, labels.tileName(value, null, "", skipGround));
            if (value != 44) return name;
            // Solved maps skip GlowTile registration when revisited.
            if (maps.puzzleData[mapData.mapNo]) return locale.format("glow.solved", name);
            var ref:Object = glowTiles && glowTiles[tile];
            return locale.format(ref && ref.state ? "glow.lit" : "glow.unlit", name);
        }

        public function labelTarget(action:String):Object {
            if (!map || !map.stage || !map.player || maps.outOfGrid(map.player.X, map.player.Y)) return null;
            if (action.indexOf("Map") >= 0)
                return {labelKey:roomKey(), base:area, mapLabel:true};
            if (action.indexOf("Cursor") >= 0) {
                var point:Object = cursor.labelPoint();
                var item:Object = cursorItems[point.y * width + point.x];
                if (item) return item;
                var key:String = WorldLabels.keyAt(mapData.mapNo, point.x, point.y);
                var fallback:String = labels.tileName(cells[point.y * width + point.x]);
                return {labelKey:key, fallback:fallback, base:labels.resolve(key, fallback)};
            }
            if (index >= 0) return itemLabels[items[index].id];
            speak(locale.text("noSelection"), true);
            return null;
        }

        public function saveLabel(target:Object, value:String):void {
            if (!config.userLabels(locale.languageCode).setValue(target.labelKey, value)) {
                speak(locale.text("settingError"), true);
                return;
            }
            update(map, true);
            var name:String = target.mapLabel ? area : labels.resolve(target.labelKey, target.fallback);
            speak(locale.text(value == null ? "labelReset" : "labelSaved") + ". " + name, true);
        }

        public function exitAt(tile:int):Object {
            return exitTargets[tile];
        }

        public function interactionName(tile:int, facing:String = ""):String {
            var item:Object = targets[tile];
            if (!item || mapPlayer.watered) return "";
            var value:int = map.grid[tile];
            if (facing && !MapCursor.canFace(value, facing)) return "";
            return item.name;
        }

        public function dispose():void {
            map = objects = null;
            identities = null;
            numbers = null;
            glowTiles = null;
            footprints = null;
            tracked.length = 0;
            stateful.length = 0;
        }

        public function inspect():Object {
            if (!map || !map.stage) return null;
            return {mapName:area, category:CATEGORIES[category], sort:sort, index:index, items:items};
        }

        public function input(entry:Object):void {
            var action:String = entry.id;
            if (!map || !map.stage || !map.player || maps.outOfGrid(map.player.X, map.player.Y)) return;
            if (action == "scanner.sort") {
                var modes:Array = ModConfig.SCANNER_SORTS;
                var next:int = (modes.indexOf(config.scannerSort) + 1) % modes.length;
                if (!config.save("scannerSort", modes[next])) {
                    speak(locale.text("settingError"), true);
                    return;
                }
                update(map);
                speak(locale.text(sort), true);
                return;
            }
            var change:Boolean = action == "scanner.nextCategory" || action == "scanner.previousCategory";
            update(map);
            if (entry.category) {
                var requested:int = CATEGORIES.indexOf(entry.category);
                if (!available[requested]) {
                    speak(locale.format("scan.empty", locale.text("scan." + entry.category)), true);
                    return;
                }
                change = category != requested;
                category = requested;
            } else if (change) {
                var step:int = action == "scanner.nextCategory" ? 1 : -1;
                do {
                    category = (category + step + CATEGORIES.length) % CATEGORIES.length;
                } while (!available[category]);
            }
            if (change) {
                selected = null;
                update(map, true);
            }
            if (!items.length) {
                speak(locale.format("scan.empty", locale.text("scan." + CATEGORIES[category])), true);
                return;
            }
            if (action == "scanner.walk" || action == "overworld.interactTarget" || action == "cursor.toScanner") {
                if (index < 0) {
                    speak(locale.text("noSelection"), true);
                    return;
                }
                var target:Object = items[index];
                if (action == "cursor.toScanner") {
                    cursor.moveToItem(target);
                    return;
                }
                var interact:Boolean = action == "overworld.interactTarget";
                if (interact && !target.usable) speak(locale.format("cantInteract", target.name), true);
                else cursor.travel(target.x, target.y, interact, mapPlayer.watered ? "" : target.name,
                                   true, interact ? target.edge : "", footprints[target.id]);
                return;
            }
            var previous:Boolean = action == "scanner.previous" || entry.previous;
            if (index < 0) index = previous ? items.length - 1 : 0;
            else index = (index + (previous ? -1 : 1) + items.length) % items.length;
            var item:Object = items[index];
            selected = item.id;
            var message:String = item.name + ", " + cursor.bearing(item.x, item.y, true);
            if (change && !entry.category)
                message = locale.text("scan." + CATEGORIES[category]) + ", " + items.length + ", " + message;
            speak(message + ", " + locale.position(index, items.length), true);
        }
    }
}
