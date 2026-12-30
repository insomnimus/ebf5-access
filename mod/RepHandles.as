package {
    // All game objects and in-flight native work stay on this side of the boundary.
    public interface RepHandles {
        function knownItem(id:String):Boolean;
        function bind(mapNumber:int):void;
        function get valid():Boolean;
        function release():void;
        function quantity(id:String):int;
        function position(target:Object):Object;
        function property(target:Object, path:Array):*;
        function walkable(cell:Object):Boolean;
        // Return true when complete. Poll once per frame after a false result.
        function begin(command:Object):Boolean;
        function poll():Boolean;
    }
}
