part of 'music_controller.dart';

/// قائمة الانتظار — اتقصّت من music_controller.dart زي ما هي.
extension MusicControllerQueue on MusicController {
  void playNext(ThalabAudioTrack t) {
    if (_queue.isEmpty || _orderPos < 0) {
      playList(<ThalabAudioTrack>[t], 0);
      return;
    }
    final qi = _queue.length;
    _queue.add(t);
    _order.insert(_orderPos + 1, qi);
    _say(_l10n.musicWillPlayNext);
    _notify();
  }

  void addToQueue(ThalabAudioTrack t) {
    if (_queue.isEmpty || _orderPos < 0) {
      playList(<ThalabAudioTrack>[t], 0);
      return;
    }
    final qi = _queue.length;
    _queue.add(t);
    _order.add(qi);
    _say(_l10n.musicAddedToQueueEnd);
    _notify();
  }

  void removeFromQueueAt(int orderIdx) {
    if (orderIdx < 0 || orderIdx >= _order.length || orderIdx == _orderPos) {
      return;
    }
    final qIdx = _order[orderIdx];
    _queue.removeAt(qIdx);
    _order.removeAt(orderIdx);
    for (var i = 0; i < _order.length; i++) {
      if (_order[i] > qIdx) _order[i] = _order[i] - 1;
    }
    if (orderIdx < _orderPos) _orderPos--;
    _notify();
  }

  void moveInQueue(int oldIdx, int newIdx) {
    if (_orderPos < 0 || _orderPos >= _order.length) return;
    if (oldIdx < 0 || oldIdx >= _order.length) return;
    if (newIdx < 0 || newIdx >= _order.length) return;
    final curQ = _order[_orderPos];
    final v = _order.removeAt(oldIdx);
    _order.insert(newIdx, v);
    _orderPos = _order.indexOf(curQ);
    _notify();
  }

  void clearQueueExceptCurrent() {
    final t = current;
    if (t == null) return;
    _queue = <ThalabAudioTrack>[t];
    _order = <int>[0];
    _orderPos = 0;
    _notify();
  }

  Future<void> jumpToOrderPos(int pos) => _playOrderPos(pos);

  void _purgeFromQueue(Set<String> ids) {
    final keep = <ThalabAudioTrack>[];
    final map = <int, int>{};
    for (var i = 0; i < _queue.length; i++) {
      if (!ids.contains(_queue[i].id)) {
        map[i] = keep.length;
        keep.add(_queue[i]);
      }
    }
    final newOrder = <int>[];
    var newPos = -1;
    for (var o = 0; o < _order.length; o++) {
      final m = map[_order[o]];
      if (m != null) {
        if (o == _orderPos) newPos = newOrder.length;
        newOrder.add(m);
      }
    }
    _queue = keep;
    _order = newOrder;
    _orderPos = newPos;
  }
}
