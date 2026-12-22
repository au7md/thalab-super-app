import 'dart:io';

import './support/lib_source.dart';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('النسخ الاحتياطي مشفر افتراضيًا مع تحذير نسيان كلمة السر', () {
    final screen = File('lib/features/more/backup/backup_screen.dart')
        .readAsStringSync();
    final ar = libSource('lib/l10n/app_ar.arb');
    final en = libSource('lib/l10n/app_en.arb');

    expect(screen, contains('bool _encrypt = true;'));
    expect(screen, contains('l10n.backupPasswordWarning'));
    expect(ar, contains('لو نسيتها فلن يمكن استعادة هذه النسخة أبدًا'));
    expect(en, contains('If you forget it, this backup can never be restored'));
    expect(ar, contains('مفعّل افتراضيًا'));
    expect(en, contains('On by default'));
  });
}
