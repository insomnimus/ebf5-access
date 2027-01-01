package {
    import flash.desktop.NativeApplication;
    import flash.filesystem.*;

    // Keep unknown settings intact when updating one section.
    public class ModConfig {
        public static const SCANNER_SORTS:Array = ["nearestCursor", "nearest", "alphabetical"];
        public static const FRONT_MODES:Array = ["frontOff", "frontStep", "frontStop", "frontBump"];
        public static const MACRO_LEVELS:Array = ["quiet", "default", "actions", "verbose"];
        public static const SEASONS:Array = ["off", "lunar", "valentines", "easter", "halloween", "christmas"];
        public var root:File;
        public var seasonChanged:Function;

        public function get forceSeason():String {
            return SEASONS.indexOf(data.forceSeason) >= 0 ? data.forceSeason : "off";
        }

        public function get macroVerbosity():String {
            return MACRO_LEVELS.indexOf(data.macroVerbosity) >= 0 ? data.macroVerbosity : "default";
        }

        private var file:JsonSettings;
        private var data:Object;
        private var bridge:Object;
        private var factoryLabels:Object;
        private var labelsByLanguage:Object;

        public function ModConfig() {}

        public function load(record:Function):void {
            // Resolve native paths outside the app: sandbox.
            root = new File(File.applicationDirectory.nativePath).resolvePath("ebf5-access");
            var user:File = root.resolvePath("user");
            var factory:File = root.resolvePath("factory");
            var previous:File = NativeApplication.nativeApplication.applicationID == "org.ebf5access.dev"
                ? File.applicationStorageDirectory.resolvePath("ebf5-access") : root;

            function oldFile(path:String):File {
                var source:File = previous.resolvePath(path);
                return source.exists ? source : root.resolvePath(path);
            }

            file = new JsonSettings(user.resolvePath("config.json"), record);
            var legacy:File = oldFile("config.json");
            if (!legacy.exists) legacy = File.applicationStorageDirectory.resolvePath("ebf5-access.json");
            data = file.load({}, legacy);

            // Import every language so a backup of user/ includes all custom names.
            factoryLabels = {};
            labelsByLanguage = {};
            for each (var code:String in Localization.CODES) {
                var path:String = "overworld-name-overrides/" + code + ".json";
                var labels:JsonSettings = new JsonSettings(user.resolvePath(path), record);
                legacy = oldFile("overworld-name-overrides/user." + code + ".json");
                if (code == "en" && !legacy.exists) legacy = oldFile("overworld-name-overrides/user.json");
                labels.load({}, legacy, true);
                labelsByLanguage[code] = labels;

                var stock:File = factory.resolvePath(path);
                factoryLabels[code] = stock.exists ? new JsonSettings(stock, record).load({}, null, true) : {};
            }
        }

        public function userLabels(code:String):JsonSettings {
            return labelsByLanguage[code];
        }

        public function label(code:String, key:String):String {
            return userLabels(code).data[key] || factoryLabels[code][key];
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

        public function get announcePlayerActions():Boolean { return data.announcePlayerActions !== false; }
        public function get announceAllyDamageHitCount():Boolean { return data.announceAllyDamageHitCount !== false; }
        public function get announceEnemyDamageHitCount():Boolean { return data.announceEnemyDamageHitCount !== false; }

        public function get announceCombatItems():Boolean { return data.announceCombatItems !== false; }

        public function get announceWeatherEffects():Boolean { return data.announceWeatherEffects !== false; }

        public function get announceAttackSkills():Boolean { return data.announceAttackSkills !== false; }
        public function get announceGearEffects():Boolean { return data.announceGearEffects !== false; }

        public function get announceEnemyDamageType():Boolean {
            return ("announceEnemyDamageType" in data ? data.announceEnemyDamageType : data.announceDamageType) !== false;
        }
        public function get announceAllyDamageType():Boolean {
            return ("announceAllyDamageType" in data ? data.announceAllyDamageType : data.announceDamageType) !== false;
        }
        public function get announceEnemyDamageElement():Boolean {
            return ("announceEnemyDamageElement" in data ? data.announceEnemyDamageElement : data.announceDamageElement) !== false;
        }
        public function get announceAllyDamageElement():Boolean {
            return ("announceAllyDamageElement" in data ? data.announceAllyDamageElement : data.announceDamageElement) !== false;
        }

        public function get scannerSort():String {
            return SCANNER_SORTS.indexOf(data.scannerSort) >= 0 ? data.scannerSort : SCANNER_SORTS[0];
        }

        public function get bindings():Object { return data.bindings || {}; }

        public function save(section:String, value:Object):Boolean {
            if (!file.setValue(section, value)) return false;
            data = file.data;
            if (section == "forceSeason" && seasonChanged != null) seasonChanged(forceSeason);
            if (bridge && (section == "disableIceSlipping" || section == "disableConveyorMovement"))
                attachCheats(bridge);
            return true;
        }
    }
}
