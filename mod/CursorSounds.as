package {
    import flash.media.Sound;
    import flash.media.SoundChannel;
    import flash.media.SoundTransform;

    import sounds.*;

    public class CursorSounds {
        public function CursorSounds() {}
        private var banks:Array;
        private var indices:Array = [0, 0];
        private var channel:SoundChannel;
        public var played:uint;
        public var sample:int;

        public function play(occupied:Boolean, volume:int):void {
            if (volume <= 0) return;
            if (!banks) banks = [[new Open1(), new Open2(), new Open3()],
                                 [new Blocked1(), new Blocked2(), new Blocked3()]];
            var group:int = int(occupied);
            var bank:Array = banks[group];
            var index:int = indices[group];
            if (channel) channel.stop();
            channel = Sound(bank[index]).play(0, 0, new SoundTransform(volume / 100));
            if (channel) {
                played++;
                sample = index + 1;
                indices[group] = sample % bank.length;
            }
        }

        public function dispose():void {
            if (channel) channel.stop();
            channel = null;
            banks = null;
        }
    }
}
