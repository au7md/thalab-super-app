// ignore_for_file: deprecated_member_use
// كتالوج إشعارات رفيق: مصدر واحد لكل إشعار — بيقول إيه، إمتى بيطلع، وبيفتح فين.
//
// القاعدة: كل إشعار في رفيق لازم يكون ليه فعل واضح (يفتح مكان)، ووقت محدد،
// ومش بيتبعت أكتر من مرة في نفس اليوم لنفس السبب.
import 'package:flutter/material.dart';

import 'components.dart';
import 'tokens.dart';

/// أولوية الإشعار: بتحدد الصوت والأهمية في النظام.
enum RafiqNotifyPriority { high, normal, quiet }

class RafiqNotificationSpec {
  final String id;

  /// العنوان اللي يظهر في شريط الإشعار.
  final String title;

  /// نص الإشعار. اللي بين قوسين بيتعوّض وقت الإرسال.
  final String body;

  /// إمتى بيطلع — مكتوب بلغة مفهومة، وده اللي بيترجم لجدولة في الخدمة.
  final String when;

  final IconData icon;
  final DomainHue hue;
  final RafiqNotifyPriority priority;

  /// الشاشة اللي بيتفتح عليها لما المستخدم يدوس.
  final String opens;

  const RafiqNotificationSpec({
    required this.id,
    required this.title,
    required this.body,
    required this.when,
    required this.icon,
    required this.hue,
    required this.priority,
    required this.opens,
  });
}

/// الإشعارات الأساسية في رفيق. الترتيب هنا هو ترتيب الأهمية اليومية.
const List<RafiqNotificationSpec> kRafiqNotifications = [
  RafiqNotificationSpec(
    id: 'adhan',
    title: 'الأذان',
    body: 'حان وقت صلاة {الصلاة} في {المكان} — الله أكبر.',
    when: 'في وقت كل صلاة، ثابت مهما كان إعداد الهاتف.',
    icon: Icons.mosque_rounded,
    hue: DomainHue.calendar,
    priority: RafiqNotifyPriority.high,
    opens: 'شاشة الصلاة القادمة',
  ),
  RafiqNotificationSpec(
    id: 'adhan_before',
    title: 'قبل الأذان',
    body: 'باقي {١٠} دقايق على {الصلاة} — استعد.',
    when: 'قبل كل صلاة بمدة يختارها المستخدم (افتراضي ١٠ دقايق).',
    icon: Icons.schedule_rounded,
    hue: DomainHue.calendar,
    priority: RafiqNotifyPriority.normal,
    opens: 'شاشة مواقيت الصلاة',
  ),
  RafiqNotificationSpec(
    id: 'adhkar_morning',
    title: 'أذكار الصباح',
    body: 'ابدأ يومك بأذكار الصباح — {عدد} ذكر، حوالي ٥ دقايق.',
    when: 'بعد الفجر بنص ساعة، مرة واحدة في اليوم.',
    icon: Icons.wb_sunny_rounded,
    hue: DomainHue.adhkar,
    priority: RafiqNotifyPriority.normal,
    opens: 'أذكار الصباح',
  ),
  RafiqNotificationSpec(
    id: 'adhkar_evening',
    title: 'أذكار المساء',
    body: 'أذكار المساء جاهزة — {عدد} ذكر، حوالي ٥ دقايق.',
    when: 'بعد العصر، مرة واحدة في اليوم.',
    icon: Icons.wb_twilight_rounded,
    hue: DomainHue.adhkar,
    priority: RafiqNotifyPriority.normal,
    opens: 'أذكار المساء',
  ),
  RafiqNotificationSpec(
    id: 'wird_quran',
    title: 'ورد القرآن',
    body: 'وردك النهاردة {عدد} صفحة — ختمتك وصلت {النسبة}%.',
    when: 'في الوقت اللي بيختاره المستخدم للورد (افتراضي بعد الفجر).',
    icon: Icons.menu_book_rounded,
    hue: DomainHue.quran,
    priority: RafiqNotifyPriority.normal,
    opens: 'المصحف على صفحة وردك',
  ),
  RafiqNotificationSpec(
    id: 'hisn_sleep',
    title: 'أذكار النوم',
    body: 'اقفل يومك بأذكار النوم من حصن المسلم.',
    when: 'بعد العشاء بساعتين، مرة واحدة في اليوم.',
    icon: Icons.bedtime_rounded,
    hue: DomainHue.hisn,
    priority: RafiqNotifyPriority.quiet,
    opens: 'حصن المسلم — أذكار النوم',
  ),
  RafiqNotificationSpec(
    id: 'khatmah_week',
    title: 'ختمتك',
    body: 'خلّصت {عدد} صفحة الأسبوع ده — باقي {باقي} صفحة وتختم.',
    when: 'مرة واحدة أسبوعيًا، مساء الخميس.',
    icon: Icons.auto_stories_rounded,
    hue: DomainHue.quran,
    priority: RafiqNotifyPriority.quiet,
    opens: 'المصحف — ختمتي',
  ),
  RafiqNotificationSpec(
    id: 'jumuah',
    title: 'الجمعة',
    body: 'النهاردة الجمعة — متنساش الصلاة على النبي وتكبيرات الجمعة.',
    when: 'صباح كل جمعة.',
    icon: Icons.mosque_outlined,
    hue: DomainHue.calendar,
    priority: RafiqNotifyPriority.normal,
    opens: 'التقويم — الجمعة',
  ),
  RafiqNotificationSpec(
    id: 'ramadan_count',
    title: 'رمضان',
    body: 'باقي {عدد} يوم على رمضان — جهّز خطتك للشهر.',
    when: 'مرة واحدة أسبوعيًا في شعبان فقط.',
    icon: Icons.nightlight_round,
    hue: DomainHue.calendar,
    priority: RafiqNotifyPriority.quiet,
    opens: 'التقويم — المناسبات',
  ),
];

/// بطاقة إشعار زي ما بتظهر جوه رفيق (مركز الإشعارات والسجل).
class RafiqNotificationCard extends StatelessWidget {
  final RafiqNotificationSpec spec;
  final String? bodyOverride;
  final String? timeLabel;
  final bool unread;
  final VoidCallback? onTap;

  const RafiqNotificationCard({
    super.key,
    required this.spec,
    this.bodyOverride,
    this.timeLabel,
    this.unread = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final hue = spec.hue.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: ThalabSpace.x2),
      child: ThalabCard(
        padding: const EdgeInsets.fromLTRB(
          ThalabSpace.x3,
          ThalabSpace.x3,
          ThalabSpace.x3,
          ThalabSpace.x3,
        ),
        elevated: false,
        onTap: onTap,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ThalabIconChip(icon: spec.icon, color: hue, size: 36),
            const SizedBox(width: ThalabSpace.x3),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          spec.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: ThalabType.body.copyWith(
                            fontWeight: FontWeight.w800,
                            color: ThalabPalette.ink(context),
                          ),
                        ),
                      ),
                      if (timeLabel != null)
                        Text(
                          timeLabel!,
                          style: ThalabType.caption.copyWith(
                            color: ThalabPalette.inkTertiary(context),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    bodyOverride ?? spec.body,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: ThalabType.caption.copyWith(
                      color: ThalabPalette.inkSecondary(context),
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
            if (unread)
              Padding(
                padding: const EdgeInsets.only(right: ThalabSpace.x2, top: 6),
                child: Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    color: ThalabPalette.accent(context),
                    shape: BoxShape.circle,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
