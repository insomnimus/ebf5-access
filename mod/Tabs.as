package {
    public class Tabs {
        public static const ACTIONS:Array = ["tab.next", "tab.previous", "tab.1", "tab.2", "tab.3", "tab.4", "tab.5"];

        public static function destination(action:String, current:int, count:int):int {
            if (action == "tab.next") return current % count + 1;
            if (action == "tab.previous") return current == 1 ? count : current - 1;
            return int(action.substr(4));
        }

        public static function label(locale:Localization, name:String, number:int, count:int):String {
            return locale.format("tabLabel", name, locale.position(number - 1, count));
        }
    }
}
