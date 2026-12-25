package {
    import flash.display.MovieClip;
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

        // Native panels can change without changing MapMenu.currentMenu.
        private static function mapPage(hud:MovieClip):String {
            if (!hud) return "";
            if (hud.treasurebox.visible) return "treasure";
            var page:String = hud.currentMenu || "";
            switch (page) {
                case "options":
                    if (hud.cheatsMenu.visible) return "options/cheats";
                    break;
                case "items":
                    if (hud.cursor && hud.selectedItem) return "items/target";
                    break;
                case "forge":
                    if (hud.forgeMenu2.visible) return "forge/list/detail";
                    if (hud.forgeMenu.visible) return "forge/list";
                    break;
                case "goals":
                    for each (var id:String in ["questsMenu","medalsMenu","gamestatsMenu","cardMenu","cheatsMenu","bestiaryMenu"])
                        if (hud[id].visible) return "goals/" + id;
                    break;
                case "skills":
                    if (hud.skillEquip1.visible || hud.skillEquip2.visible) return "skills/list/equip";
                    if (hud.skillsMenu.visible) return hud.skillsMenu.currentFrame == 1 ? "skills/list" : "skills/list/detail";
                    break;
                case "equips":
                    if (hud.equipList.visible || hud.equipList2.visible) return "equips/list/equip";
                    if (hud.equipsMenu.visible) return "equips/list";
                    break;
                case "stats":
                    if (hud.statsMenu.visible) return "stats/list";
                    break;
                case "summons":
                    if (hud.summonsMenu.renameMenu.visible) return "summons/rename";
                    break;
                case "save":
                    var saves:MovieClip = hud.saveMenu.saves;
                    if (saves.currentFrame == 1 && (saves.confirmMenu.visible || saves.deleteMenu.visible)) return "save/confirm";
                    break;
                case "":
                    if (hud.shopMenu && hud.shopMenu.visible) return "shop";
                    break;
            }
            return page;
        }

        public function updateMap(hud:MovieClip):void {
            var next:String = mapPage(hud);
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
