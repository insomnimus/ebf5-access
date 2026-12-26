package {
    import flash.media.Sound;
    import flash.media.SoundChannel;
    import flash.media.SoundTransform;
    import sounds.*;

    public class InterfaceSounds {
        private var options:Object;
        private var samples:Object = {
            tabChange:new TabChange(), menuOpen:new MenuOpen(), menuClose:new MenuClose(), selection:new MenuSelection(),
            dialogueBegin:new DialogueBegin(), dialogueEnd:new DialogueEnd()
        };
        private var channels:Object = {};
        public var counts:Object = {tabChange:0, menuOpen:0, menuClose:0, selection:0, dialogueBegin:0, dialogueEnd:0};

        public function InterfaceSounds(settings:Object) {
            options = settings;
        }

        private var previousMapPage:String;

        public function updateMap(next:String):void {
            if (previousMapPage != null && previousMapPage != next) {
                var closing:Boolean = !next || previousMapPage.indexOf(next + "/") == 0;
                play(closing ? "menuClose" : "menuOpen");
            }
            previousMapPage = next;
        }

        public function play(id:String):void {
            if (options.sound <= 0) return;
            if (channels[id]) channels[id].stop();
            channels[id] = Sound(samples[id]).play(0, 0, new SoundTransform(options.sound / 100));
            if (channels[id]) counts[id]++;
        }

        public function dispose():void {
            for each (var channel:SoundChannel in channels) if (channel) channel.stop();
            channels = {};
        }
    }
}
