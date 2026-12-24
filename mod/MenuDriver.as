package {
    import flash.display.*;
    import flash.events.MouseEvent;
    import flash.text.TextField;
    import flash.utils.getQualifiedClassName;

    // The inspector and keyboard share the same live list, labels and action dispatch.
    public class MenuDriver {
        private static const LANGUAGES:Array = ["English", "Español", "Português", "Français",
            "Deutsch", "Polski", "Русский", "简体中文", "繁體中文", "Tiếng Việt", "한국어", "日本語"];
        private var game:MovieClip;
        private var speak:Function;
        private var focus:String;
        private var lastScreen:String;

        public function MenuDriver(root:MovieClip, announce:Function) {
            game = root;
            speak = announce;
        }

        private function panel():MovieClip {
            for (var i:int = game.numChildren - 1; i >= 0; i--) {
                var clip:MovieClip = game.getChildAt(i) as MovieClip;
                if (clip && clip.visible && clip.alpha &&
                    (clip.name == "preloader" || getQualifiedClassName(clip) == "MainMenu")) return clip;
            }
            return null;
        }

        public function inspect():Object {
            var menu:MovieClip = panel();
            var screen:String = !menu ? "other" : menu.name == "preloader" ? "language" : menu.currentMenu;
            if (screen != lastScreen) {
                focus = null;
                lastScreen = screen;
            }
            var items:Array = [];
            var actions:Array = [];
            var selected:int = -1;
            var count:int = screen == "language" ? 12 : screen == "title" ? 7 : 0;
            // In submenus expose only the common Back control until the content has a navigator.
            for (var i:int = count ? 1 : 0; menu && i <= count; i++) {
                var id:String = "b" + i;
                var node:DisplayObject = menu.getChildByName(id);
                if (!node || !node.visible || !node.alpha || !node.hasEventListener(MouseEvent.MOUSE_DOWN)) continue;
                var field:TextField = menu.getChildByName("t" + i) as TextField;
                var label:String = screen == "language" ? LANGUAGES[i-1] : field ? field.text : "";
                if (!label) continue;
                if (id == focus) selected = items.length;
                items.push({id:id, label:label});
                if (i == 0) actions.push("ui.back");
            }
            if (items.length) actions.push("ui.next", "ui.previous");
            if (selected >= 0) actions.push("ui.read", "ui.activate");
            return {screen:screen, items:items, focused:selected, actions:actions};
        }

        public function input(action:String):Object {
            var view:Object = inspect();
            if (view.actions.indexOf(action) < 0) throw new Error("Available actions: " + view.actions.join(", "));
            var n:int = view.items.length;
            var index:int = view.focused;
            if (action == "ui.activate" || action == "ui.back") {
                var id:String = action == "ui.back" ? "b0" : view.items[index].id;
                click(panel().getChildByName(id));
                return {activated:id, screen:view.screen};
            }
            if (action == "ui.next") index = (index + 1) % n;
            if (action == "ui.previous") index = index <= 0 ? n - 1 : index - 1;
            focus = view.items[index].id;
            speak(view.items[index].label + ", " + (index + 1) + " of " + n, true);
            return inspect();
        }

        public static function click(target:DisplayObject):void {
            target.dispatchEvent(new MouseEvent(MouseEvent.MOUSE_DOWN, true, false, 0, 0, null, false, false, false, true));
            if (target.stage) target.dispatchEvent(new MouseEvent(MouseEvent.MOUSE_UP, true));
            if (target.stage) target.dispatchEvent(new MouseEvent(MouseEvent.CLICK, true));
        }
    }
}
