package {
    // A drag previews positions against the unchanged list. The owner commits
    // the move on drop, so cancelling never needs to undo game state.
    public class MenuDrag {
        protected var locale:Localization;
        private var speak:Function;
        protected var rows:Array;
        public var origin:int;
        public var position:int;

        public function MenuDrag(language:Localization, announce:Function) {
            locale = language;
            speak = announce;
        }

        public function get active():Boolean { return rows != null; }

        public function reset():void { rows = null; }

        public function pick(items:Array, index:int):void {
            if (!items[index].draggable) return;
            rows = items;
            position = origin = index;
            describe(locale.format("drag.pick", rows[index].label));
        }

        protected function destination(picking:Boolean):Array { return []; }

        protected function dropped():String { return locale.text("drag.drop"); }

        private function describe(prefix:String = "", previous:int = -1):void {
            var parts:Array = destination(Boolean(prefix));
            if (prefix) parts.unshift(prefix);
            if (rows[position].section && (previous < 0 || rows[previous].section != rows[position].section))
                parts.unshift(rows[position].section);
            parts.push(locale.position(position, rows.length));
            speak(parts.join(", "), true);
        }

        public function input(action:String, commit:Function):void {
            if (action == "ui.activate") {
                speak(locale.text("drag.blocked"), true);
            } else if (action == "ui.back" || action == "ui.drag") {
                var drop:Boolean = action == "ui.drag";
                var message:String = drop ? dropped() : locale.text("drag.cancel");
                reset();
                if (drop && position != origin) commit();
                if (!drop) position = origin;
                speak(message, true);
            } else {
                if (action == "ui.left") action = "ui.up";
                if (action == "ui.right") action = "ui.down";
                var previous:int = position;
                position = MenuDriver.move(action, position, rows.length);
                if (previous != position || action == "ui.read") describe("", previous);
            }
        }
    }
}
