package {
    import flash.display.Sprite;

    // Compiled separately. Only the ABC is included in the game.
    public class AccessBridge extends Sprite {
        public static var listener:Function;
        public static var failures:uint;
        public static var disableIceSlipping:Boolean;
        public static var disableConveyorMovement:Boolean;

        public static function conveyorTile(tile:int, player:Object):int {
            if (!disableConveyorMovement) return tile;
            // Momentum can carry the player over ordinary ground between tracks.
            player.boosting = false;
            return 0;
        }

        public static function iceGrip(boots:int):int {
            return disableIceSlipping ? 1 : boots;
        }
        // Plain event data only. Never retain a mod instance or its callbacks here.
        public static var session:Object = {};

        // The wrapper probe can fail more than once, even after startup.
        private static var restored:Boolean;
        public static function restoreOptions(options:Object):void {
            if (restored) return;
            restored = true;
            options.load();
            if (options.fullscreenMode) {
                // load restores the flag. Let the standalone toggle apply it to the stage.
                options.fullscreenMode = false;
                options.toggleFullscreen();
            }
        }

        public static function granted(item:Object, source:String, field:String, before:int):void {
            var amount:int = int(item[field]) - before;
            if (amount > 0) emit("itemObtained", item, source, amount);
        }

        public static function emit(kind:String, receiver:Object, ...args):void {
            if (listener == null) return;
            try {
                listener(kind, receiver, args);
            } catch (error:*) {
                ++failures;
            }
        }
    }
}
