// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../core/app_info.dart';

bool _registered = false;

/// يسجّل إسناد المحتوى غير الحزمي (خطوط، صور مصحف، تسجيلات) مرة واحدة،
/// عشان يظهر جنب تراخيص الحزم اللي Flutter بيجمعها تلقائيًا.
/// كل إدخال هنا موثّق في تدقيق الاعتماديات والتراخيص أو في الكود نفسه؛
/// ما فيش إسناد أو رخصة مخترعة.
void registerThalabLicenses() {
  if (_registered) return;
  _registered = true;

  // الخطوط المحزومة: نص OFL الكامل من الملفات المرافقة للخطوط نفسها.
  const fonts = <String, String>{
    'خط Amiri': 'assets/google_fonts/OFL-Amiri.txt',
    'خط Amiri Quran': 'assets/google_fonts/OFL-AmiriQuran.txt',
    'خط Readex Pro': 'assets/google_fonts/OFL-ReadexPro.txt',
  };
  LicenseRegistry.addLicense(() async* {
    for (final font in fonts.entries) {
      yield LicenseEntryWithLineBreaks(
        [font.key],
        await rootBundle.loadString(font.value),
      );
    }
  });

  LicenseRegistry.addLicense(() async* {
    // نص الآيات وبيانات السور/الصفحات/الأجزاء: محزومة داخل التطبيق عبر
    // حزمة quran 1.3.3 (رخصتها MIT وتظهر تلقائيًا ضمن تراخيص الحزم).
    // الحزمة نفسها لا توثّق مصدر النص الأصلي، فلا ننسبه لطبعة بعينها؛
    // التفاصيل والتحقق في docs/QURAN_SOURCE.md.
    yield const LicenseEntryWithLineBreaks(
      ['نص القرآن الكريم'],
      'نص الآيات وبيانات السور والصفحات والأجزاء محزومة داخل التطبيق '
          'وتعمل بدون إنترنت، عبر حزمة quran الإصدار 1.3.3 من pub.dev '
          '(المشروع: github.com/aqeelshamz/quran، ورخصة الحزمة MIT).\n'
          'الحزمة لا توثّق مصدر نصّها الأصلي، لذلك لا ينسب التطبيق النص '
          'إلى طبعة أو جهة بعينها. صور صفحات المصحف المصوّرة منفصلة عن '
          'هذا النص ومذكور إسنادها في إدخال «صور صفحات المصحف».',
    );
    yield const LicenseEntryWithLineBreaks(
      ['صور صفحات المصحف'],
      'حقوق الرسم لمجمع الملك فهد، ومساهمة quran.ws مرخّصة برخصة '
          'المشاع الإبداعي CC BY 4.0 (نسب المصنّف 4.0 دولي).\n'
          'نص الرخصة: https://creativecommons.org/licenses/by/4.0/\n'
          'تفاصيل الإسناد في ملف NOTICE بمستودع thalab-legal.',
    );
    yield const LicenseEntryWithLineBreaks(
      ['تسجيلات الأذان'],
      'تسجيلات الأذان بأصوات: أذان الحرم المكي (مدمج في التطبيق)، '
          'والشيخ نور الدين المغربي، والشيخ عبد الباسط عبد الصمد، '
          'والشيخ مصطفى إسماعيل، وأذان الفجر — الكويت، '
          'والشيخ مشاري العفاسي، والشيخ ناصر القطامي، '
          'وأذان الفجر — مصر، والشيخ حمد الدغريري، '
          'والشيخ حمزة المجالي. التسجيلات غير المدمجة تُنزَّل عند '
          'الطلب من مستودع المشروع.\n'
          'قال مطوّر التطبيق بتاريخ 2026-12-13 إن هذه التسجيلات '
          'حُصل عليها من مواقع إسلامية مثل إسلام ويب (IslamWeb). '
          'رخصة إعادة توزيعها ما زالت غير موثّقة لكل ملف على حدة: '
          'لا نص رخصة ولا إذن موثّق ولا إذن مدّعى، '
          'وحقوق الصور المضمّنة داخل بعض ملفاتها غير موثّقة كذلك، '
          'والتفاصيل '
          'في ملف NOTICE.md بالمستودع.\n'
          'أي صوت أذان تستورده بنفسك من جهازك يبقى على جهازك '
          'وحده ولا يدخل النسخة الاحتياطية، وحقوق استخدامه '
          'مسؤوليتك وحدك.',
    );
    yield const LicenseEntryWithLineBreaks(
      ['أصوات الأجواء'],
      'أصوات الأجواء في مؤقّت التركيز (مطر هادئ، غابة، موقد دافئ) '
          'تُبث من شبكة Pixabay (cdn.pixabay.com).\n'
          'حقوق هذه الأصوات غير موثّقة في مستودع المشروع: لا مؤلف '
          'ولا نص رخصة مسجّل، وهي تُبث عند التشغيل ولا تُحزم في '
          'التطبيق، والتفاصيل في ملف NOTICE.md بالمستودع.',
    );
    yield const LicenseEntryWithLineBreaks(
      ['الأذكار والأدعية'],
      'مرجع كل ذكر مذكور معه داخل التطبيق.',
    );
  });
}

/// شاشة «التراخيص والإسناد»: تراخيص الحزم تلقائيًا + الإسناد اليدوي أعلاه.
void showThalabLicenses(BuildContext context) {
  registerThalabLicenses();
  showLicensePage(
    context: context,
    applicationName: 'الثعلب',
    applicationVersion: AppInfo.display,
    applicationIcon: Image.asset(
      'assets/images/app_logo.png',
      width: 48,
      height: 48,
    ),
    applicationLegalese:
        'جميع الحقوق محفوظة للمطوّر، عدا ما تخصّه تراخيص الطرف الثالث أدناه.',
  );
}
