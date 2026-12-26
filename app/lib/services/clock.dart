import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

/// Network-corrected time (SNTP), because a snipe is won by fractions of a second.
class Clock {
  Duration offset = Duration.zero;
  bool synced = false;

  DateTime now() => DateTime.now().toUtc().add(offset);
  int nowMs() => now().millisecondsSinceEpoch;

  Future<void> sync() async {
    Duration? bestOffset;
    Duration? bestTrip;
    for (var i = 0; i < 3; i++) {
      try {
        final (off, trip) = await _probe('time.google.com');
        if (bestTrip == null || trip < bestTrip) {
          bestTrip = trip;
          bestOffset = off;
        }
      } catch (_) {
        // Blocked UDP or offline: keep the previous value.
      }
    }
    if (bestOffset != null) {
      offset = bestOffset;
      synced = true;
    }
  }

  Future<(Duration, Duration)> _probe(String host) async {
    final address = (await InternetAddress.lookup(host, type: InternetAddressType.IPv4)).first;
    final socket = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
    final reply = Completer<(Uint8List, int)>();
    final sub = socket.listen((event) {
      if (event != RawSocketEvent.read) return;
      final datagram = socket.receive();
      if (datagram != null && datagram.data.length >= 48 && !reply.isCompleted) {
        reply.complete((datagram.data, DateTime.now().microsecondsSinceEpoch));
      }
    });
    try {
      final request = Uint8List(48)..[0] = 0x1B;
      final sent = DateTime.now().microsecondsSinceEpoch;
      socket.send(request, address, 123);
      final (data, received) = await reply.future.timeout(const Duration(seconds: 2));
      final view = ByteData.sublistView(data);
      int stamp(int at) =>
          (view.getUint32(at) - 2208988800) * 1000000 + (view.getUint32(at + 4) * 1000000 >> 32);
      final serverIn = stamp(32);
      final serverOut = stamp(40);
      return (
        Duration(microseconds: ((serverIn - sent) + (serverOut - received)) ~/ 2),
        Duration(microseconds: (received - sent) - (serverOut - serverIn)),
      );
    } finally {
      await sub.cancel();
      socket.close();
    }
  }
}
