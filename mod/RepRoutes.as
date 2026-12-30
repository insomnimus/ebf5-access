package {
    // Paths are stacks of settled stops. Use the native route on ordinary
    // terrain. On forced terrain the native graph also contains turns the
    // player cannot make, so collapse those edges before comparing routes.
    internal final class RepRoutes {
        private var map:Object;
        private var ice:Boolean;
        private var conveyors:Boolean;
        private var magnets:Boolean;
        private var origin:int;
        private var nodes:Array;
        private var distances:Array;
        private var previous:Array;
        private var first:Array = [];

        public function RepRoutes(world:Object, inventory:Object, config:ModConfig) {
            map = world;
            ice = !inventory.spikedboots.quantity && !(config.cheatsAvailable && config.disableIceSlipping);
            conveyors = !(config.conveyorsAvailable && config.disableConveyorMovement);
            magnets = Boolean(inventory.magneticboots.quantity);
            origin = map.player.X + 20 * map.player.Y;
        }

        public function path(cell:Object, approach:Boolean = false):Array {
            var end:int = cell.x + 20 * cell.y;
            if (approach && map.grid[end] == 60) return null;
            if (end == origin) return [];
            if (!nodes) {
                var oldNodes:Array = map.nodes;
                var oldPath:Array = map.path;
                var oldResult:Boolean = map.isPath;
                try {
                    map.nodes = [];
                    map.path = [];
                    map.findPath(cell.x, cell.y);
                    nodes = map.nodes;
                    if (!approach && map.isPath && map.path.length < 999) {
                        var ordinary:Boolean = true;
                        for each (var tile:int in map.path)
                            if (forced(map.grid[tile])) ordinary = false;
                        if (ordinary) return map.path;
                    }
                } finally {
                    map.nodes = oldNodes;
                    map.path = oldPath;
                    map.isPath = oldResult;
                }
            }
            if (!distances) search();
            if (distances[end] == null) return null;
            var result:Array = [];
            while (end != origin) {
                result.push(end);
                end = previous[end];
            }
            return result;
        }

        private function forced(id:int):Boolean {
            return (id == 41 && ice) || (conveyors && id >= 50 && id <= 53) || (id >= 62 && id <= 65);
        }

        // A blocked slide stops on its last tile. A cycle never settles.
        private function landing(from:int, to:int):Object {
            var delta:int = to - from;
            var boosting:Boolean = false;
            for (var length:int = 1; length <= nodes.length; ++length) {
                var id:int = nodes[to].value;
                if (conveyors && id >= 50 && id <= 53) {
                    delta = [20,-20,-1,1][id - 50];
                    boosting = true;
                } else if (id >= 62 && id <= 65) {
                    delta = [-20,20,-1,1][id - 62];
                } else if (!forced(id) && !(boosting && (id == 0 || id == 44 || id == 17 ||
                           (id == 6 && !magnets)))) break;
                var next:int = to + delta;
                if (nodes[to].links.indexOf(nodes[next]) < 0) break;
                to = next;
            }
            return length > nodes.length ? null : {tile:to, cost:length};
        }

        private function search():void {
            distances = [];
            previous = [];
            distances[origin] = 0;
            var open:Array = [origin];
            while (open.length) {
                var best:int = 0;
                for (var i:int = 1; i < open.length; ++i)
                    if (distances[open[i]] < distances[open[best]]) best = i;
                var from:int = open.splice(best, 1)[0];
                for each (var link:Object in nodes[from].links) {
                    var stop:Object = landing(from, link.tile);
                    if (!stop) continue;
                    var cost:int = distances[from] + stop.cost;
                    if (distances[stop.tile] != null && distances[stop.tile] <= cost) continue;
                    if (distances[stop.tile] == null) open.push(stop.tile);
                    distances[stop.tile] = cost;
                    previous[stop.tile] = from;
                    first[stop.tile] = link.tile;
                }
            }
        }

        public function entry(stop:int):int { return first[stop] == null ? stop : first[stop]; }
        public function length(path:Array):int {
            return !path.length ? 0 : distances ? distances[path[0]] : path.length;
        }
    }
}
