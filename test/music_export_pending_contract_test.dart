// AUD-25: تصدير Music بلا IS_PENDING — الصف يُدرج ظاهرًا قبل كتابة
// بايت واحد، فتطبيقات أخرى وماسح الوسائط يرون ملفًا جزئيًا أثناء
// النسخ (وموت العملية يتركه منشورًا ناقصًا). والاسم المرجع عند
// فشل الاستعلام كان الاسم المطلوب لا الفعلي، فقد يشير لملف قديم
// عند تصادم (1). وقبل Q فشل النسخ يترك الجزئي على القرص.
// العقد: إدراج معلّق، كتابة متحقق من حجمها، نشر بتصفير المعلّق،
// اسم ومسار فعليان من النظام أو فشل صريح مع حذف الصف، وحذف
// الجزئي قبل Q.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final kt = File(
    'android/app/src/main/kotlin/com/au7md/thalab_app/MainActivity.kt',
  ).readAsStringSync();

  String bodyOf(String start, String end) {
    final from = kt.indexOf(start);
    expect(from, isNonNegative, reason: 'missing $start');
    final to = kt.indexOf(end, from);
    expect(to, greaterThan(from), reason: 'missing $end after $start');
    return kt.substring(from, to);
  }

  String body() => bodyOf(
        'private fun saveAudioToPublicMusic',
        'private fun createNotificationChannels',
      );

  test('الإدراج معلّق IS_PENDING=1 قبل أي كتابة', () {
    final pending = body().indexOf('MediaStore.Audio.Media.IS_PENDING, 1');
    final insert = body().indexOf('contentResolver.insert(');
    final write = body().indexOf('openOutputStream(uri)');
    expect(pending, isNonNegative);
    expect(insert, greaterThan(pending));
    expect(write, greaterThan(insert));
  });

  test('الكتابة متحقق من حجمها والجزئي يُحذف ولا يُنشر', () {
    // نسخ أقصر من المصدر فشل صريح لا نجاح ناقص.
    expect(body(), contains('copied != srcFile.length()'));
    // أي فشل بعد الإدراج يحذف الصف المعلّق.
    expect(body(), contains('contentResolver.delete(uri, null, null)'));
  });

  test('النشر بتصفير IS_PENDING بعد الكتابة وفشله يحذف الصف', () {
    final write = body().indexOf('openOutputStream(uri)');
    final publish = body().indexOf('MediaStore.Audio.Media.IS_PENDING, 0');
    expect(publish, isNonNegative);
    expect(publish, greaterThan(write));
    expect(body(), contains('contentResolver.update(uri,'));
    // تحديث لم يمسّ صفًا = لم يُنشر، فلا ادعاء نجاح.
    expect(body(), contains('updated == 0'));
  });

  test('الاسم والمسار الفعليان من النظام لا المطلوبان', () {
    expect(body(), contains('MediaStore.Audio.Media.RELATIVE_PATH'));
    // لا سقوط صامت للاسم المطلوب عند غياب الفعلي.
    expect(body(), isNot(contains('var actualName = cleanName')));
    expect(body(), contains('actualName.isNullOrEmpty()'));
  });

  test('قبل Q: فشل النسخ أو قصره يحذف الملف الجزئي', () {
    final legacy = body().substring(body().indexOf('} else {'));
    expect(legacy, contains('dst.delete()'));
    expect(legacy, contains('dst.length() != srcFile.length()'));
  });
}
