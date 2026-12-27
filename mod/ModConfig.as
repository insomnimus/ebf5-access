package {
    import flash.desktop.NativeApplication;
    import flash.filesystem.*;

    // Keep unknown settings intact when updating one section.
    public class ModConfig {
        public static const SCANNER_SORTS:Array = ["nearestCursor", "nearest", "alphabetical"];
        private var file:JsonSettings;
        private var data:Object;
        public var userLabels:JsonSettings;
        public var modLabels:Object;

        public function ModConfig() {}

        public function load(record:Function):void {
            // Keep release settings beside the launcher, outside the app: sandbox.
            var root:File = new File(File.applicationDirectory.nativePath).resolvePath("ebf5-access");
            if (NativeApplication.nativeApplication.applicationID == "org.ebf5access.dev") {
                var previous:File = root;
                root = File.applicationStorageDirectory.resolvePath("ebf5-access");
                for each (var path:String in ["config.json", "overworld-name-overrides/mod.json",
                                             "overworld-name-overrides/user.json"]) {
                    var target:File = root.resolvePath(path);
                    var source:File = previous.resolvePath(path);
                    if (!target.exists && source.exists) {
                        target.parent.createDirectory();
                        source.copyTo(target);
                    }
                }
            }
            file = new JsonSettings(root.resolvePath("config.json"), record);
            data = file.load({}, File.applicationStorageDirectory.resolvePath("ebf5-access.json"));
            var folder:File = root.resolvePath("overworld-name-overrides");
            var builtIn:JsonSettings = new JsonSettings(folder.resolvePath("mod.json"), record);
            modLabels = builtIn.load(WorldLabels.BUILT_INS);
            userLabels = new JsonSettings(folder.resolvePath("user.json"), record);
            userLabels.load({});
        }

        public function get follows():Boolean { return data.cursorFollows === true; }

        public function toggleFollow():Boolean { return save("cursorFollows", !follows); }

        public function get skipGround():Boolean { return data.skipGround === true; }

        public function toggleGround():Boolean { return save("skipGround", !skipGround); }

        public function get scannerSort():String {
            return SCANNER_SORTS.indexOf(data.scannerSort) >= 0 ? data.scannerSort : SCANNER_SORTS[0];
        }

        public function get bindings():Object { return data.bindings || {}; }

        public function save(section:String, value:Object):Boolean {
            if (!file.setValue(section, value)) return false;
            data = file.data;
            return true;
        }
    }
}
