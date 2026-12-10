import 'dart:async';
import 'dart:typed_data';

/// A bidirectional stream of discrete messages (frames). Sync logic only
/// talks to this, so any transport (TCP, Bluetooth, Nostr) can carry it.
abstract class FrameChannel {
  Stream<Uint8List> get frames;
  void send(List<int> frame);
  Future<void> close();
}

/// Two connected in-memory channels, for tests.
(FrameChannel, FrameChannel) memoryChannelPair() {
  final aToB = StreamController<Uint8List>();
  final bToA = StreamController<Uint8List>();
  return (_MemoryChannel(bToA, aToB), _MemoryChannel(aToB, bToA));
}

class _MemoryChannel implements FrameChannel {
  _MemoryChannel(this._in, this._out);
  final StreamController<Uint8List> _in;
  final StreamController<Uint8List> _out;

  @override
  Stream<Uint8List> get frames => _in.stream;

  @override
  void send(List<int> frame) {
    if (!_out.isClosed) _out.add(Uint8List.fromList(frame));
  }

  @override
  Future<void> close() async {
    await _out.close();
  }
}

/// Splits a byte stream into frames prefixed with a 4-byte big-endian length.
class LengthPrefixedDecoder
    extends StreamTransformerBase<Uint8List, Uint8List> {
  const LengthPrefixedDecoder({this.maxFrame = 16 * 1024 * 1024});
  final int maxFrame;

  @override
  Stream<Uint8List> bind(Stream<Uint8List> stream) async* {
    final buf = BytesBuilder(copy: false);
    var pending = Uint8List(0);
    await for (final chunk in stream) {
      buf
        ..add(pending)
        ..add(chunk);
      pending = buf.takeBytes();
      var offset = 0;
      while (pending.length - offset >= 4) {
        final len = ByteData.sublistView(
          pending,
          offset,
          offset + 4,
        ).getUint32(0);
        if (len > maxFrame) throw const FormatException('Frame too large');
        if (pending.length - offset - 4 < len) break;
        yield Uint8List.sublistView(pending, offset + 4, offset + 4 + len);
        offset += 4 + len;
      }
      pending = Uint8List.fromList(Uint8List.sublistView(pending, offset));
    }
  }
}

Uint8List lengthPrefixed(List<int> frame) {
  final out = Uint8List(4 + frame.length);
  ByteData.sublistView(out).setUint32(0, frame.length);
  out.setRange(4, out.length, frame);
  return out;
}
