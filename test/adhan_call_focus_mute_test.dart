import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// ADH-03: مراقب المكالمة كان يلغي كتم فقدان التركيز — علم واحد
/// `focusMuted` يتقاسمه مراقب المكالمة (كل ثانية يكتب
/// `focusMuted = inCall`) ومستمع تركيز الصوت، ففقدان تركيز بلا
/// مكالمة يُلغى كتمه خلال ثانية ويعلو الأذان فوق صوت آخر،
/// وعودة التركيز أثناء مكالمة أو بدء التشغيل أثناء فقدان تركيز
/// يمسحان كتمًا قائمًا. العقد: علمان منفصلان `callMuted`
/// و`focusMuted`، كل مسار يكتب علمه فقط، والحجم الفعلي وحالة
/// الشاشة يجمعانهما بـ OR فلا يرجع الصوت إلا بزوال السببين.
void main() {
  final kt = File(
    'android/app/src/main/kotlin/com/au7md/thalab_app/AdhanSystem.kt',
  ).readAsStringSync();

  String segment(String from, String to) {
    final start = kt.indexOf(from);
    if (start < 0) throw StateError('غير موجود: $from');
    final end = kt.indexOf(to, start);
    if (end <= start) throw StateError('غير موجود بعد $from: $to');
    return kt.substring(start, end);
  }

  final watcher = segment(
    'private val callWatcher',
    'private val focusListener',
  );
  final listener = segment('private val focusListener', '// قناة صوت الأذان');
  final startNow = segment('private fun startNow()', '/**\n     * يحدد مصدر');

  test('علمان منفصلان للمكالمة وفقدان التركيز', () {
    expect(kt, contains('private var callMuted = false'));
    expect(kt, contains('private var focusMuted = false'));
  });

  test('مراقب المكالمة يكتب علم المكالمة فقط ولا يمس التركيز', () {
    expect(watcher, contains('callMuted = inCall'));
    expect(
      watcher.contains('focusMuted'),
      isFalse,
      reason: 'مراقب المكالمة كان يلغي كتم فقدان التركيز كل ثانية',
    );
  });

  test('مستمع التركيز يكتب علم التركيز فقط ولا يقرأ وضع المكالمة', () {
    expect(listener, contains('focusMuted = true'));
    expect(listener, contains('focusMuted = false'));
    expect(
      listener.contains('callMuted'),
      isFalse,
      reason: 'عودة التركيز لا تلغي كتم مكالمة جارية',
    );
    expect(
      listener.contains('MODE_IN_CALL'),
      isFalse,
      reason: 'حالة المكالمة مسؤولية مراقبها وحده',
    );
  });

  test('بدء التشغيل يثبّت علم المكالمة ولا يمسح فقدان تركيز سابق', () {
    expect(startNow, contains('callMuted = audio.mode'));
    expect(
      startNow.contains('focusMuted ='),
      isFalse,
      reason: 'فقدان تركيز وصل أثناء البحث لا يُمسح عند البدء',
    );
  });

  test('الحجم الفعلي وحالة الشاشة يجمعان السببين بـ OR', () {
    expect(kt, contains('userMuted || callMuted || focusMuted || silent'));
    expect(kt, contains('"focusMuted" to (callMuted || focusMuted)'));
  });

  test('كل أذان جديد يصفّر العلمين معًا', () {
    final reset = segment('userMuted = false', 'val visibility');
    expect(reset, contains('callMuted = false'));
    expect(reset, contains('focusMuted = false'));
  });
}
