package {
    import flash.display.MovieClip;
    import flash.system.ApplicationDomain;

    // MapMenu.showText drives both story scenes and NPC conversations.
    public class Dialogue {
        private var domain:ApplicationDomain;
        private var locale:Localization;
        private var speak:Function;
        private var box:MovieClip;
        private var page:int;
        private var raw:String;
        private var player:int;
        private var npc:String;
        public var line:String;

        public function Dialogue(gameDomain:ApplicationDomain, language:Localization, announce:Function) {
            domain = gameDomain;
            locale = language;
            speak = announce;
        }

        public function get active():Boolean { return box != null; }

        public function update(next:MovieClip, restore:Boolean):void {
            if (!next) {
                box = null;
                line = null;
                return;
            }
            // Frame 2 uses a static field. The typewriter may still contain the prior page.
            var portrait:Boolean = next.currentFrame == 3;
            var text:String = portrait ? next.texter.fullText : next.box2.text;
            var number:int = portrait ? next.emo.playerNo : 0;
            var name:String = portrait && next.emo.namebox && next.NpcData ? next.NpcData.name : "";
            if (!restore && next == box && page == next.page && raw == text &&
                number == player && name == npc) return;
            box = next;
            page = box.page;
            raw = text;
            player = number;
            npc = name;
            if (player) name = domain.getDefinition("text.SetStrings").getPlayerName(player - 1);
            line = (text || "").replace(/[\s\u25a1]+/g, " ").replace(/^ | $/g, "");
            if (name) line = locale.format("dialogue.line", name, line);
            if (line) speak(line, true);
        }

        public function advance():void {
            // Invoke the same operation as Maps.handleKeys without touching stage input.
            var map:Object = domain.getDefinition("Maps").instance;
            if (!map || map.parent != box.parent) return;
            var typer:Object = box.texter;
            if (typer.fullText && typer.count < typer.fullText.length) typer.skip();
            map.clearText();
        }
    }
}
