// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/core/ui_kit.dart';

void main() {
  testWidgets('ThalabLoading وFoxErrorState يرسمان ويعمل زر إعادة المحاولة', (
    tester,
  ) async {
    var retries = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              const Expanded(child: ThalabLoading(label: 'جارٍ التحميل…')),
              Expanded(
                child: FoxErrorState(
                  subtitle: 'تعذر الاتصال',
                  onRetry: () => retries++,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.text('جارٍ التحميل…'), findsOneWidget);
    expect(find.text('تعذر الاتصال'), findsOneWidget);
    await tester.tap(find.text('إعادة المحاولة'));
    expect(retries, 1);
  });
}
