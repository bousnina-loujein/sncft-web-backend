import 'package:socket_io_client/socket_io_client.dart' as IO;
import 'models.dart';

typedef PositionHandler = void Function(PositionDoc p);

class WS {
  IO.Socket? _socket;
  final PositionHandler onPosition;

  WS({required this.onPosition});

  void connect() {
    try {
      _socket = IO.io('http://localhost:4000', {
        'transports': ['websocket'],
        'autoConnect': true,
      });
      _socket!.on('positionUpdate', (data) {
        try {
          final p = PositionDoc.fromJson(Map<String, dynamic>.from(data as Map));
          onPosition(p);
        } catch (_) {}
      });
    } catch (_) {}
  }

  void dispose() {
    _socket?.dispose();
  }
}
