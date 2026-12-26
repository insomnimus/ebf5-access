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
            // Avoid native text entry duplicating the mod's keyboard input.
            if (field.stage && field.stage.focus == field) field.stage.focus = null;
            speak(context + locale.text("edit.start") + " " + field.text, true);
        }

        public function get text():String { return field.text; }

        // Return true when the parent should resume menu navigation.
        public function handleKey(code:uint, character:uint):Boolean {
            if (code == 13) return true;
            if (code == 27) {
                field.text = original;
                return true;
            }
            var value:String = field.text;
            if (code == 8) {
                if (!value.length) return false;
                var removed:String = value.slice(-1);
                field.text = value.slice(0, -1);
                speak(locale.format("edit.deleted", removed == " " ? locale.text("space") : removed), true);
            } else if (character >= 32 && (character < 127 || character >= 160)) {
                if (field.maxChars && value.length >= field.maxChars) {
                    speak(locale.text("edit.limit"), true);
                } else {
                    field.text = value + String.fromCharCode(character);
                    speak(field.text, true);
                }
            }
            return false;
        }
    }
}
