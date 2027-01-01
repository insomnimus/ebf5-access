package {
    import flash.desktop.NativeApplication;
    import flash.display.*;
    import flash.events.*;
    import flash.filesystem.*;
    import flash.net.*;
    import flash.system.*;
    import flash.utils.*;

    [SWF(width="1000", height="560", frameRate="30", backgroundColor="#000000")]
    public class Host extends Sprite {
        private var game:Loader;
        private var directory:File = File.applicationDirectory;
        private var steam:Boolean;
        private var active:Loader;
        private var pending:Loader;
        private var generation:int;
        private var log:Array = [];
        private var server:ControlServer;
        private var domain:ApplicationDomain;
        private var gameRoot:MovieClip;
        private var speech:Speech;
        private var activity:File;
        private var activitySize:Number;

        public function Host() {
            // The Steam viewport loads this SWF off-stage and calls start itself.
            if (!stage) return;
            game = new Loader();
            initialize();
            stage.nativeWindow.addEventListener(Event.CLOSE, shutdown);
            game.contentLoaderInfo.addEventListener(Event.UNLOAD, shutdown);
            game.contentLoaderInfo.addEventListener(IOErrorEvent.IO_ERROR, error);
            game.contentLoaderInfo.addEventListener(Event.INIT, ready);
            addChild(game);
            game.load(new URLRequest("app:/Game.swf"), new LoaderContext(false, new ApplicationDomain()));
        }

        public function start(rootClip:MovieClip, gameDomain:ApplicationDomain, logFn:Function, speak:Function):void {
            steam = true;
            directory = new File(DEV::directory);
            game = rootClip.loaderInfo.loader;
            initialize();
            ready(null);
        }

        private function initialize():void {
            activity = directory.resolvePath("activity.jsonl");
            activitySize = 0;
            note("start", steam ? "Steam" : "isolated");
            speech = new Speech(record, fileBytes("capture-only").toString() == "True", directory);
            NativeApplication.nativeApplication.addEventListener(Event.EXITING, cleanup);
            loaderInfo.uncaughtErrorEvents.addEventListener(UncaughtErrorEvent.UNCAUGHT_ERROR, error);
            game.uncaughtErrorEvents.addEventListener(UncaughtErrorEvent.UNCAUGHT_ERROR, error);
        }

        private function cleanup(e:Event = null):void {
            if (gameRoot && gameRoot.stage)
                gameRoot.stage.removeEventListener(KeyboardEvent.KEY_DOWN, navigation, true);
            if (server) {
                server.close();
                server = null;
            }
            speech.close();
        }

        private function shutdown(e:Event = null):void {
            try { cleanup(); } finally { NativeApplication.nativeApplication.exit(); }
        }

        private function fileBytes(name:String):ByteArray {
            var stream:FileStream = new FileStream();
            var data:ByteArray = new ByteArray();
            stream.open(directory.resolvePath(name), FileMode.READ);
            try { stream.readBytes(data); } finally { stream.close(); }
            return data;
        }

        // Close each line before returning to AIR. A hung frame cannot flush a timer.
        private function note(kind:String, value:String):void {
            if (!activity) return;
            try {
                if (kind == "start" && activity.exists) activitySize = activity.size;
                if (activitySize >= 1024 * 1024) {
                    activity.moveTo(directory.resolvePath("activity.previous.jsonl"), true);
                    activity = directory.resolvePath("activity.jsonl");
                    activitySize = 0;
                }
                var stream:FileStream = new FileStream();
                stream.open(activity, FileMode.APPEND);
                try {
                    var line:String = JSON.stringify({time:new Date().time, ms:getTimer(),
                        generation:generation, kind:kind, value:value.substr(0, 2048)}) + "\n";
                    stream.writeUTFBytes(line);
                    activitySize += line.length;
                } finally { stream.close(); }
            } catch (ignored:Error) { activity = null; }
        }

        private function navigation(e:KeyboardEvent):void {
            var code:uint = e.keyCode;
            if (code == 13 || code == 27 || (code >= 33 && code <= 40))
                note("navigation", String(code));
        }

        private function announce(text:String, interrupt:Boolean = true):void {
            note(interrupt ? "speak" : "queue", text);
            speech.speak(text, interrupt);
        }

        private function record(message:String):void {
            note("log", message);
            log.push({ms:getTimer(), message:message.substr(0, 2048)});
            if (log.length > 100) log.shift();
        }

        private function error(e:Event):void {
            var detail:* = e is UncaughtErrorEvent ? UncaughtErrorEvent(e).error : e;
            record(String(detail));
        }

        private function ready(e:Event):void {
            domain = game.contentLoaderInfo.applicationDomain;
            gameRoot = MovieClip(game.content);
            if (gameRoot.stage)
                gameRoot.stage.addEventListener(KeyboardEvent.KEY_DOWN, navigation, true, 10000);
            server = new ControlServer(command);
            record("game initialized");
            reload(function(result:Object):void { record(JSON.stringify(result)); });
        }

        private function screenshot():Object {
            var file:File = File.applicationStorageDirectory.resolvePath("screenshot.png");
            var image:BitmapData = new BitmapData(1000, 560, false, 0);
            var stream:FileStream = new FileStream();
            try {
                image.draw(game);
                var png:ByteArray = image.encode(image.rect, new PNGEncoderOptions());
                stream.open(file, FileMode.WRITE);
                try { stream.writeBytes(png); } finally { stream.close(); }
            } finally { image.dispose(); }
            return {path:file.nativePath};
        }

        private function command(req:Object, reply:Function):void {
            switch (req.cmd) {
                case "status":
                    reply({generation:generation, loading:pending != null, game:gameRoot != null, uptime:getTimer(), speech:speech.mode, steam:steam});
                    return;
                case "screenshot": reply(screenshot()); return;
                case "speech": reply(speech.read(req.since == null ? 0 : Number(req.since))); return;
                case "say":
                    if (!(req.text is String)) throw new Error("Missing speech text");
                    announce(req.text, !req.queue);
                    reply({speech:speech.mode});
                    return;
                case "log": reply(log); return;
                case "quit":
                    if (steam) throw new Error("Close the game normally to let the Steam wrapper finish saving.");
                    reply({closing:true});
                    setTimeout(shutdown, 150);
                    return;
                case "reload": reload(reply); return;
            }
            if (!active) throw new Error("Mod unavailable. Check log.");
            reply(Object(active.content).command(req));
        }

        private function dispose(loader:Loader):void {
            if (!loader) return;
            try {
                var mod:Object = loader.content;
                if (mod && mod.dispose is Function) mod.dispose();
            } catch (e:Error) { record("dispose: " + e); }
            loader.uncaughtErrorEvents.removeEventListener(UncaughtErrorEvent.UNCAUGHT_ERROR, error);
            loader.unloadAndStop(true);
        }

        private function reload(reply:Function):void {
            if (!gameRoot || pending) throw new Error("Game or mod is still loading");
            var next:Loader = new Loader();
            pending = next;
            var info:LoaderInfo = next.contentLoaderInfo;
            var timeout:uint = setTimeout(fail, 5000, "Mod load timeout");
            function detach():void {
                clearTimeout(timeout);
                info.removeEventListener(Event.COMPLETE, activate);
                info.removeEventListener(IOErrorEvent.IO_ERROR, fail);
                info.removeEventListener(SecurityErrorEvent.SECURITY_ERROR, fail);
                pending = null;
            }
            function fail(reason:*):void {
                detach();
                dispose(next);
                record("reload failed: " + reason);
                reply({error:String(reason)});
            }
            function activate(e:Event):void {
                try {
                    var mod:Object = next.content;
                    if (!(mod.command is Function && mod.dispose is Function)) throw new Error("Bad mod contract");
                    mod.start(gameRoot, domain, record, announce);
                } catch (err:Error) { fail(err); return; }
                detach();
                var previous:Loader = active;
                active = next;
                generation++;
                dispose(previous);
                record("activated generation " + generation);
                reply({generation:generation});
            }
            next.uncaughtErrorEvents.addEventListener(UncaughtErrorEvent.UNCAUGHT_ERROR, error);
            info.addEventListener(Event.COMPLETE, activate);
            info.addEventListener(IOErrorEvent.IO_ERROR, fail);
            info.addEventListener(SecurityErrorEvent.SECURITY_ERROR, fail);
            try {
                var context:LoaderContext = new LoaderContext(false, new ApplicationDomain(domain));
                context.allowCodeImport = true;
                next.loadBytes(fileBytes("AccessMod.swf"), context);
            } catch (err:Error) { fail(err); }
        }
    }
}

