package {
    // A drag previews positions against the unchanged list. The owner commits
    // the move on drop, so cancelling never needs to undo game state.
    public class MenuDrag {
        private var locale:Localization;
        private var speak:Function;
        private var rows:Array;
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

        private function describe(prefix:String = ""):void {
            var parts:Array = [];
            if (position > 0) parts.push(locale.format("drag.below", rows[position - 1].label));
            if (position + 1 < rows.length) parts.push(locale.format("drag.above", rows[position + 1].label));
            if (prefix) {
                parts.reverse();
                parts.unshift(prefix);
            }
            parts.push(locale.position(position, rows.length));
            speak(parts.join(", "), true);
        }

        public function input(action:String, commit:Function):void {
            if (action == "ui.activate") {
                speak(locale.text("drag.blocked"), true);
            } else if (action == "ui.back" || action == "ui.drag") {
                var drop:Boolean = action == "ui.drag";
                reset();
                if (drop && position != origin) commit(origin, position);
                if (!drop) position = origin;
                speak(locale.text(drop ? "drag.drop" : "drag.cancel"), true);
            } else {
                if (action == "ui.left") action = "ui.up";
                if (action == "ui.right") action = "ui.down";
                position = MenuDriver.move(action, position, rows.length);
                describe();
            }
        }
    }
}
