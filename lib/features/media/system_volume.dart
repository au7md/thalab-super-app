import 'package:flutter/services.dart';

/// حالة صوت وسائط الجهاز الفعلية (فهرس/أقصى)، لا نسبة كسب مشغل.
class SystemVolumeState {
  final int index;
  final int maxIndex;
  const SystemVolumeState(this.index, this.maxIndex);

  bool get isMuted => index <= 0;
  double get fraction => maxIndex <= 0 ? 0 : index / maxIndex;

  SystemVolumeState copyWith({int? index, int? maxIndex}) =>
      SystemVolumeState(index ?? this.index, maxIndex ?? this.maxIndex);

  @override
  bool operator ==(Object other) =>
      other is SystemVolumeState &&
      other.index == index &&
      other.maxIndex == maxIndex;

  @override
  int get hashCode => Object.hash(index, maxIndex);
}

/// فهرس الصوت بعد سحب رأسي: يبدأ من الفهرس الحالي، ويتراكم كسريًا
/// في [fractionalIndex] عند المستدعي حتى لا تقفز الخطوات الصغيرة.
int systemVolumeIndexForDrag({
  required double fractionalIndex,
  required int maxIndex,
}) =>
    fractionalIndex.round().clamp(0, maxIndex).toInt();

/// قناة صوت الجهاز الأصلية. كل استدعاء يُرجع الحالة الفعلية بعد
/// التطبيق حتى يعرض المؤشر ما حدث فعلًا على هذا الجهاز/OEM.
class SystemVolume {
  SystemVolume._();

  static const MethodChannel channel =
      MethodChannel('com.au7md.thalab_app/system_volume');

  static SystemVolumeState? _parse(Object? raw) {
    if (raw is Map) {
      final index = raw['index'];
      final max = raw['maxIndex'] ?? raw['max'];
      if (index is num && max is num && max > 0) {
        final maxIndex = max.toInt();
        return SystemVolumeState(
          index.toInt().clamp(0, maxIndex).toInt(),
          maxIndex,
        );
      }
    }
    return null;
  }

  static Future<SystemVolumeState?> getState() async {
    try {
      return _parse(await channel.invokeMethod<Object?>('getState'));
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  static Future<SystemVolumeState?> setIndex(int index) async {
    try {
      return _parse(
        await channel.invokeMethod<Object?>('setIndex', {'index': index}),
      );
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }
}
