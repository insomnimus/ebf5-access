package {
    public class DisplacingMenuDrag extends MenuDrag {
        public function DisplacingMenuDrag(language:Localization, announce:Function) {
            super(language, announce);
        }

        public function applyTo(items:Array):void {
            items.splice(position, 0, items.splice(origin, 1)[0]);
        }

        override protected function destination(picking:Boolean):Array {
            var preview:Array = rows.concat();
            applyTo(preview);
            var parts:Array = [];
            if (position > 0) parts.push(locale.format("drag.below", preview[position - 1].label));
            if (position + 1 < rows.length) parts.push(locale.format("drag.above", preview[position + 1].label));
            return picking ? parts.reverse() : parts;
        }
    }
}
