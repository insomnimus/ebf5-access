package {
    import flash.display.MovieClip;
    import flash.filesystem.*;
    import flash.system.ApplicationDomain;

    public final class MacroPanel {
        private static const TABS:Array = ["macro.available", "macro.all", "macro.errors"];
        private var game:MovieClip;
        private var domain:ApplicationDomain;
        private var data:Object;
        private var locale:Localization;
        private var speak:Function;
        private var config:ModConfig;
        private var scanner:MapScanner;
        private var rep:RepInterpreter;
        private var sounds:InterfaceSounds;
        private var installed:Array = [];
        private var errors:Array = [];
        private var local:Array;
        private var mapId:int;
        private var tab:int;
        private var index:int;
        private var rows:Array;

        public function MacroPanel(root:MovieClip, gameDomain:ApplicationDomain, language:Localization,
                                   announce:Function, settings:ModConfig, names:MapScanner,
                                   interpreter:RepInterpreter, cues:InterfaceSounds) {
            game = root;
            domain = gameDomain;
            data = domain.getDefinition("MapData");
            locale = language;
            speak = announce;
            config = settings;
            scanner = names;
            rep = interpreter;
            sounds = cues;
        }

        private function files(folder:File):Array {
            try {
                if (folder.exists && folder.isDirectory)
                    return folder.getDirectoryListing().sortOn("name", Array.CASEINSENSITIVE);
            } catch (e:Error) {
                errors.push({id:folder.nativePath, messages:[e.message]});
            }
            return [];
        }

        public function load():void {
            for each (var source:String in ["factory/macros/", "user/macros/"]) {
                for each (var folder:File in files(config.root.resolvePath(source))) {
                    if (!/^\d+$/.test(folder.name)) continue;
                    for each (var file:File in files(folder)) {
                        if (!/\.rep$/i.test(file.name)) continue;
                        var id:String = source + folder.name + "/" + file.name;
                        try {
                            if (file.isDirectory) continue;
                            var stream:FileStream = new FileStream();
                            stream.open(file, FileMode.READ);
                            var text:String;
                            try { text = stream.readUTFBytes(stream.bytesAvailable); }
                            finally { stream.close(); }
                            var parsed:Object = rep.parse(text, id);
                            if (parsed.program) {
                                installed.push({id:id, parsed:parsed, header:parsed.program.header});
                            } else {
                                var messages:Array = [];
                                for each (var error:Object in parsed.errors) messages.push(error.message);
                                errors.push({id:id, messages:messages});
                            }
                        } catch (e:Error) {
                            errors.push({id:id, messages:[e.message]});
                        }
                    }
                }
            }
        }

        public function get active():Boolean { return local != null; }
        public function get valid():Boolean {
            var state:GameState = new GameState(game);
            return state.allowsMovement && !state.textbox && data.mapNo == mapId;
        }

        public function open():void {
            local = [];
            mapId = data.mapNo;
            for each (var entry:Object in installed) {
                if (entry.header.map != mapId) continue;
                local.push(entry);
                check(entry);
            }
            tab = 1;
            index = 0;
            sounds.play("menuOpen");
            refresh(locale.text("macros") + ", ");
        }

        // Separate worlds allow preflight waits to overlap without sharing player state.
        private function check(entry:Object):void {
            entry.messages = [];
            entry.status = "macro.checking";
            var capture:Function = function(message:String, interrupt:Boolean):void {
                entry.messages.push(message);
            };
            entry.check = new RepInterpreter(new RepWorld(game, domain, locale, config), locale, capture);
            entry.check.startInstalled(entry.parsed, "quiet", true);
            advance(entry);
        }

        private function advance(entry:Object):void {
            var check:RepInterpreter = entry.check;
            // Bound synchronous work per frame. Never spin on a pending wait.
            for (var i:int = 0; i < 32 && check.active; i++) {
                check.tick();
                if (check.waiting) return;
            }
            if (!check.active) {
                entry.status = check.inspect().state == "ready" ? "rep.ready" : "macro.unmet";
                entry.check = null;
            }
        }

        public function tick(announce:Boolean):void {
            for (var i:int = 0; i < local.length; i++) {
                var entry:Object = local[i];
                if (!entry.check) continue;
                advance(entry);
                if (!entry.check && tab == 1) {
                    rows[i].label = label(entry);
                    if (announce && index == i) read();
                }
            }
        }

        public function close(playSound:Boolean = true):void {
            if (!active) return;
            for each (var entry:Object in local) {
                if (entry.check) entry.check.cancel();
                entry.check = entry.messages = null;
            }
            local = rows = null;
            if (playSound) sounds.play("menuClose");
        }

        private function get entries():Array {
            return tab == 1 ? local : tab == 2 ? installed : errors;
        }

        private function label(entry:Object):String {
            if (tab == 3) return entry.id;
            var h:Object = entry.header;
            var first:String = tab == 1 ? h.name : scanner.macroMapName(h.map);
            var second:String = tab == 1 ? locale.text(entry.status) : h.name;
            return locale.format("macro.item", first, second, h.description);
        }

        public function refresh(prefix:String = ""):void {
            rows = [];
            for each (var entry:Object in entries)
                rows.push({id:entry.id, role:"choice", label:label(entry), value:""});
            var title:String = prefix + Tabs.label(locale, locale.text(TABS[tab - 1]), tab, TABS.length);
            if (rows.length) read(title + ". ");
            else speak(locale.format("scan.empty", title), true);
        }

        private function read(prefix:String = ""):void {
            if (rows.length) MenuDriver.announceItem(locale, speak, rows, index, prefix);
            else speak(prefix + locale.format("scan.empty", locale.text(TABS[tab - 1])), true);
        }

        public function actions():Array {
            var result:Array = ["mod.open", "ui.back", "ui.read"].concat(Tabs.ACTIONS.slice(0, 5));
            if (rows.length) result.push("ui.activate", "ui.up", "ui.down", "ui.first", "ui.last", "ui.next", "ui.previous");
            return result;
        }

        public function inspect():Object {
            return {screen:TABS[tab - 1], tab:tab, focused:rows.length ? index : -1, items:rows, actions:actions()};
        }

        public function input(action:String, destination:int):void {
            if (actions().indexOf(action) < 0) throw new Error("Unavailable action: " + action);
            if (action == "ui.back") close();
            else if (action.indexOf("tab.") == 0) {
                tab = Tabs.destination(action, tab, TABS.length);
                index = 0;
                sounds.play("tabChange");
                refresh();
            } else if (action == "ui.activate") activate(entries[index]);
            else {
                var old:int = index;
                index = MenuDriver.move(action, index, rows.length, destination);
                if (old != index) sounds.play("selection");
                if (old != index || MenuDriver.shouldRead(action, rows.length)) read();
            }
        }

        private function activate(entry:Object):void {
            var message:String;
            if (tab == 3) {
                for (var i:int = 0; i < entry.messages.length; i++) speak(entry.messages[i], i == 0);
            } else if (entry.header.map != mapId) {
                speak(locale.format("rep.map", String(entry.header.map), String(mapId)), true);
            } else if (entry.check) speak(locale.text("macro.checking"), true);
            else if (entry.status == "macro.unmet") {
                speak(locale.text("macro.requirements"), true);
                for each (message in entry.messages) speak(message, false);
            } else {
                close();
                rep.startInstalled(entry.parsed, config.macroVerbosity);
            }
        }
    }
}
