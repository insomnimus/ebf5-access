package {
    import flash.display.*;
    import flash.events.*;
    import flash.system.ApplicationDomain;
    import flash.text.TextField;
    import flash.utils.getQualifiedClassName;

    public class AccessMod extends Sprite {
        public function AccessMod() {}
        private var game:MovieClip;
        private var domain:ApplicationDomain;
        private var log:Function;
        private var data:Object;
        private var previous:String;
        private var menu:MenuDriver;

        public function start(rootClip:MovieClip, gameDomain:ApplicationDomain, record:Function, speak:Function):void {
            game = rootClip;
            domain = gameDomain;
            log = record;
            data = domain.getDefinition("Game");
            menu = new MenuDriver(game, domain, speak);
            game.stage.addEventListener(KeyboardEvent.KEY_DOWN, onKey);
            game.addEventListener(Event.ENTER_FRAME, onFrame);
        }

        public function dispose():void {
            if (game && game.stage) game.stage.removeEventListener(KeyboardEvent.KEY_DOWN, onKey);
            if (game) game.removeEventListener(Event.ENTER_FRAME, onFrame);
        }

        private function onKey(e:KeyboardEvent):void {
            log("key " + e.keyCode);
            if (e.altKey || e.ctrlKey || (e.shiftKey && e.keyCode != 37 && e.keyCode != 39)) return;
            var action:String;
            switch (e.keyCode) {
                case 38: action = "ui.up"; break;
                case 40: action = "ui.down"; break;
                case 37: action = e.shiftKey ? "ui.fineLeft" : "ui.left"; break;
                case 39: action = e.shiftKey ? "ui.fineRight" : "ui.right"; break;
                case 36: action = "ui.first"; break;
                case 35: action = "ui.last"; break;
                case 13: action = "ui.activate"; break;
                case 27: action = "ui.back"; break;
                default: return;
            }
            menu.input(action, true);
        }

        private function onFrame(e:Event):void {
            menu.update();
            var value:String = data.mode + " frame=" + game.currentFrame + " map=" + data.mapNo + " battle=" + data.battleNo;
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

        public function command(req:Object):Object {
            switch (req.cmd) {
                case "gui": return menu.inspect();
                case "input": return menu.input(req.action);
                case "state":
                    return {mode:data.mode, map:data.mapNo, battle:data.battleNo, frame:game.currentFrame,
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
                    var receiver:InteractiveObject = game.stage.focus || game.stage;
                    receiver.dispatchEvent(new KeyboardEvent(KeyboardEvent.KEY_DOWN, true, false, 0, code, 0, false, false, Boolean(req.shift)));
                    receiver.dispatchEvent(new KeyboardEvent(KeyboardEvent.KEY_UP, true, false, 0, code, 0, false, false, Boolean(req.shift)));
                    return {key:code};
            }
            throw new Error("Unknown command");
        }
    }
}

