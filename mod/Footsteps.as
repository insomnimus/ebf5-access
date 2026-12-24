package {
    import flash.media.Sound;
    import flash.media.SoundChannel;
    import flash.media.SoundTransform;
    import sounds.*;

    public class Footsteps {
        public function Footsteps() {}
        private var samples:Array;
        private var last:int = -1;
        private var channel:SoundChannel;
        private var wall:Sound;
        private var bumpChannel:SoundChannel;
        public var bumps:uint;
        public var bumpGains:Object;
        private var player:Object;
        private var map:int;
        private var x:int;
        private var y:int;
        public var played:uint;

        public function bump(volume:int, pan:int):void {
            if (volume <= 0) return;
            if (!wall) wall = new WallBump();
            if (bumpChannel) bumpChannel.stop();
            bumpChannel = wall.play(0, 0, new SoundTransform(volume / 100, pan));
            if (bumpChannel) {
                bumps++;
                var t:SoundTransform = bumpChannel.soundTransform;
                bumpGains = {left:t.leftToLeft, right:t.rightToRight};
            }
        }

        public function update(next:Object, number:int, volume:int):void {
            // Watch actual tile changes so mouse paths and keyboard moves agree.
            if (next && next == player && number == map && volume > 0 &&
                Math.abs(next.X - x) + Math.abs(next.Y - y) == 1) {
                if (!samples) samples = [new Step0(), new Step1(), new Step2(), new Step3(), new Step4()];
                var index:int;
                do {
                    index = int(Math.random() * samples.length);
                } while (index == last);
                last = index;
                if (channel) channel.stop();
                channel = Sound(samples[index]).play(0, 0, new SoundTransform(volume / 100));
                if (channel) played++;
            }
            player = next;
            map = number;
            if (next) {
                x = next.X;
                y = next.Y;
            }
        }

        public function dispose():void {
            if (bumpChannel) bumpChannel.stop();
            bumpChannel = null;
            wall = null;
            if (channel) channel.stop();
            channel = null;
            player = null;
            samples = null;
        }
    }
}
