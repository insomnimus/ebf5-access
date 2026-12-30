package {
    import flash.display.MovieClip;
    import flash.system.ApplicationDomain;
    import flash.utils.describeType;
    import flash.utils.getTimer;

    public final class RepWorld implements RepHandles {
        private static const FACE:Object = {north:"up", south:"down", east:"right", west:"left"};
        private static const DELTA:Object = {up:-20, down:20, left:-1, right:1};
        private static const KEYS:Object = {"-20":38, "20":40, "-1":37, "1":39};
        private static const WALK_ON:Array = [43,44,45,58];
        private static const GRID:Object = {
            "push block":8, "ice block":25, "switch":13, "glow tile":44,
            ladder:26, shop:31, npc:32, animal:35, chest:5, painting:59,
            door:45, teleporter:43, "super teleporter":58, destination:42,
            bunny:7, warp:7, foe:33, foe2:37, sign:3, sign2:30
        };
        private var game:MovieClip;
        private var config:ModConfig;
        private var locale:Localization;
        private var maps:Object;
        private var data:Object;
        private var items:Object;
        private var ids:Object = {};
        private var actor:Object;
        private var map:Object;
        private var player:Object;
        private var objects:Array;
        private var number:int;
        private var route:RepRoutes;
        private var stops:Array;
        private var remaining:int;
        private var direction:String;
        private var expected:int;
        private var progress:uint;
        private var target:Object;
        private var facing:String;
        private var animation:Object;
        private var last:int;

        public function RepWorld(root:MovieClip, domain:ApplicationDomain, language:Localization, settings:ModConfig) {
            config = settings;
            game = root;
            locale = language;
            maps = domain.getDefinition("Maps");
            data = domain.getDefinition("MapData");
            actor = domain.getDefinition("MapPlayer");
            items = domain.getDefinition("Items");
            for each (var field:XML in describeType(items).variable)
                if (String(field.@type) == "Item") ids["$" + field.@name] = true;
        }

        public function knownItem(id:String):Boolean { return ids["$" + id] === true; }
        public function quantity(id:String):int {
            if (!knownItem(id)) throw new Error(locale.text("rep.absent") + " " + id);
            return items[id].quantity;
        }

        private function get current():Object {
            var state:GameState = new GameState(game);
            return state.allowsMovement && !state.textbox ? state.hud.maps : null;
        }

        public function bind(mapNumber:int):void {
            number = mapNumber;
            if (data.mapNo != number) throw new Error(locale.format("rep.map", String(number), String(data.mapNo)));
            map = current;
            if (!map || !map.stage || !map.player) throw new Error(locale.text("rep.idle"));
            player = map.player;
            objects = map.objectData;
            if (busy || map.path.length || map.moveMap || maps.outOfGrid(player.X, player.Y))
                throw new Error(locale.text("rep.idle"));
            last = here;
        }

        private function get busy():Boolean {
            return map.busy || player.busy || player.boosting || player.sliding ||
                   (animation && animation.stage && animation.isPlaying);
        }

        public function get valid():Boolean {
            return map && map.stage && map == current && map.player == player && objects == map.objectData &&
                   data.mapNo == number && !map.moveMap && !map.path.length &&
                   (stops || (!busy && last == here));
        }

        public function release():void {
            // No future steps or interaction are ever queued in the game.
            map = player = target = animation = null;
            stops = objects = null;
            route = null;
            remaining = 0;
        }

        private function get here():int { return player.X + 20 * player.Y; }
        private static function index(cell:Object):int { return cell.x + 20 * cell.y; }
        private static function point(ref:Object):Object { return {x:ref.X, y:ref.Y}; }

        // Match live instances only. A coordinate can select an occupied
        // offset of a shaped block without changing the block's anchor.
        private function resolve(name:String = null, tile:int = -1):Object {
            if (name && /^instance[0-9]+$/.test(name)) return null;
            var found:Object;
            for each (var entry:Object in objects) {
                if (entry.type == maps.SCENE) continue;
                var ref:Object = entry.ref || (entry.mc ? map.getChildByName(entry.mc) : null);
                if (!ref || (name && ref.name !== name) || ref.X == null || ref.Y == null ||
                    maps.outOfGrid(ref.X, ref.Y)) continue;
                var pos:int = index(point(ref));
                var id:int = map.grid[pos];
                var required:int = MapScanner.REMOVABLE[entry.type];
                if (!required) required = GRID[entry.type];
                if (entry.type == maps.CHEST && (ref.state != 0 || !ref.visible)) continue;
                if (required && required != id) continue;
                var parts:Array = [point(ref)];
                if (entry.type == maps.PUSH_BLOCK && ref.shape) {
                    parts = [];
                    for (var y:int = 0; y < ref.shape.length; ++y)
                        for (var x:int = 0; x < ref.shape[y].length; ++x)
                            if (ref.shape[y][x] && map.grid[pos + 20*y + x] == 8)
                                parts.push({x:ref.X + x, y:ref.Y + y});
                }
                if (!name) {
                    var match:Boolean = false;
                    for each (var part:Object in parts) if (index(part) == tile) match = true;
                    if (!match) continue;
                }
                if (found && found.ref !== ref) throw new Error(locale.text("rep.ambiguous"));
                found = {ref:ref, type:entry.type, parts:parts};
            }
            return found;
        }

        public function position(t:Object):Object {
            if (t.kind == "player") return point(player);
            if (t.kind == "tile") return t.coords;
            var entity:Object = resolve(t.name);
            return entity ? point(entity.ref) : null;
        }

        public function property(t:Object, path:Array):* {
            var cell:Object = position(t);
            if (!cell) throw new Error(locale.text("rep.absent") + " " + t.name);
            if (path[0] == "coords") return path.length == 1 ? cell : path[1] == "x" ? cell.x : cell.y;
            var tile:int = index(cell);
            var entity:Object;
            if (path[0] == "id") return int(map.grid[tile]);
            if (path[0] == "flipped") {
                entity = resolve(t.name);
                if (entity.type == maps.SWITCH && !WorldLabels.isMusicSwitch(entity.ref))
                    return entity.ref.state == 1;
            } else if (map.grid[tile] == 44) {
                if (maps.puzzleData[number]) return true;
                entity = resolve(null, tile);
                if (entity && entity.type == maps.GLOW_TILE)
                    return path[0] == "lit" && Boolean(entity.ref.state);
            }
            throw new Error(locale.text("rep.property") + " " + path[0]);
        }

        public function walkable(cell:Object):Boolean {
            return new RepRoutes(map, items, config).path(cell) != null;
        }

        public function begin(n:Object):Boolean {
            if (n.kind == "turn") {
                var face:String = FACE[n.direction];
                if (player.facing != face) player.face(face);
                if (player.facing != face || here != last) throw new Error(locale.text("rep.failed"));
                return true;
            }
            if (n.kind == "activate" && n.target && n.target.kind == "player") return true;
            if (n.kind == "step" && n.amount == 0) return true;
            route = new RepRoutes(map, items, config);
            stops = [];
            facing = "";
            expected = here;
            if (n.kind == "step") {
                remaining = n.amount;
                direction = FACE[n.direction];
            } else if (n.kind == "move") {
                stops = route.path(n.target);
            } else if (!n.target) {
                facing = player.facing;
                target = capture(ahead(facing), null);
            } else {
                approach(n.target);
            }
            if (!stops) throw new Error(locale.text("noPath"));
            return dispatch();
        }

        private function ahead(face:String):int {
            var tile:int = here + DELTA[face];
            if (tile < 0 || tile >= 240 || Math.abs(tile % 20 - player.X) > 1)
                throw new Error(locale.text("cantWalk"));
            return tile;
        }

        private function capture(tile:int, named:Object):Object {
            var entity:Object = resolve(null, tile);
            var id:int = map.grid[tile];
            if ((!entity && !(id == 44 && maps.puzzleData[number])) ||
                (named && (!entity || entity.ref !== named.ref)))
                throw new Error(locale.text("rep.absent"));
            return {tile:tile, id:id, ref:entity ? entity.ref : null};
        }

        private function approach(t:Object):void {
            var named:Object;
            var cells:Array;
            if (t.kind == "entity") {
                named = resolve(t.name);
                if (!named) throw new Error(locale.text("rep.absent") + " " + t.name);
                cells = named.parts;
            } else cells = [t.kind == "tile" ? t.coords : t];
            stops = null;
            for each (var cell:Object in cells) {
                var candidate:Object = capture(index(cell), named);
                if (WALK_ON.indexOf(candidate.id) >= 0) {
                    if (candidate.tile == here) throw new Error(locale.text("rep.target"));
                    target = candidate;
                    stops = route.path(cell);
                    return;
                }
                for each (var side:Array in MapCursor.APPROACH) {
                    if (!MapCursor.canFace(candidate.id, side[2])) continue;
                    var x:int = cell.x + side[0], y:int = cell.y + side[1];
                    if (maps.outOfGrid(x, y)) continue;
                    var path:Array = route.path({x:x,y:y}, true);
                    if (!path) continue;
                    if (stops && (route.length(path) > route.length(stops) ||
                        (route.length(path) == route.length(stops) && side[2] == "down"))) continue;
                    target = candidate;
                    stops = path;
                    facing = side[2];
                }
            }
        }

        private function checkTarget():void {
            var live:Object = capture(target.tile, null);
            if (live.ref !== target.ref || live.id != target.id) throw new Error(locale.text("rep.target"));
        }

        private function dispatch():Boolean {
            progress = getTimer();
            last = here;
            if (remaining || stops.length) {
                if (target) checkTarget();
                var entry:int;
                if (remaining) {
                    --remaining;
                    expected = entry = ahead(direction);
                } else {
                    expected = stops.pop();
                    entry = route.entry(expected);
                }
                var key:uint = KEYS[entry - here];
                if (!key) throw new Error(locale.text("noPath"));
                Overworld.tap(map, key);
                if (here != entry) throw new Error(locale.text("cantWalk"));
                last = here;
                if (map.grid[expected] == 44) {
                    var glow:Object = resolve(null, expected);
                    if (glow) animation = glow.ref;
                }
                return false;
            }
            if (facing) {
                checkTarget();
                if (!MapCursor.canFace(target.id, facing) || actor.watered ||
                    ahead(facing) != target.tile) throw new Error(locale.text("rep.target"));
                if (player.facing != facing) player.face(facing);
                if (player.facingTile() != target.tile) throw new Error(locale.text("rep.target"));
                if ([8,9,13,15,21,22,23,25,26,54,55,56].indexOf(target.id) >= 0) animation = target.ref;
                facing = "";
                target = null;
                // Same commit as Maps.handleKeys, without latching Enter.
                map.interact = player.facing;
                try {
                    player.interact();
                    if (map.interact && !player.busy && !map.busy && current == map)
                        throw new Error(locale.text("rep.target"));
                } finally { map.interact = ""; }
                return false;
            }
            stops = null;
            target = null;
            route = null;
            return true;
        }

        public function poll():Boolean {
            // Forced movement can continue well beyond a single walking animation.
            if (here != last) {
                last = here;
                progress = getTimer();
            }
            if (uint(getTimer() - progress) >= 10000) throw new Error(locale.text("rep.timeout"));
            if (busy) return false;
            animation = null;
            if (here != expected) throw new Error(locale.format("rep.actual", player.X + "," + player.Y));
            return dispatch();
        }
    }
}
