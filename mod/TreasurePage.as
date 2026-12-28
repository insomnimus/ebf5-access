package {
    import flash.display.MovieClip;
    import flash.events.MouseEvent;
    import flash.utils.getQualifiedClassName;

    public class TreasurePage {
        private var locale:Localization;
        private var speak:Function;
        private var sounds:InterfaceSounds;
        private var buffers:ItemBuffers;
        private var rewards:Array;
        private var box:MovieClip;
        private var rows:Array;
        private var index:int;
        private var withDialogue:Boolean;

        public function TreasurePage(language:Localization, announce:Function, cues:InterfaceSounds, reader:ItemBuffers) {
            locale = language;
            speak = announce;
            sounds = cues;
            buffers = reader;
        }

        public function update(next:MovieClip, restore:Boolean, dialogue:Boolean):void {
            if (next == box && !restore) return;
            if (!next) {
                if (box) buffers.clear();
                box = null;
                rows = rewards = null;
                return;
            }
            if (next != box) index = 0;
            box = next;
            withDialogue = dialogue;
            rows = [];
            rewards = [];
            var exchange:Boolean = box.currentFrame == 2;
            var title:String = exchange ? box.quest.text : box.currentFrame == 3 ? box.bring.text : box.got.text;
            for (var i:int = 0; i < box.numChildren; i++) {
                var icon:Object = box.getChildAt(i);
                if (getQualifiedClassName(icon) != "Icon" || !icon.visible || !icon.data) continue;
                // The icon displays the amount awarded, not the inventory total.
                var value:String = icon.box ? icon.box.text : "";
                var label:String = icon.data.name;
                if (/^\d+$/.test(value)) value = "×" + value;
                else if (value && box.currentFrame != 3) {
                    // Rewards show a type here. Quest requirements show owned/needed instead.
                    label += ", " + value;
                    value = "";
                }
                var row:Object = {id:"reward." + rows.length, role:"text", label:label, value:value};
                if (exchange) row.heading = icon.y < 0 ? box.lost.text : box.got.text;
                rewards.push(icon.data);
                rows.push(row);
            }
            rows.push({id:"close", role:"button", label:locale.text("close"), value:""});
            index = Math.min(index, rows.length - 1);
            refreshBuffer();
            MenuDriver.announceItem(locale, speak, rows, index, title + " " + heading(), !withDialogue);
        }

        private function heading():String {
            return rows[index].heading ? rows[index].heading + " " : "";
        }

        private function refreshBuffer():void {
            buffers.clear();
            if (index < rewards.length) buffers.addItem(rewards[index]);
        }

        public function actions():Array {
            var result:Array = ["mod.open", "ui.up", "ui.down", "ui.previous", "ui.next", "ui.first",
                                "ui.last", "ui.read", "ui.back", "dialogue.advance"];
            if (withDialogue) result.push("dialogue.repeat");
            if (rows[index].id == "close") result.push("ui.activate");
            return result;
        }

        public function inspect():Object {
            return {screen:"overworld.treasure", items:rows, focused:index, actions:actions()};
        }

        public function input(action:String, destination:int):void {
            if (action == "ui.back" || action == "dialogue.advance" || action == "ui.activate") {
                var button:Object = box.currentFrame == 3 ? box.close3 : box.close;
                button.dispatchEvent(new MouseEvent(MouseEvent.MOUSE_DOWN));
                return;
            }
            var next:int = MenuDriver.move(action, index, rows.length, destination);
            if (next == index && !MenuDriver.shouldRead(action, rows.length)) return;
            var previousHeading:String = heading();
            if (next != index) {
                sounds.play("selection");
                index = next;
                refreshBuffer();
            }
            MenuDriver.announceItem(locale, speak, rows, index, heading() == previousHeading ? "" : heading());
        }
    }
}
