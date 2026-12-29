package {
    import flash.desktop.NativeApplication;
    import flash.filesystem.*;

    // Keep unknown settings intact when updating one section.
    public class ModConfig {
        public static const SCANNER_SORTS:Array = ["nearestCursor", "nearest", "alphabetical"];
        public static const FRONT_MODES:Array = ["frontOff", "frontStep", "frontStop", "frontBump"];
        private var file:JsonSettings;
        private var data:Object;
        private var bridge:Object;
        private var labelFolder:File;
        private var labelsByLanguage:Object;
        private var log:Function;
        public var modLabels:Object;

        public function ModConfig() {}

        public function load(record:Function):void {
            // Keep release settings beside the launcher, outside the app: sandbox.
            var root:File = new File(File.applicationDirectory.nativePath).resolvePath("ebf5-access");
            var builtIn:JsonSettings = new JsonSettings(root.resolvePath("overworld-name-overrides/mod.json"), record);
            modLabels = builtIn.load({});
            if (NativeApplication.nativeApplication.applicationID == "org.ebf5access.dev") {
                var previous:File = root;
                root = File.applicationStorageDirectory.resolvePath("ebf5-access");
                for each (var path:String in ["config.json", "overworld-name-overrides/user.json"]) {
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
            log = record;
            labelFolder = root.resolvePath("overworld-name-overrides");
            labelsByLanguage = {};
            // Keep the original as a backup. An empty English file also counts as migrated.
            var legacy:File = labelFolder.resolvePath("user.json");
            var english:File = labelFolder.resolvePath("user.en.json");
            if (legacy.exists && !english.exists) {
                try { legacy.copyTo(english); }
                catch (error:Error) { log("Migrating " + legacy.nativePath + ": " + error); }
            }
        }

        public function userLabels(code:String):JsonSettings {
            if (!labelsByLanguage[code]) {
                var labels:JsonSettings = new JsonSettings(labelFolder.resolvePath("user." + code + ".json"), log);
                labels.load({});
                labelsByLanguage[code] = labels;
            }
            return labelsByLanguage[code];
        }

        public function attachCheats(gameBridge:Object):void {
            bridge = gameBridge;
            bridge.disableIceSlipping = disableIceSlipping;
            if (conveyorsAvailable) bridge.disableConveyorMovement = disableConveyorMovement;
        }

        public function get cheatsAvailable():Boolean { return bridge != null; }
        public function get conveyorsAvailable():Boolean { return bridge && "disableConveyorMovement" in bridge; }
        public function get disableConveyorMovement():Boolean { return data.disableConveyorMovement === true; }
        public function get disableIceSlipping():Boolean { return data.disableIceSlipping === true; }

        public function get follows():Boolean { return data.cursorFollows === true; }

        public function toggleFollow():Boolean { return save("cursorFollows", !follows); }

        public function get skipGround():Boolean { return data.skipGround === true; }

        public function get announceFront():String {
            return FRONT_MODES.indexOf(data.announceFront) >= 0 ? data.announceFront : FRONT_MODES[0];
        }

        public function toggleGround():Boolean { return save("skipGround", !skipGround); }

        public function get announceCombatItems():Boolean { return data.announceCombatItems !== false; }

        public function get announceWeatherEffects():Boolean { return data.announceWeatherEffects !== false; }

        public function get announceAttackSkills():Boolean { return data.announceAttackSkills !== false; }
        public function get announceGearEffects():Boolean { return data.announceGearEffects !== false; }

        public function get announceDamageType():Boolean { return data.announceDamageType !== false; }
        public function get announceDamageElement():Boolean { return data.announceDamageElement !== false; }

        public function get scannerSort():String {
            return SCANNER_SORTS.indexOf(data.scannerSort) >= 0 ? data.scannerSort : SCANNER_SORTS[0];
        }

        public function get bindings():Object { return data.bindings || {}; }

        public function save(section:String, value:Object):Boolean {
            if (!file.setValue(section, value)) return false;
            data = file.data;
            if (bridge && (section == "disableIceSlipping" || section == "disableConveyorMovement"))
                attachCheats(bridge);
            return true;
        }
    }
}
