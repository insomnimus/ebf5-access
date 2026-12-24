package {
    import flash.system.ApplicationDomain;

    public class CharacterSelector {
        private var players:Object;
        private var strings:Object;

        public function CharacterSelector(domain:ApplicationDomain) {
            players = domain.getDefinition("Players");
            strings = domain.getDefinition("text.SetStrings");
        }

        // Native controls use fixed player numbers, independent of formation.
        public function choices(only:int = 0, health:Boolean = false):Array {
            var rows:Array = [];
            for (var n:int = 1; n <= 5; n++) {
                var player:Object = players["player" + n];
                if (!player.inParty() || (only && n != only)) continue;
                var hp:String = health ? strings.getMenusFile().HP + " " + player.getHp() : "";
                rows.push({id:"player" + n, number:n, role:"choice", label:strings.getPlayerName(n - 1), value:hp});
            }
            return rows;
        }
    }
}
