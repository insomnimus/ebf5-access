package {
    public class Buffers {
        public static const ACTIONS:Array = ["buffer.previous", "buffer.next", "buffer.up", "buffer.down"];
        private var locale:Localization;
        private var speak:Function;
        private var entries:Array = [];
        private var selected:int = -1;

        public function Buffers(language:Localization, announce:Function) {
            locale = language;
            speak = announce;
        }

        public function clear():void {
            entries = [];
            selected = -1;
        }

        // Each focused object owns one session. Adding another buffer doesn't
        // change the active buffer or any of the other line cursors.
        public function add(title:String, lines:Array):void {
            var content:Array = [];
            for each (var line:String in lines) {
                if (line && /\S/.test(line)) content.push(line.replace(/\s+/g, " ").replace(/^ | $/g, ""));
            }
            if (content.length) entries.push({title:title, lines:content, index:-1});
        }

        public function input(action:String):void {
            if (!entries.length) {
                speak(locale.text("noBuffer"), true);
                return;
            }
            if (action == "buffer.next" || action == "buffer.previous") {
                var step:int = action == "buffer.next" ? 1 : -1;
                selected = selected < 0 ? 0 : (selected + step + entries.length) % entries.length;
                speak(entries[selected].title, true);
                return;
            }
            if (selected < 0) selected = 0;
            var entry:Object = entries[selected];
            var count:int = entry.lines.length;
            var down:Boolean = action == "buffer.down";
            if (entry.index < 0) entry.index = down ? 0 : count - 1;
            else entry.index = (entry.index + (down ? 1 : -1) + count) % count;
            speak(entry.lines[entry.index], true);
        }
    }
}
