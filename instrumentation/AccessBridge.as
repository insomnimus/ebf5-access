package {
    import flash.display.Sprite;

    // Compiled separately. Only the ABC is included in the game.
    public class AccessBridge extends Sprite {
        public static var listener:Function;
        public static var failures:uint;
        // Plain event data only. Never retain a mod instance or its callbacks here.
        public static var session:Object = {};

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
