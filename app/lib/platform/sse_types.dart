/// raw JSON of one `snapshot` event
typedef SseListener = void Function(String data);

/// [opened] = the stream delivered at least one event before failing.
/// [closed] = it will not try again by itself: the answer was an error (502
/// from a proxy while Netmap restarts), not a lost connection.
typedef SseErrorListener = void Function(bool opened, {bool closed});

abstract interface class SseConnection {
  void close();
}
