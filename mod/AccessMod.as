package {
    import flash.display.*;
    import flash.events.*;
    import flash.system.ApplicationDomain;
    import flash.text.TextField;
    import flash.text.TextFieldType;
    import flash.utils.getQualifiedClassName;

    public class AccessMod extends Sprite {
        public function AccessMod() {}
        private var game:MovieClip;
        private var domain:ApplicationDomain;
        private var log:Function;
        private var data:Object;
        private var previous:String;
        private var menu:MenuDriver;
        private var events:GameEvents;
        private var config:ModConfig;
        private var forcedDate:Date;
        private var footsteps:Footsteps;
        private var maps:Object;
        private var options:Object;
        private static const MOUSE_INPUT:Array = [MouseEvent.MOUSE_DOWN, MouseEvent.RIGHT_MOUSE_DOWN,
                                                   MouseEvent.MIDDLE_MOUSE_DOWN, MouseEvent.MOUSE_WHEEL];
        private var held:Object = {};
        private var textInput:TextField;

        public function start(rootClip:MovieClip, gameDomain:ApplicationDomain, record:Function, speak:Function):void {
            game = rootClip;
            domain = gameDomain;
            log = record;
            data = domain.getDefinition("Game");
            maps = domain.getDefinition("Maps");
            options = domain.getDefinition("Options");
            footsteps = new Footsteps();
            config = new ModConfig();
            config.load(log);
            config.seasonChanged = applySeason;
            if (config.forceSeason != "off") applySeason(config.forceSeason);
            menu = new MenuDriver(game, domain, speak, config, footsteps);
            menu.macros.load();
            // AIR translates layout and composition for focused input fields.
            textInput = new TextField();
            textInput.type = TextFieldType.INPUT;
            textInput.alpha = 0;
            textInput.mouseEnabled = false;
            textInput.tabEnabled = false;
            textInput.addEventListener(TextEvent.TEXT_INPUT, onText);
            for each (var capture:Boolean in [true, false]) {
                game.stage.addEventListener(KeyboardEvent.KEY_DOWN, capture ? onCapture : onKey, capture, 1000);
                game.stage.addEventListener(KeyboardEvent.KEY_UP, onRelease, capture, 1000);
            }
            game.stage.addEventListener(Event.DEACTIVATE, clearHeld);
            for each (var mouseType:String in MOUSE_INPUT)
                game.stage.addEventListener(mouseType, onMouse, true, 1000);
            game.addEventListener(Event.ENTER_FRAME, onFrame);
            // Transfer ownership only after the candidate has initialized successfully.
            events = new GameEvents();
            events.start(domain, menu, log, config);
        }

        private function applySeason(season:String):void {
            // Flags reuses this date on every map change. February 14 also falls
            // inside the game's Lunar New Year window.
            var flags:Object = domain.getDefinition("Flags");
            var date:Date = new Date();
            switch (season) {
                case "lunar": date.setMonth(0, 25); break;
                case "valentines": date.setMonth(1, 14); break;
                case "easter": date.setMonth(3, 1); break;
                case "halloween": date.setMonth(9, 31); break;
                case "christmas": date.setMonth(11, 25); break;
            }
            flags.date = date;
            forcedDate = season == "off" ? null : date;
            flags.checkSeason();
            log("Season " + season + " lunar=" + flags.LUNAR.quantity + " valentines=" + flags.VALENTINES.quantity +
                " easter=" + flags.EASTER.quantity + " halloween=" + flags.HALLOWEEN.quantity +
                " christmas=" + flags.CHRISTMAS.quantity);

            // Equips.init builds a shared shop list once and also resets ownership.
            // Update only its seasonal entries, preserving randomized shops.
            var equips:Object = domain.getDefinition("Equips");
            var shop:Array = equips.EQUIP_SHOP_1;
            if (!shop || options.altEquipLocations) return;
            var seasonal:Array = [equips.santahat, equips.hollyhairpin, equips.pumpkinhead,
                                  equips.spiderbobble, equips.heartpendant, equips.slimestaff, equips.luckyfish];
            for (var i:int = shop.length - 1; i >= 0; --i)
                if (seasonal.indexOf(shop[i]) >= 0) shop.splice(i, 1);
            if (flags.CHRISTMAS.quantity) shop.push(equips.santahat, equips.hollyhairpin);
            if (flags.HALLOWEEN.quantity) shop.push(equips.pumpkinhead, equips.spiderbobble);
            if (flags.VALENTINES.quantity) shop.push(equips.heartpendant);
            if (flags.EASTER.quantity) shop.push(equips.slimestaff);
            if (flags.LUNAR.quantity) shop.push(equips.luckyfish);
        }

        public function dispose():void {
            if (config) config.seasonChanged = null;
            // The next generation starts before the old one is disposed.
            if (forcedDate && domain.getDefinition("Flags").date === forcedDate) applySeason("off");
            if (textInput) {
                textInput.removeEventListener(TextEvent.TEXT_INPUT, onText);
                releaseTextInput();
            }
            if (events) events.dispose();
            if (game && game.stage) {
                for each (var capture:Boolean in [true, false]) {
                    game.stage.removeEventListener(KeyboardEvent.KEY_DOWN, capture ? onCapture : onKey, capture);
                    game.stage.removeEventListener(KeyboardEvent.KEY_UP, onRelease, capture);
                }
                for each (var mouseType:String in MOUSE_INPUT)
                    game.stage.removeEventListener(mouseType, onMouse, true);
                game.stage.removeEventListener(Event.DEACTIVATE, clearHeld);
            }
            if (game) game.removeEventListener(Event.ENTER_FRAME, onFrame);
            if (footsteps) footsteps.dispose();
            if (menu) {
                menu.macros.close(false);
                menu.rep.cancel();
                menu.sounds.dispose();
                menu.cursor.dispose();
                menu.scanner.dispose();
            }
        }

        private function onMouse(e:MouseEvent):void { menu.cancelPlayback(); }

        private function clearHeld(e:Event):void { held = {}; menu.release(); }

        private function onRelease(e:KeyboardEvent):void {
            e.stopImmediatePropagation();
            e.preventDefault();
            delete held[e.keyCode];
            menu.release(e.keyCode);
        }

        private function onCapture(e:KeyboardEvent):void {
            if (e.target != game.stage) handleKey(e);
        }

        private function onKey(e:KeyboardEvent):void {
            if (e.target == game.stage) handleKey(e);
        }

        private function releaseTextInput():void {
            if (textInput.stage && textInput.stage.focus == textInput) textInput.stage.focus = null;
            if (textInput.parent) textInput.parent.removeChild(textInput);
        }

        private function syncTextInput():void {
            if (!menu.enteringText) {
                if (textInput.parent) releaseTextInput();
                return;
            }
            if (!textInput.parent) game.stage.addChild(textInput);
            if (game.stage.focus != textInput) game.stage.focus = textInput;
        }

        private function onText(e:TextEvent):void {
            e.stopImmediatePropagation();
            e.preventDefault();
            menu.insertText(e.text);
        }

        private function handleKey(e:KeyboardEvent):void {
            // The game's stage listeners must never see a press, even without a binding.
            e.stopImmediatePropagation();
            log("key " + e.keyCode);
            var allowText:Boolean = false;
            // Holding Enter must never capture or confirm the same press.
            if (!held[e.keyCode]) {
                if (menu.handleKey(KeyBindings.chord(e), e.keyCode)) held[e.keyCode] = true;
                allowText = menu.textKey && e.target == textInput;
                syncTextInput();
            } else menu.keyRepeated(e.keyCode);
            if (!allowText) e.preventDefault();
        }

        private function onFrame(e:Event):void {
            menu.update();
            syncTextInput();
            menu.tick();
            var map:Object = data.mode == "map" ? maps.instance : null;
            footsteps.update(map && map.stage ? map.player : null, mapNumber(), options.sound);
            var value:String = data.mode + " frame=" + game.currentFrame + " map=" + mapNumber() + " battle=" + data.battleNo;
            if (value != previous) {
                log(value);
                previous = value;
            }
        }

        private function resolve(path:String):DisplayObject {
            var node:DisplayObject = game;
            if (path == ".") return node;
            if (!/^\d+(\/\d+)*$/.test(path)) throw new Error("Expected child indices like 0/1");
            for each (var index:String in path.split("/")) {
                node = DisplayObjectContainer(node).getChildAt(int(index));
                if (!node.visible || !node.alpha) throw new Error("Hidden target");
            }
            return node;
        }

        private function tree(node:DisplayObject, path:String, depth:int, rows:Array):void {
            var row:Object = {path:path, name:node.name, type:getQualifiedClassName(node), x:node.x, y:node.y};
            if (node is TextField) row.text = TextField(node).text.substr(0, 512);
            if (node is MovieClip) row.frame = MovieClip(node).currentFrame;
            if (node.hasEventListener(MouseEvent.CLICK)) row.click = true;
            if (node.hasEventListener(MouseEvent.MOUSE_DOWN)) row.down = true;
            rows.push(row);
            var parentClip:DisplayObjectContainer = node as DisplayObjectContainer;
            if (parentClip) row.children = parentClip.numChildren;
            if (!parentClip || depth <= 0) return;
            for (var i:int = 0; i < parentClip.numChildren && rows.length < 500; i++) {
                var child:DisplayObject = parentClip.getChildAt(i);
                if (child.visible && child.alpha) tree(child, (path == "." ? "" : path + "/") + i, depth - 1, rows);
            }
        }

        private function mapNumber():int {
            return data.mode == "map" ? domain.getDefinition("MapData").mapNo : data.mapNo;
        }

        // Inspect the game's textbox independently of the mod's current focus and speech.
        private function dialogueState(map:Object):Object {
            if (!map || !map.stage || !map.parent) return null;
            var box:MovieClip = map.parent.textbox;
            if (!box || !box.visible) return null;
            return {page:box.page, more:box.more, frame:box.currentFrame};
        }

        public function command(req:Object):Object {
            switch (req.cmd) {
                case "puzzle": return menu.puzzle();
                case "rep.status": return menu.rep.inspect();
                case "rep.parse": case "rep.load":
                    if (!(req.source is String)) throw new Error("Missing Rep source");
                    if (req.cmd == "rep.parse") return menu.rep.parse(req.source, req.filename || "<input>");
                    menu.rep.load(req.source, req.filename || "<input>", req.verbosity || "default");
                    return menu.rep.inspect();
                case "gui": return menu.inspect();
                case "events": return events.read(uint(req.since));
                case "input":
                    var result:Object = menu.input(req.action);
                    syncTextInput();
                    return result;
                case "state":
                    var map:Object = data.mode == "map" ? domain.getDefinition("Maps").instance : null;
                    var player:Object = map ? map.player : null;
                    return {mode:data.mode, nativeUI:menu.nativeState(), map:mapNumber(), cursor:menu.cursor.inspect(), scanner:menu.scanner.inspect(), footsteps:footsteps.played, wallBumps:footsteps.bumps,
                            wallGains:footsteps.bumpGains, cues:menu.sounds.counts,
                            dialogue:dialogueState(map), battle:data.battleNo, frame:game.currentFrame,
                            player:player ? {x:player.X, y:player.Y, facing:player.facing, busy:player.busy,
                                           facingTile:map.grid[player.facingTile()], facingObject:facingObject(map)} : null,
                            rootName:game.name, errors:domain.getDefinition("Main").errorCount,
                            focus:game.stage.focus ? game.stage.focus.name : null};
                case "tree":
                    var rows:Array = [];
                    tree(resolve(req.path), req.path, Math.min(20, uint(req.depth)), rows);
                    return rows;
                case "click":
                    var target:DisplayObject = resolve(req.path);
                    log("click " + req.path + " " + target.name);
                    MenuDriver.click(target);
                    return {clicked:req.path};
                case "key":
                    var code:uint = uint(req.code);
                    if (code < 1 || code > 255) throw new Error("Invalid key code");
                    var phase:String = req.phase || "tap";
                    if (phase != "tap" && phase != "down" && phase != "up") throw new Error("Invalid key phase");
                    var character:String = req.character ? String(req.character) : "";
                    if (!character && !req.ctrl && !req.alt && (code == 32 || (code >= 48 && code <= 57) || (code >= 65 && code <= 90)))
                        character = String.fromCharCode(code >= 65 && !req.shift ? code + 32 : code);
                    var receiver:InteractiveObject = game.stage.focus || game.stage;
                    // Probe just ahead of the game's default-priority stage listeners.
                    var leaked:Array = [];
                    var probe:Function = function(event:KeyboardEvent):void { leaked.push(event.type); };
                    var keyStage:Stage = game.stage;
                    keyStage.addEventListener(KeyboardEvent.KEY_DOWN, probe, false, 1);
                    keyStage.addEventListener(KeyboardEvent.KEY_UP, probe, false, 1);
                    try {
                        // Synthetic key events do not generate native text input.
                        var down:KeyboardEvent = new KeyboardEvent(KeyboardEvent.KEY_DOWN, true, true, 0, code, 0, Boolean(req.ctrl), Boolean(req.alt), Boolean(req.shift));
                        if (phase != "up" && receiver.dispatchEvent(down) && receiver == textInput && character)
                            receiver.dispatchEvent(new TextEvent(TextEvent.TEXT_INPUT, true, true, character));
                        receiver = game.stage.focus || game.stage;
                        if (phase != "down")
                            receiver.dispatchEvent(new KeyboardEvent(KeyboardEvent.KEY_UP, true, false, 0, code, 0, Boolean(req.ctrl), Boolean(req.alt), Boolean(req.shift)));
                    } finally {
                        keyStage.removeEventListener(KeyboardEvent.KEY_DOWN, probe);
                        keyStage.removeEventListener(KeyboardEvent.KEY_UP, probe);
                    }
                    return {key:code, leaked:leaked};
            }
            throw new Error("Unknown command");
        }

        private function facingObject(map:Object):String {
            var tile:int = map.player.facingTile();
            var width:int = domain.getDefinition("Constants").gridWidth;
            for each (var entry:Object in map.objectData) {
                var ref:Object = entry.ref || (entry.mc ? map.getChildByName(entry.mc) : null);
                if (ref && ref.X + ref.Y * width == tile) return ref.name;
            }
            return null;
        }
    }
}

