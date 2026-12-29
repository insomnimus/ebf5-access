package {
    public class SwappingMenuDrag extends MenuDrag {
        public function SwappingMenuDrag(language:Localization, announce:Function) {
            super(language, announce);
        }

        public function applyTo(items:Array):void {
            var held:Object = items[origin];
            items[origin] = items[position];
            items[position] = held;
        }

        override protected function destination(picking:Boolean):Array {
            if (picking) return [];
            return position == origin ? [rows[origin].label] : [locale.format("drag.swap", rows[position].label)];
        }

        override protected function dropped():String {
            if (position == origin) return super.dropped();
            return locale.format("drag.swapped", rows[origin].label, rows[position].label);
        }
    }
}
