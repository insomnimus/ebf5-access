package {
    import flash.display.MovieClip;
    import flash.utils.getQualifiedClassName;

    // One snapshot per update. Reconstruct from the game even on the first
    // frame after a reload or a mouse action. Never retain transition history.
    public class GameState {
        public var current:MovieClip;
        public var textbox:MovieClip;
        public var hud:MovieClip;
        public var battle:MovieClip;
        public var commandsVisible:Boolean;
        public var prompt:MovieClip;
        public var screen:String = "other";
        public var mapPath:String = "";
        public var mapRoot:String = "";
        public var shop:MovieClip;
        public var skillDetail:Boolean;
        public var skillPicker:MovieClip;
        public var saveDialog:MovieClip;

        public function GameState(game:MovieClip) {
            for (var i:int = game.numChildren - 1; i >= 0; i--) {
                var clip:MovieClip = game.getChildAt(i) as MovieClip;
                if (!clip || !clip.visible || !clip.alpha) continue;
                var type:String = getQualifiedClassName(clip);
                if (clip.name == "preloader") screen = "language";
                else if (type == "IntroMovie") screen = "intro";
                else if (type == "MainMenu") screen = clip.currentMenu;
                else if (type == "BattleMenu") {
                    battle = clip;
                    screen = "combat";
                    if (clip.speechBox && clip.speechBox.visible) textbox = clip.speechBox;
                    else if (clip.naming && clip.naming.visible) {
                        current = clip.naming;
                        screen = "combat.naming";
                    } else if (clip.awardDisplay && clip.awardDisplay.visible && clip.awardDisplay.done.visible) {
                        current = clip.awardDisplay;
                        screen = "combat.victory";
                    } else if (clip.commandMenu && clip.commandMenu.visible && !clip.stats.visible &&
                               !clip.awardDisplay.visible) {
                        commandsVisible = true;
                    }
                    break;
                } else if (type == "MapMenu") {
                    if (clip.textbox && clip.textbox.visible) textbox = clip.textbox;
                    // NPCs show the exchange alongside dialogue. clearText dismisses both.
                    if (!textbox || clip.treasurebox.visible) detectMap(clip);
                    break;
                } else continue;
                current = clip;
                break;
            }
            if (textbox && !hud) screen = "dialogue";
        }

        public function get allowsMovement():Boolean {
            return hud != null && !mapRoot;
        }

        private function detectMap(clip:MovieClip):void {
            // Some panels bypass openMenu entirely. A visible modal takes
            // precedence over the underlying shortcut menu.
            if (clip.quitMenu && clip.quitMenu.visible) {
                prompt = clip.quitMenu;
                mapPath = "quit";
            } else if (clip.cheatsMenu && clip.cheatsMenu.visible) mapPath = "options/cheats";
            else if (clip.optionsMenu && clip.optionsMenu.visible) mapPath = "options";
            else {
                hud = clip;
                if (clip.treasurebox.visible) mapPath = "treasure";
                else if (clip.gallery) mapPath = "gallery";
                else if (clip.shopMenu && clip.shopMenu.visible) {
                    shop = clip.shopMenu;
                    mapPath = "shop";
                    if (shop.currentFrame >= 4 && shop.currentFrame <= 8) {
                        mapPath += shop.buying ? "/buy" : "/sell";
                        if (shop.currentFrame >= 6) mapPath += "/confirm";
                    }
                } else mapPath = nativePage(clip.currentMenu || "");
            }
            if (mapPath) mapRoot = mapPath.split("/")[0];
            if (!hud) current = clip;
            screen = mapPath ? "overworld." + mapPath.split("/").join(".") : "overworld";
        }

        private function nativePage(page:String):String {
            switch (page) {
                case "items":
                    if (hud.cursor && hud.selectedItem) return "items/target";
                    break;
                case "forge":
                    if (hud.forgeMenu2.visible) return "forge/list/detail";
                    if (hud.forgeMenu.visible) return "forge/list";
                    break;
                case "goals":
                    if (hud.medalsMenu.visible && hud.medalsMenu.deleteMenu.visible) return "goals/medalsMenu/delete";
                    for each (var id:String in ["questsMenu","medalsMenu","gamestatsMenu","cardMenu","cheatsMenu","bestiaryMenu","foestatsMenu"])
                        if (hud[id].visible) return "goals/" + id;
                    break;
                case "skills":
                    skillPicker = hud.skillEquip1.visible ? hud.skillEquip1 : hud.skillEquip2.visible ? hud.skillEquip2 : null;
                    skillDetail = hud.skillsMenu.visible && hud.skillsMenu.currentFrame != 1;
                    if (skillPicker) return "skills/list/equip";
                    if (hud.skillsMenu.visible) return !skillDetail ? "skills/list" : "skills/list/detail";
                    break;
                case "sets":
                    return "equips/list/presets";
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
                    if (saves.currentFrame == 1) {
                        saveDialog = saves.confirmMenu.visible ? saves.confirmMenu : saves.deleteMenu.visible ? saves.deleteMenu : null;
                        if (saveDialog) return "save/confirm";
                    }
                    break;
            }
            return page;
        }
    }
}
