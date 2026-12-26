package {
    import flash.text.TextField;

    // Edit the visible field in place. Only the parent menu can submit it.
    public class TextEditor {
        private var field:TextField;
        private var original:String;
        private var locale:Localization;
        private var speak:Function;

        public function TextEditor(target:TextField, language:Localization, announce:Function) {
            field = target;
            original = field.text;
            locale = language;
            speak = announce;
        }

        public function start(context:String = ""):void {
            speak(context + locale.text("edit.start") + " " + field.text, true);
        }

        public function get text():String { return field.text; }

        public function cancel():void { field.text = original; }

        public function erase():void {
            var value:String = field.text;
            if (!value.length) return;
            var removed:String = value.slice(-1);
            field.text = value.slice(0, -1);
            speak(locale.format("edit.deleted", removed == " " ? locale.text("space") : removed), true);
        }

        public function insert(value:String):void {
            if (field.maxChars && field.text.length + value.length > field.maxChars) {
                speak(locale.text("edit.limit"), true);
                return;
            }
            field.appendText(value);
            speak(field.text, true);
        }
    }
}
