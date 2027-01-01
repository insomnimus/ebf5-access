package {
    import flash.desktop.*;
    import flash.events.*;
    import flash.filesystem.File;
    import flash.utils.getTimer;

    // Lives outside the reloadable domain. Observe requests before native delivery.
    public class Speech {
        private var helper:NativeProcess;
        private var history:Array = [];
        private var cursor:Number = 0;
        private var record:Function;
        private var captureOnly:Boolean;

        private var directory:File;

        public function Speech(log:Function, silent:Boolean, directory:File) {
            record = log;
            captureOnly = silent;
            this.directory = directory;
        }

        public function get mode():String {
            if (captureOnly) return "capture";
            return helper && helper.running ? "running" : "idle";
        }

        private function start():void {
            var info:NativeProcessStartupInfo = new NativeProcessStartupInfo();
            info.executable = directory.resolvePath("speech/ebf5-speech.exe");
            info.workingDirectory = info.executable.parent;
            helper = new NativeProcess();
            helper.addEventListener(ProgressEvent.STANDARD_ERROR_DATA, stderr);
            helper.addEventListener(IOErrorEvent.STANDARD_INPUT_IO_ERROR, failed);
            helper.addEventListener(NativeProcessExitEvent.EXIT, exited);
            helper.start(info);
        }

        private function stderr(e:ProgressEvent):void {
            var p:NativeProcess = NativeProcess(e.target);
            record("speech: " + p.standardError.readUTFBytes(p.standardError.bytesAvailable));
        }

        private function failed(e:IOErrorEvent):void { record("speech: " + e.text); }
        private function exited(e:NativeProcessExitEvent):void { record("speech exited: " + e.exitCode); }

        public function close():void {
            if (helper && helper.running) helper.closeInput();
        }

        public function speak(text:String, interrupt:Boolean = true):void {
            if (!text || text.indexOf("\x00") >= 0) throw new Error("Invalid speech text");
            var entry:Object = {index:cursor++, ms:getTimer(), text:text, interrupt:interrupt, sent:false};
            history.push(entry);
            if (history.length > 500) history.shift();
            if (captureOnly) return;
            try {
                if (!helper || !helper.running) start();
                helper.standardInput.writeUTFBytes((interrupt ? "s " : "q ") + JSON.stringify(text) + "\n");
                entry.sent = true;
            } catch (e:Error) { record("speech: " + e); }
        }

        public function read(since:Number):Object {
            var first:Number = cursor - history.length;
            if (since < 0 || since != Math.floor(since)) throw new Error("Invalid cursor");
            return {next:cursor, dropped:Math.max(0, first - since), reset:since > cursor,
                    lines:history.slice(since > cursor ? 0 : Math.max(0, since - first))};
        }
    }
}
