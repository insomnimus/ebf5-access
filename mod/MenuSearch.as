package {
    // Preview indices always refer to the original rows. Only finishing moves menu focus.
    public class MenuSearch {
        public static const ACTIONS:Array = ["search.finish", "search.cancel", "search.next",
                                             "search.previous", "search.first", "search.last"];
        private var locale:Localization;
        private var speak:Function;
        private var query:String = "";
        private var matches:Array = [];
        private var cursor:int = -1;
        public var items:Array;

        public function MenuSearch(rows:Array, language:Localization, announce:Function) {
            items = rows;
            locale = language;
            speak = announce;
            filter();
        }

        public function get selected():int {
            return matches.length ? matches[Math.max(0, cursor)] : -1;
        }

        public function inspect():Object {
            return {query:query, matches:matches, focused:cursor < 0 ? -1 : selected};
        }

        private function filter():void {
            var needle:String = query.toLowerCase();
            matches = [];
            cursor = -1;
            for (var i:int = 0; i < items.length; i++) {
                var text:String = MenuDriver.itemText(locale, items[i]);
                if (text.toLowerCase().indexOf(needle) >= 0) matches.push(i);
            }
        }

        public function edit(character:uint, erase:Boolean):void {
            if (erase) {
                if (!query.length) return;
                query = query.slice(0, -1);
            } else {
                if (character < 32 || (character >= 127 && character < 160)) return;
                query += String.fromCharCode(character);
            }
            filter();
            if (query.length) navigate("search.first");
            else speak(locale.text("search.prompt"), true);
        }

        public function navigate(action:String):void {
            var count:int = matches.length;
            if (!count) {
                speak(locale.text("search.empty"), true);
                return;
            }
            if (action == "search.first") cursor = 0;
            else if (action == "search.last") cursor = count - 1;
            else if (action == "search.next") cursor = (cursor + 1) % count;
            else cursor = cursor <= 0 ? count - 1 : cursor - 1;
            MenuDriver.announceItem(locale, speak, items, selected);
        }
    }
}
