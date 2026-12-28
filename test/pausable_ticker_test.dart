// مؤقتات الواجهة لازم تتوقف لما التطبيق يخرج من المقدمة: عدّاد
// الصلاة وعدّاد الإفطار ونبضة الساعة مش مشاهدة، وكل ثانية في
// الخلفية بتاكل بطارية. الاختبار ده بيثبت التوقف والاستئناف
// وidempotency (الانتقال الواحد بينادي أكتر من نداء).

// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:thalab_app/core/pausable_ticker.dart';

class _Probe extends StatefulWidget {
  const _Probe();

  @override
  State<_Probe> createState() => _ProbeState();
}

class _ProbeState extends State<_Probe> with PausableTicker<_Probe> {
  int starts = 0;
  int stops = 0;

  @override
  void startTicker() => starts++;

  @override
  void stopTicker() => stops++;

  @override
  void initState() {
    super.initState();
    bindTickerLifecycle();
  }

  @override
  void dispose() {
    unbindTickerLifecycle();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

void main() {
  testWidgets('الخلفية توقف المؤقت والعودة تستأنفه مرة واحدة', (t) async {
    await t.pumpWidget(const MaterialApp(home: _Probe()));
    final probe = t.state<_ProbeState>(find.byType(_Probe));
    expect(probe.starts, 0);
    expect(probe.stops, 0);

    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await t.pump();
    expect(probe.stops, 1, reason: 'ثلاث نبضات خلفية = إيقاف واحد');
    expect(probe.tickerPaused, isTrue);

    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pump();
    expect(probe.starts, 1, reason: 'الرجوع = استئناف واحد');
    expect(probe.tickerPaused, isFalse);

    // انتقال تانٍ ما يزوّدش عدّاد الاستئناف بلا إيقاف قبله.
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pump();
    expect(probe.starts, 1);
  });
}
