package {
    import flash.events.*;
    import flash.net.*;
    import flash.utils.*;

    // One JSON line per loopback connection. Only the local build may be loaded.
    public class ControlServer {
        private var listener:ServerSocket = new ServerSocket();
        private var dispatch:Function;

        public function ControlServer(handler:Function) {
            dispatch = handler;
            listener.addEventListener(ServerSocketConnectEvent.CONNECT, accept);
            listener.bind(48551, "127.0.0.1");
            listener.listen();
        }

        public function close():void {
            listener.removeEventListener(ServerSocketConnectEvent.CONNECT, accept);
            listener.close();
        }

        private function accept(event:ServerSocketConnectEvent):void {
            var socket:Socket = event.socket;
            var bytes:ByteArray = new ByteArray();
            var timer:uint = setTimeout(close, 8000);
            function close(e:Event = null):void {
                clearTimeout(timer);
                if (socket.connected) socket.close();
            }
            function reply(value:*):void {
                if (!socket.connected) return;
                socket.writeUTFBytes(JSON.stringify(value) + "\n");
                socket.flush();
                close();
            }
            function read(e:ProgressEvent):void {
                if (socket.bytesAvailable + bytes.length > 4096) { close(); return; }
                socket.readBytes(bytes, bytes.length);
                if (bytes[bytes.length - 1] != 10) return;
                socket.removeEventListener(ProgressEvent.SOCKET_DATA, read);
                try {
                    dispatch(JSON.parse(bytes.toString()), reply);
                } catch (err:Error) { reply({error:String(err)}); }
            }
            socket.addEventListener(IOErrorEvent.IO_ERROR, close);
            socket.addEventListener(Event.CLOSE, close);
            socket.addEventListener(ProgressEvent.SOCKET_DATA, read);
        }
    }
}
