package {
    import flash.filesystem.*;

    // A damaged file disables writes only for that file.
    public class JsonSettings {
        private var file:File;
        private var log:Function;
        private var readable:Boolean = true;
        public var data:Object;

        public function JsonSettings(target:File, record:Function) {
            file = target;
            log = record;
        }

        public function load(defaults:Object, legacy:File = null, labels:Boolean = false):Object {
            data = defaults;
            try {
                var source:File = file.exists ? file : legacy;
                if (source && source.exists) {
                    var stream:FileStream = new FileStream();
                    stream.open(source, FileMode.READ);
                    var parsed:*;
                    try { parsed = JSON.parse(stream.readUTFBytes(stream.bytesAvailable)); }
                    finally { stream.close(); }
                    if (!isMap(parsed)) throw new Error("Expected an object");
                    if (!labels) {
                        if ("bindings" in parsed && !isMap(parsed.bindings)) throw new Error("Invalid bindings");
                    } else {
                        for (var key:String in parsed)
                            if (!(parsed[key] is String)) throw new Error("Invalid label " + key);
                    }
                    data = parsed;
                }
                if (!file.exists) write(data);
            } catch (error:Error) {
                readable = false;
                log("Reading " + file.nativePath + ": " + error);
            }
            return data;
        }

        private static function isMap(value:*):Boolean {
            return value != null && typeof value == "object" && !(value is Array);
        }

        public function setValue(key:String, value:Object):Boolean {
            if (!readable) return false;
            var next:Object = {};
            for (var name:String in data) next[name] = data[name];
            if (value == null) delete next[key];
            else next[key] = value;
            if (!write(next)) return false;
            data = next;
            return true;
        }

        private function write(next:Object):Boolean {
            try {
                file.parent.createDirectory();
                var temp:File = file.parent.resolvePath(file.name + ".tmp");
                var stream:FileStream = new FileStream();
                stream.open(temp, FileMode.WRITE);
                try { stream.writeUTFBytes(JSON.stringify(next, null, 2)); }
                finally { stream.close(); }
                temp.moveTo(file, true);
            } catch (error:Error) {
                log("Saving " + file.nativePath + ": " + error);
                return false;
            }
            return true;
        }
    }
}
