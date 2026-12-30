package {
    import flash.system.ApplicationDomain;

    public class WorldMapPage {
        private static const WIDTH:int = 11;
        private static const HEIGHT:int = 10;
        // Matching openings on the two screens' shared border, excluding corners.
        // Also link (5,4) and (6,4) via Iron Fortress Passage (map 59),
        // which connects their doors but has no world map cell of its own.
        // Bit 1 = east, bit 2 = south. These are geographic links, independent
        // of temporary obstacles and equipment. Read west/north from the neighbor.
        private static const LINKS:Array = [
            "11032111102", "33030333332", "33331111132", "33123332232", "31332111032",
            "13333333332", "33333133130", "32333332332", "33233333332", "11111111110"
        ];

        private var maps:Object;
        private var save:Object;
        private var npcs:Object;
        private var markerClass:Class;
        private var scanner:MapScanner;
        private var locale:Localization;
        private var speak:Function;
        private var hud:Object;
        private var menu:Object;
        private var bindings:Object = {};
        private var commands:Array = ["mod.open", "ui.back"];
        private var cell:int;
        private var users:Boolean;
        private var selected:Object;

        public function WorldMapPage(domain:ApplicationDomain, language:Localization, announce:Function, reader:MapScanner) {
            maps = domain.getDefinition("Maps");
            save = domain.getDefinition("SaveData");
            npcs = domain.getDefinition("NPCs");
            markerClass = domain.getDefinition("Marker") as Class;
            scanner = reader;
            locale = language;
            speak = announce;
            for each (var entry:Object in KeyBindings.actions) {
                if (entry.mode != "worldMap") continue;
                bindings[entry.id] = entry;
                commands.push(entry.id);
            }
        }

        public function update(next:Object, restore:Boolean):void {
            if (next != hud) {
                hud = next;
                menu = hud ? hud.minimapMenu : null;
                selected = null;
                users = false;
                if (menu) focus(player);
            } else if (menu && restore) focus(cell);
        }

        public function actions():Array { return commands.concat(); }

        public function inspect():Object {
            return {screen:"overworld.map", focused:0, actions:actions(),
                    items:[{id:"overworld.map", role:"text", label:describe(), value:""}],
                    x:cell % WIDTH + 1, y:int(cell / WIDTH) + 1,
                    category:users ? "userMarkers" : "questMarkers"};
        }

        private function get player():int {
            var coords:Array = maps.minimapCoords;
            return coords[0] >= 0 && coords[0] < WIDTH && coords[1] >= 0 && coords[1] < HEIGHT
                ? coords[1] * WIDTH + coords[0] : -1;
        }

        private function coordinates(index:int):String {
            return (index % WIDTH + 1) + "," + (int(index / WIDTH) + 1);
        }

        // Native markers store mouse coordinates offset from their visible tip.
        private function cellAt(px:Number, py:Number):int {
            var origin:Object = menu.segments[0];
            var x:int = Math.max(0, Math.min(WIDTH - 1, Math.floor((px - origin.x) / 87)));
            var y:int = Math.max(0, Math.min(HEIGHT - 1, Math.floor((py - origin.y) / 44)));
            return y * WIDTH + x;
        }

        private function get goal():int { return cellAt(menu.arrow.x, menu.arrow.y); }

        private function nameAt(index:int):String {
            if (menu.segments[index].currentFrame == 2) return locale.text("worldMap.unexplored");
            return scanner.worldMapName(index % WIDTH, int(index / WIDTH));
        }

        // The five Warp Zone quests have no world map star. Hidden stars still
        // locate accepted quests whose requirements haven't been met yet.
        private function quests(readyOnly:Boolean):Array {
            var result:Array = [];
            for (var i:int = 0; i < 37; i++) {
                var star:Object = i < 33 ? menu["star" + i] : menu["newstar" + (i - 33)];
                var npc:Object = npcs.questList[i < 33 ? i : i + 5];
                if (!npc.flag || !npc.flag2 || (readyOnly && !star.visible)) continue;
                result.push({ref:npc, cell:cellAt(star.x, star.y), name:scanner.worldLabels.quest(npc).name});
            }
            return result;
        }

        private function markers():Array {
            var result:Array = [];
            for (var i:int = 0; i < menu.numChildren; i++) {
                var item:Object = menu.getChildAt(i);
                if (item is markerClass && save.markerData[item.ID][2] < 4)
                    result.push({ref:item, cell:cellAt(item.x - 72, item.y - 32), name:locale.text("worldMap.marker")});
            }
            return result;
        }

        private function markerHere():Object {
            var found:Object;
            for each (var item:Object in markers()) {
                if (item.cell != cell) continue;
                found = item.ref;
                if (found == selected) break;
            }
            return found;
        }

        private function describe():String {
            var parts:Array = [nameAt(cell)];
            if (cell == goal) parts.push(locale.text("worldMap.objective"));
            if (markerHere()) parts.push(locale.text("worldMap.marker"));
            var names:Array = [];
            for each (var quest:Object in quests(false)) if (quest.cell == cell) names.push(quest.name);
            if (names.length) parts.push(locale.format("worldMap.quests", names.join(", ")));
            var description:String = parts.join(", ");
            if (cell == player) description += "; " + locale.text("worldMap.here");
            return description + ", " + coordinates(cell);
        }

        private function focus(index:int):void {
            cell = index < 0 ? 0 : index;
            speak(describe(), true);
        }

        private function move(entry:Object):void {
            var x:int = cell % WIDTH + entry.dx;
            var y:int = int(cell / WIDTH) + entry.dy;
            if (x < 0 || x >= WIDTH || y < 0 || y >= HEIGHT) return;
            if (entry.move == "connected") {
                var left:int = Math.min(x, cell % WIDTH);
                var top:int = Math.min(y, int(cell / WIDTH));
                var links:int = int(LINKS[top].charAt(left));
                if (!(links & (entry.dx ? 1 : 2))) {
                    speak(locale.text("worldMap.blocked"), true);
                    return;
                }
            }
            focus(y * WIDTH + x);
        }

        private function scan(action:String):void {
            var category:Boolean = action.indexOf("Category") >= 0;
            if (category) users = !users;
            if (action.indexOf("Quest") >= 0) users = false;
            if (action.indexOf("Marker") >= 0) users = true;
            var items:Array = users ? markers() : quests(true);
            var label:String = locale.text(users ? "worldMap.userMarkers" : "worldMap.questMarkers");
            var index:int = -1;
            for (var i:int = 0; i < items.length; i++) if (items[i].ref == selected) index = i;
            if (action == "worldMap.toScanner") {
                if (index >= 0) focus(items[index].cell);
                else speak(locale.text("noSelection"), true);
                return;
            }
            if (!items.length) {
                selected = null;
                speak(locale.format("scan.empty", label), true);
                return;
            }
            var backwards:Boolean = !category && action.indexOf("previous") >= 0;
            if (index < 0) index = backwards ? items.length - 1 : 0;
            else index = (index + (backwards ? -1 : 1) + items.length) % items.length;
            var item:Object = items[index];
            selected = item.ref;
            speak((category ? label + ", " : "") + item.name + ", " + nameAt(item.cell) + ", " +
                  coordinates(item.cell) + ", " + locale.position(index, items.length), true);
        }

        private function editMarker(remove:Boolean):void {
            var marker:Object = markerHere();
            if (remove) {
                if (!marker) {
                    speak(locale.format("scan.empty", locale.text("worldMap.userMarkers")), true);
                    return;
                }
                // Match Marker.frame4 and keep IDs stable for other mouse markers.
                save.markerData[marker.ID][2] = 4;
                menu.removeChild(marker);
                if (selected == marker) selected = null;
                speak(locale.text("worldMap.deleted"), true);
                return;
            }
            if (!marker) {
                var segment:Object = menu.segments[cell];
                marker = new markerClass();
                marker.x = int(segment.x + 43 + 72);
                marker.y = int(segment.y + 22 + 32);
                marker.ID = save.markerData.length;
                save.markerData.push([marker.x, marker.y, 1]);
                menu.markerCount = save.markerData.length;
                menu.addChild(marker);
            }
            focus(cell);
        }

        public function input(action:String, destination:int = -1):void {
            switch (action) {
                case "ui.back":
                case "worldMap.back": hud.closeMenus(); break;
                case "worldMap.center": focus(player); break;
                case "worldMap.goal": focus(goal); break;
                case "worldMap.coordinates": speak(coordinates(cell), true); break;
                case "worldMap.create":
                case "worldMap.remove": editMarker(action == "worldMap.remove"); break;
                default:
                    if (bindings[action].move) move(bindings[action]);
                    else scan(action);
            }
        }
    }
}
