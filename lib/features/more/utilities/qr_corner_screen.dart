// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../../l10n/app_localizations.dart';
import '../more_corner_design.dart';
import 'qr_screen.dart';

/// ركن QR: إنشاء فقط، صفحة واحدة بلا تبويبات.
///
/// تبويب «تحليل المحتوى» حُذف نهائيًا بأمر أحمد (واجهة وكود
/// وترجمة)، فلا محلّل ولا سجل قراءة في الركن بعد اليوم.
class QrCornerScreen extends StatelessWidget {
  const QrCornerScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: Colors.transparent, // خلفية التطبيق الموحّدة
      body: SafeArea(
        child: Column(
          children: [
            MoreCornerHeader(title: l10n.qrCornerTitle),
            const Expanded(child: QrCreateTab()),
          ],
        ),
      ),
    );
  }
}
