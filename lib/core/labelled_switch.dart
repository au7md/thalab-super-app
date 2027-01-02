// ignore: deprecated_member_use
import 'package:flutter/material.dart';

/// مفتاح تبديل بدلالة مسماة لقارئ الشاشة، بنفس نمط
/// `_labelledSwitch` في مركز الإشعارات: حدّ دلالي مستقل
/// (container) يحمل اسم الصف، فلا يصل قارئ الشاشة إلى
/// مفتاح بلا اسم ولا تندمج تسميته في عقدة البطاقة كلها.
/// الشكل البصري هو [Switch] نفسه بلا أي تغيير: كل خصائص
/// اللون تمر كما هي من موضع الاستعمال.
class LabelledSwitch extends StatelessWidget {
  const LabelledSwitch({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.activeThumbColor,
    this.activeTrackColor,
    this.inactiveThumbColor,
    this.inactiveTrackColor,
    this.trackOutlineColor,
  });

  /// اسم الصف كما يراه المستخدم (عنوانه)، لا وصف مخترع.
  final String label;
  final bool value;
  final ValueChanged<bool>? onChanged;
  final Color? activeThumbColor;
  final Color? activeTrackColor;
  final Color? inactiveThumbColor;
  final Color? inactiveTrackColor;
  final WidgetStateProperty<Color?>? trackOutlineColor;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: label,
      child: Switch(
        value: value,
        onChanged: onChanged,
        activeThumbColor: activeThumbColor,
        activeTrackColor: activeTrackColor,
        inactiveThumbColor: inactiveThumbColor,
        inactiveTrackColor: inactiveTrackColor,
        trackOutlineColor: trackOutlineColor,
      ),
    );
  }
}
