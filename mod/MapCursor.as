package {
    import flash.system.ApplicationDomain;

    public class MapCursor {
        private static const DIRECTIONS:Array = ["east","ne","north","nw","west","sw","south","se"];
        private static const ADJACENT:Array = [3,5,7,8,9,13,15,21,22,23,25,26,30,31,32,33,34,35,54,55,56,59];
        // Side offsets and the direction to face from each adjacent tile.
        internal static const APPROACH:Array = [[1,0,"left"],[-1,0,"right"],[0,1,"up"],[0,-1,"down"]];
        private var maps:Object;
        private var options:Object;
        private var locale:Localization;
        private var speak:Function;
        private var config:ModConfig;
        private var footsteps:Footsteps;
        private var sounds:CursorSounds = new CursorSounds();
        private var map:Object;
        private var player:Object;
        private var awaitingArrival:Boolean;
        private var px:int;
        private var py:int;
        private var x:int;
        private var y:int;

        public function MapCursor(domain:ApplicationDomain, language:Localization, announce:Function, settings:ModConfig, steps:Footsteps) {
            footsteps = steps;
            maps = domain.getDefinition("Maps");
            options = domain.getDefinition("Options");
            locale = language;
            speak = announce;
            config = settings;
        }

        public function update(next:Object):void {
            if (!next || !next.player || maps.outOfGrid(next.player.X, next.player.Y)) {
                awaitingArrival = false;
                if (map && !map.stage) player = map = null;
                return;
            }
            var reset:Boolean = map != next || player != next.player;
            if (reset || options.keyboard) awaitingArrival = false;
            map = next;
            player = map.player;
            if (reset || (config.follows && (px != player.X || py != player.Y))) {
                x = player.X;
                y = player.Y;
            }
            px = player.X;
            py = player.Y;
        }

        public function dispose():void {
            sounds.dispose();
            player = map = null;
        }

        private function tile(tx:int, ty:int):int { return map.grid[maps.getTile(tx, ty)]; }

        // Test the terrain separately from the edge used to enter it. A pier
        // can lead to water even when the current player tile cannot.
        private function blocked(value:int):Boolean {
            return !map.tryNode(value, value, "none");
        }

        // The player occupies the tile for feedback without blocking cursor travel.
        public function get column():int { return x; }
        public function get row():int { return y; }

        private function get onPlayer():Boolean { return x == player.X && y == player.Y; }

        private function targetY(x:int, y:int):int {
            var value:int = tile(x, y);
            return (value == 68 || value == 69) && !maps.outOfGrid(x, y + 1) ? y + 1 : y;
        }

        public function labelPoint():Object {
            return {x:x, y:targetY(x, y)};
        }

        public function inspect():Object {
            if (!map || !map.stage) return null;
            var value:int = tile(x, y);
            return {x:x, y:y, tile:value, onPlayer:onPlayer, occupied:onPlayer || blocked(value), follows:config.follows, skipGround:config.skipGround,
                    sounds:sounds.played, sample:sounds.sample};
        }

        private function tileLabel(scanner:MapScanner, x:int, y:int, skipGround:Boolean):String {
            var exit:Object = scanner.exitAt(maps.getTile(x, y));
            if (exit && exit.name) return exit.name;
            var ty:int = targetY(x, y);
            return scanner.cursorLabel(tile(x, ty), x, ty, skipGround);
        }

        public function announceFront(scanner:MapScanner, mode:String):void {
            if (config.announceFront != mode || !map || map.player != player || !player || map.moveMap) return;
            var tx:int = player.X;
            var ty:int = player.Y;
            switch (player.facing) {
                case "left": tx--; break;
                case "right": tx++; break;
                case "up": ty--; break;
                case "down": ty++; break;
                default: return;
            }
            if (maps.outOfGrid(tx, ty)) return;
            var name:String = tileLabel(scanner, tx, ty, mode != "frontBump" && config.skipGround);
            if (name) speak(name, true);
        }

        public function checkArrival(scanner:MapScanner):void {
            if (!awaitingArrival || player.busy || player.boosting || map.path.length) return;
            awaitingArrival = false;
            if (!map.busy) announceFront(scanner, "frontStop");
        }

        private function announce(scanner:MapScanner, prefix:String = ""):void {
            sounds.play(onPlayer || blocked(tile(x, y)), options.sound);
            var name:String = onPlayer ? locale.playerLabel(player.player) : tileLabel(scanner, x, y, config.skipGround);
            if (onPlayer && tile(x, y) == 44) name += ", " + tileLabel(scanner, x, y, false);
            if (!name) {
                if (prefix) speak(prefix, true);
                return;
            }
            speak(prefix ? prefix + ", " + name : name, true);
        }

        public function moveToItem(item:Object):void {
            x = item.x;
            y = item.y;
            sounds.play(onPlayer || blocked(tile(x, y)), options.sound);
            speak(item.name, true);
        }

        private function move(entry:Object, scanner:MapScanner):void {
            var scan:Boolean = entry.move == "scan";
            var step:Boolean = entry.move == "step";
            var origin:int = tile(x, y);
            var obstacle:Boolean = step ? WorldLabels.isWall(origin) : blocked(origin);
            var count:int = 0;
            while (!maps.outOfGrid(x + entry.dx, y + entry.dy)) {
                var value:int = tile(x + entry.dx, y + entry.dy);
                if (!obstacle && step && WorldLabels.isWall(value)) break;
                if (!obstacle && scan && !map.tryNode(value, tile(x, y), entry.dir)) break;
                x += entry.dx;
                y += entry.dy;
                count++;
                if (!scan || (obstacle && !blocked(value))) break;
            }
            var result:String = scan ? locale.format("scanResult", String(count), locale.text(entry.direction)) : "";
            if (count) announce(scanner, result);
            else if (scan) speak(result, true);
            else if (step) footsteps.bump(options.sound, entry.dx);
        }

        public function bearing(tx:int, ty:int, meters:Boolean = false):String {
            var dx:int = tx - px;
            var dy:int = py - ty;
            var distance:int = Math.abs(dx) + Math.abs(dy);
            var sector:int = (Math.round(Math.atan2(dy, dx) * 4 / Math.PI) + 8) % 8;
            if (!distance) return locale.text("here");
            var key:String = meters ? (distance == 1 ? "oneMeter" : "meters") : (distance == 1 ? "oneTile" : "distance");
            return locale.format(key, String(distance), locale.text(DIRECTIONS[sector]));
        }

        public static function canFace(value:int, facing:String):Boolean {
            return ADJACENT.indexOf(value) >= 0 && (facing == "up" || (value != 3 && value != 59));
        }

        public function stopTravel():void {
            // The current step already owns its destination. Cancel only what follows it.
            if (!map || options.keyboard || map.busy || !player.busy || maps.outOfGrid(player.X, player.Y)) return;
            map.path = [];
            map.interact = "";
            map.moveMap = "";
        }

        public function input(entry:Object, scanner:MapScanner):void {
            if (!player || map.player != player || !map.stage || maps.outOfGrid(player.X, player.Y)) return;
            if (entry.move) {
                move(entry, scanner);
                return;
            }
            switch (entry.id) {
                case "cursor.center": x = px; y = py; announce(scanner); break;
                case "cursor.coordinates": speak(x + ", " + y, true); break;
                case "cursor.direction": speak(bearing(x, y), true); break;
                case "cursor.toggleEmpty":
                    speak(locale.text(config.toggleGround() ? (config.skipGround ? "groundOff" : "groundOn") : "settingError"), true);
                    break;
                case "cursor.follow":
                    speak(locale.text(config.toggleFollow() ? (config.follows ? "followOn" : "followOff") : "settingError"), true);
                    break;
                case "cursor.walk": travel(x, y, false); break;
                case "overworld.interactTarget":
                    // Walk to the exact cursor tile, then step across the map boundary.
                    var exit:Object = scanner.exitAt(maps.getTile(x, y));
                    if (exit && exit.edge) {
                        travel(x, y, true, exit.name, false, exit.edge);
                        break;
                    }
                    var ty:int = targetY(x, y);
                    travel(x, ty, true, scanner.interactionName(maps.getTile(x, ty)));
                    break;
            }
        }

        // Maps.select reads the physical mouse. Use its path and facing
        // protocol directly so the game owns movement and arrival effects.
        public function travel(column:int, ty:int, interact:Boolean, name:String = "",
                               scanner:Boolean = false, edge:String = "", targetTiles:Array = null):void {
            if (map.busy || player.busy || player.boosting || maps.outOfGrid(player.X, player.Y)) return;
            var value:int = tile(column, ty);
            var adjacent:Boolean = interact ? ADJACENT.indexOf(value) >= 0 : scanner && blocked(value);
            var approaches:Array = adjacent ? APPROACH : [[0,0,""]];
            if (targetTiles && value == 8) {
                approaches = [];
                for each (var part:Object in targetTiles) {
                    for each (var offset:Array in APPROACH) {
                        var ax:int = part.x + offset[0];
                        var ay:int = part.y + offset[1];
                        if (!maps.outOfGrid(ax, ay) && !blocked(tile(ax, ay)))
                            approaches.push([ax - column, ay - ty, offset[2]]);
                    }
                }
            } else if (targetTiles) {
                // A wide exit can span land and water or be split by obstacles inland.
                approaches = [];
                adjacent = false;
                for each (var point:Object in targetTiles) {
                    if (!blocked(tile(point.x, point.y)))
                        approaches.push([point.x - column, point.y - ty, ""]);
                }
            }
            if (!approaches.length || (!targetTiles && !adjacent && blocked(value))) {
                speak(locale.text("cantWalk"), true);
                return;
            }
            var best:Array;
            var facing:String = "";
            var reuse:Boolean = false;
            var oldPath:Array = map.path;
            var oldResult:Boolean = map.isPath;
            for each (var side:Array in approaches) {
                // Signs and paintings are read from below.
                if (adjacent && interact && !canFace(value, side[2])) continue;
                var tx:int = column + side[0];
                var row:int = ty + side[1];
                if (maps.outOfGrid(tx, row)) continue;
                // findPath writes path and isPath. Its return value is always false.
                map.findPath(tx, row, reuse, adjacent && interact);
                reuse = true;
                if (map.isPath && map.path.length < 999 && (!best || map.path.length < best.length ||
                    (map.path.length == best.length && side[2] != "down"))) {
                    best = map.path;
                    facing = side[2];
                }
            }
            if (!best) {
                map.path = oldPath;
                map.isPath = oldResult;
                speak(locale.text("noPath"), true);
                return;
            }
            if (interact && name && (best.length || facing || edge)) speak(locale.format("interacting", name), true);
            options.keyboard = false;
            map.buttonMode = true;
            map.moveMap = edge;
            map.interact = interact ? facing : "";
            map.path = best;
            map.isPath = true;
            awaitingArrival = best.length > 0 && config.announceFront == "frontStop";
            if (best.length || map.interact || edge) player.move();
        }
    }
}
