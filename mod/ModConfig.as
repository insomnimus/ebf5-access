package {
    import flash.filesystem.*;

    // Keep unknown settings intact when updating one section.
    public class ModConfig {
        private var file:File;
        private var data:Object = {};
        private var log:Function;
        private var readable:Boolean = true;

        public function ModConfig() {}

        public function load(record:Function):void {
            log = record;
            file = File.applicationStorageDirectory.resolvePath("ebf5-access.json");
            if (!file.exists) return;
            var stream:FileStream = new FileStream();
            try {
                stream.open(file, FileMode.READ);
                var parsed:*;
                try { parsed = JSON.parse(stream.readUTFBytes(stream.bytesAvailable)); }
                finally { stream.close(); }
                if (!isMap(parsed) || ("bindings" in parsed && !isMap(parsed.bindings)))
                    throw new Error("Invalid config");
                data = parsed;
            } catch (error:Error) {
                // Don't overwrite a damaged file with defaults.
                readable = false;
                log("Reading mod config: " + error);
            }
        }

        private static function isMap(value:*):Boolean {
            return value != null && typeof value == "object" && !(value is Array);
        }

        public function get follows():Boolean { return data.cursorFollows === true; }

        public function toggleFollow():Boolean { return save("cursorFollows", !follows); }

        public function get skipGround():Boolean { return data.skipGround === true; }

        public function toggleGround():Boolean { return save("skipGround", !skipGround); }

        public function get scannerSort():String { return data.scannerSort == "alphabetical" ? "alphabetical" : "nearest"; }

        public function get bindings():Object { return data.bindings || {}; }

        public function save(section:String, value:Object):Boolean {
            if (!readable) return false;
            var next:Object = {};
            for (var name:String in data) next[name] = data[name];
            next[section] = value;
            var temp:File = file.parent.resolvePath(file.name + ".tmp");
            var stream:FileStream = new FileStream();
            try {
                stream.open(temp, FileMode.WRITE);
                try { stream.writeUTFBytes(JSON.stringify(next, null, 2)); }
                finally { stream.close(); }
                temp.moveTo(file, true);
            } catch (error:Error) {
                log("Saving mod config: " + error);
                return false;
            }
            data = next;
            return true;
        }
    }
}
