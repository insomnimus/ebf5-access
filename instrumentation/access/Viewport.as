package access {
    import flash.desktop.*;
    import flash.display.*;
    import flash.events.*;
    import flash.filesystem.*;
    import flash.net.URLRequest;
    import flash.system.*;

    // Replaces only the wrapper's HTML viewport. Keep its window, Steam and save handlers.
    public class Viewport extends Sprite {
        private var game:Loader = new Loader();
        private var mod:Loader = new Loader();
        private var helper:NativeProcess;
        private var w:Number = 1000;
        private var h:Number = 560;

        public function Viewport() {}

        override public function set width(value:Number):void { w = value; resize(); }
        override public function set height(value:Number):void { h = value; resize(); }
        override public function get width():Number { return w; }
        override public function get height():Number { return h; }

        private function resize():void {
            var scale:Number = Math.min(w / 1000, h / 560);
            game.scaleX = game.scaleY = scale;
            game.x = (w - 1000 * scale) / 2;
            game.y = (h - 560 * scale) / 2;
        }

        public function load(unused:URLRequest):void {
            addChild(game);
            NativeApplication.nativeApplication.addEventListener(Event.EXITING, close);
            game.contentLoaderInfo.addEventListener(Event.INIT, ready);
            game.contentLoaderInfo.addEventListener(IOErrorEvent.IO_ERROR, failed);
            // Both the wrapper and game define Main. Give the game its own domain.
            game.load(new URLRequest("app:/Epic Battle Fantasy 5.swf"),
                      new LoaderContext(false, new ApplicationDomain(null)));
        }

        private function ready(e:Event):void {
            resize();
            mod.contentLoaderInfo.addEventListener(Event.COMPLETE, activate);
            mod.contentLoaderInfo.addEventListener(IOErrorEvent.IO_ERROR, failed);
            mod.load(new URLRequest("app:/ebf5-access/AccessMod.swf"),
                     new LoaderContext(false, new ApplicationDomain(game.contentLoaderInfo.applicationDomain)));
        }

        private function activate(e:Event):void {
            try {
                Object(mod.content).start(game.content, game.contentLoaderInfo.applicationDomain, record, speak);
                record("Mod initialized");
            } catch (error:Error) { record("Startup failed " + error); }
        }

        private function record(message:String):void {
            try {
                var stream:FileStream = new FileStream();
                stream.open(File.applicationStorageDirectory.resolvePath("ebf5-access.log"), FileMode.APPEND);
                try { stream.writeUTFBytes(message.substr(0, 2048) + "\n"); }
                finally { stream.close(); }
            } catch (error:Error) { trace(error); }
        }

        private function failed(e:Event):void { record(e.toString()); }
        private function drain(e:ProgressEvent):void {
            var p:NativeProcess = NativeProcess(e.target);
            record(p.standardError.readUTFBytes(p.standardError.bytesAvailable));
        }

        private function speak(text:String, interrupt:Boolean = true):void {
            try {
                if (!helper || !helper.running) {
                    var info:NativeProcessStartupInfo = new NativeProcessStartupInfo();
                    info.executable = File.applicationDirectory.resolvePath("ebf5-access/speech/ebf5-speech.exe");
                    info.workingDirectory = info.executable.parent;
                    helper = new NativeProcess();
                    helper.addEventListener(ProgressEvent.STANDARD_ERROR_DATA, drain);
                    helper.addEventListener(IOErrorEvent.STANDARD_INPUT_IO_ERROR, failed);
                    helper.start(info);
                }
                helper.standardInput.writeUTFBytes((interrupt ? "s " : "q ") + JSON.stringify(text) + "\n");
            } catch (error:Error) { record("Speech failed " + error); }
        }

        private function close(e:Event):void {
            if (helper && helper.running) helper.closeInput();
        }
    }
}
