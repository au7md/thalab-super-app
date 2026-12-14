// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../core/adhan_sounds.dart';
import '../../core/app_info.dart';
import '../../core/locale_controller.dart';
import '../../l10n/app_localizations.dart';

bool _registered = false;

/// يسجّل إسناد المحتوى غير الحزمي (خطوط، صور مصحف، تسجيلات) مرة واحدة،
/// عشان يظهر جنب تراخيص الحزم اللي Flutter بيجمعها تلقائيًا.
/// كل إدخال هنا موثّق في تدقيق الاعتماديات والتراخيص أو في الكود نفسه؛
/// ما فيش إسناد أو رخصة مخترعة.
void registerThalabLicenses() {
  if (_registered) return;
  _registered = true;
  // LicenseRegistry يسجّل مرة واحدة في عمر العملية، فالنصوص بلغة
  // الواجهة وقت أول فتح؛ تغيير اللغة بعدها لا يعيد التسجيل.
  final l10n = lookupAppLocalizations(LocaleController.instance.locale.value);

  // الخطوط المحزومة: نص OFL الكامل من الملفات المرافقة للخطوط نفسها.
  final fonts = <String, String>{
    l10n.licensesFontAmiri: 'assets/google_fonts/OFL-Amiri.txt',
    l10n.licensesFontAmiriQuran: 'assets/google_fonts/OFL-AmiriQuran.txt',
    l10n.licensesFontReadex: 'assets/google_fonts/OFL-ReadexPro.txt',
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
    yield LicenseEntryWithLineBreaks(
      [l10n.licensesQuranTextTitle],
      l10n.licensesQuranTextBody,
    );
    yield LicenseEntryWithLineBreaks(
      [l10n.licensesMushafImagesTitle],
      l10n.licensesMushafImagesBody,
    );
    yield LicenseEntryWithLineBreaks(
      [l10n.licensesAdhanTitle],
      l10n.licensesAdhanBody,
    );
    // نسب كل تسجيل مدمج على حدة، مولّد من بيانات الكتالوج نفسها
    // (المؤلف والرخصة ورابطاها والمصدر والتعديلات) حتى لا يفترق
    // المعروض هنا عن الكود وNOTICE.md.
    for (final sound in AdhanSounds.all) {
      yield LicenseEntryWithLineBreaks(
        [sound.nameFor(l10n)],
        sound.attributionText(l10n),
      );
    }
    yield LicenseEntryWithLineBreaks(
      [l10n.licensesAmbienceTitle],
      l10n.licensesAmbienceBody,
    );
    yield LicenseEntryWithLineBreaks(
      [l10n.licensesAdhkarTitle],
      l10n.licensesAdhkarBody,
    );
  });
}

/// شاشة «التراخيص والإسناد»: تراخيص الحزم تلقائيًا + الإسناد اليدوي أعلاه.
void showThalabLicenses(BuildContext context) {
  registerThalabLicenses();
  showLicensePage(
    context: context,
    applicationName: AppLocalizations.of(context).appTitle,
    applicationVersion: AppInfo.display,
    applicationIcon: Image.asset(
      'assets/images/app_logo.png',
      width: 48,
      height: 48,
    ),
    applicationLegalese: AppLocalizations.of(context).licensesLegalese,
  );
}
