package {
    import flash.system.ApplicationDomain;
    import flash.utils.getTimer;
    import flash.utils.getQualifiedClassName;

    public class GameEvents {
        public function GameEvents() {}

        private var bridge:Object;
        private var listener:Function;
        private var session:Object;
        private var history:Array;
        private var menu:MenuDriver;

        public function start(domain:ApplicationDomain, driver:MenuDriver, log:Function, config:ModConfig):void {
            if (!domain.hasDefinition("AccessBridge")) {
                log("Game instrumentation unavailable");
                return;
            }
            menu = driver;
            bridge = domain.getDefinition("AccessBridge");
            session = bridge.session;
            history = session.history || [];
            session.history = history;
            menu.combat.events.start(log, session, append);
            listener = receive;
            bridge.listener = listener;
            if ("disableIceSlipping" in bridge) config.attachCheats(bridge);
        }

        public function dispose():void {
            if (bridge && listener != null && bridge.listener === listener) {
                bridge.listener = null;
                if ("disableIceSlipping" in bridge) bridge.disableIceSlipping = false;
                if ("disableConveyorMovement" in bridge) bridge.disableConveyorMovement = false;
                session.pending = null;
            }
            listener = null;
            menu = null;
        }

        private function receive(kind:String, source:Object, args:Array):void {
            if (kind == "itemObtained") {
                var row:Object = {kind:kind, ms:getTimer(), source:args[0], amount:args[1],
                    type:getQualifiedClassName(source), id:source.SID, name:source.name};
                append(row);
                // ShopPage and TreasurePage already announce their own rewards.
                if (row.source == "steal" || row.source == "drop")
                    menu.combat.events.obtained(row);
                return;
            }
            if (kind == "medalUnlocked") {
                var medal:Object = args[0];
                append({kind:kind, ms:getTimer(), id:medal.SID, name:medal.name});
                menu.medalUnlocked(medal.name);
                return;
            }
            menu.combat.events.receive(kind, source, args);
        }

        private function append(row:Object):void {
            row.index = uint(session.next);
            session.next = row.index + 1;
            history.push(row);
            if (history.length > 500) history.shift();
        }

        public function read(since:uint):Object {
            if (!bridge) return {connected:false, events:[], next:0};
            var next:uint = uint(session.next);
            var first:uint = next - history.length;
            var reset:Boolean = since > next;
            if (reset) since = 0;
            return {connected:bridge.listener === listener, failures:bridge.failures,
                    reset:reset, dropped:Math.max(0, first - since), next:next, events:history.slice(Math.max(0, since - first))};
        }
    }
}
