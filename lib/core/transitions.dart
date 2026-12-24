// نظام انتقالات الثعلب الموحّد: حركة هادئة واحدة لكل التطبيق.
//
// ثلاث حركات فقط، كلٌّ في مكانها:
// - SharedAxis: التنقّل العادي بين الشاشات (أفقي، يحترم اتجاه
//   اللغة)، وهو انتقال الثيم الافتراضي، وكل دفعات الشاشات تمر
//   بـThalabPageRoute فتأخذ المدد نفسها من أي مدخل فُتحت.
// - OpenContainer: البطاقة التي تتمدد لتصبح شاشة كاملة.
// - Hero: العنصر نفسه ظاهر في الشاشتين فيسافر بينهما.
//
// تقليل حركة النظام يوقف الثلاثة: الانتقال يصير فوريًا بلا
// انزلاق ولا تمدد ولا سفر، فلا حركة مفروضة على من طلب إيقافها.
// المدد قصيرة وثابتة حتى لا تضيف الانتقالات إحساس بطء، ولا
// تُبنى شاشات ثقيلة أثناء الحركة أكثر مما يبنيه التنقّل العادي.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:animations/animations.dart';

/// نوع محور الانتقال بلا تسريب حزمة animations لباقي الشاشات.
typedef ThalabAxisType = SharedAxisTransitionType;

/// مدد النظام الواحدة: دخول هادئ وخروج أسرع قليلًا.
abstract final class ThalabTransitions {
  static const Duration page = Duration(milliseconds: 320);
  static const Duration pageReverse = Duration(milliseconds: 260);
  static const Duration container = Duration(milliseconds: 380);

  static bool reduced(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context);

  /// انتقال الثيم الافتراضي لكل المنصات: SharedAxis أفقي.
  static const PageTransitionsTheme theme = PageTransitionsTheme(
    builders: {
      TargetPlatform.android: ThalabPageTransitionsBuilder(),
      TargetPlatform.iOS: ThalabPageTransitionsBuilder(),
      TargetPlatform.macOS: ThalabPageTransitionsBuilder(),
      TargetPlatform.windows: ThalabPageTransitionsBuilder(),
      TargetPlatform.linux: ThalabPageTransitionsBuilder(),
      TargetPlatform.fuchsia: ThalabPageTransitionsBuilder(),
    },
  );
}

/// يجعل أي مسار مادي يصل للثيم SharedAxis هادئًا، وفوريًا
/// تمامًا مع تقليل الحركة. دفعات التطبيق نفسها على
/// [ThalabPageRoute] لتوحيد المدد أيضًا، لا الحركة وحدها.
class ThalabPageTransitionsBuilder extends PageTransitionsBuilder {
  const ThalabPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (ThalabTransitions.reduced(context)) return child;
    return SharedAxisTransition(
      animation: animation,
      secondaryAnimation: secondaryAnimation,
      transitionType: SharedAxisTransitionType.horizontal,
      fillColor: Colors.transparent,
      child: child,
    );
  }
}

/// مسار صفحة بنظام الثعلب: SharedAxis أفقي للتنقّل العادي،
/// وscaled للشاشات الحوارية الكاملة (كشاشة الأذان)، وفوري
/// مع تقليل الحركة.
///
/// يرث [MaterialPageRoute] قصدًا: دلالات المسار المادي نفسها
/// (حفظ الحالة، لقطات الانتقال، إيماءات الرجوع) تبقى كما هي،
/// والموحَّد هنا هو الحركة ومددها فقط — فاستبداله بأي دفع
/// مادي مباشر لا يغيّر سلوك الشاشة، ويمنع اختلاف الحركة
/// بحسب المدخل الذي فُتحت منه.
class ThalabPageRoute<T> extends MaterialPageRoute<T> {
  ThalabPageRoute({
    required super.builder,
    super.fullscreenDialog = false,
    this.type = SharedAxisTransitionType.horizontal,
    super.settings,
  });

  final SharedAxisTransitionType type;

  @override
  Duration get transitionDuration => ThalabTransitions.page;

  @override
  Duration get reverseTransitionDuration => ThalabTransitions.pageReverse;

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (ThalabTransitions.reduced(context)) return child;
    return SharedAxisTransition(
      animation: animation,
      secondaryAnimation: secondaryAnimation,
      transitionType: type,
      fillColor: Colors.transparent,
      child: child,
    );
  }
}

/// بطاقة تتمدد لتصبح شاشة (OpenContainer) بشكل البطاقة نفسه:
/// بلا ظل إضافي ولا لون غريب، والخلفية شفافة حتى تبقى خلفية
/// التطبيق هي المشهد. مع تقليل الحركة تفتح الشاشة فورًا.
class ThalabOpenCard extends StatelessWidget {
  const ThalabOpenCard({
    super.key,
    required this.closedBuilder,
    required this.openBuilder,
    this.borderRadius = 24,
    this.onClosed,
  });

  /// البطاقة كما هي في الشاشة المعتمدة، وزرّها يستدعي [open].
  final Widget Function(BuildContext context, VoidCallback open) closedBuilder;
  final WidgetBuilder openBuilder;
  final double borderRadius;
  final VoidCallback? onClosed;

  @override
  Widget build(BuildContext context) {
    if (ThalabTransitions.reduced(context)) {
      return closedBuilder(context, () async {
        await Navigator.of(context)
            .push(ThalabPageRoute<void>(builder: openBuilder));
        onClosed?.call();
      });
    }
    return OpenContainer<void>(
      transitionType: ContainerTransitionType.fade,
      transitionDuration: ThalabTransitions.container,
      closedElevation: 0,
      openElevation: 0,
      closedColor: Colors.transparent,
      openColor: Colors.transparent,
      middleColor: Colors.transparent,
      closedShape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(borderRadius),
      ),
      openShape: const RoundedRectangleBorder(),
      onClosed: (_) => onClosed?.call(),
      closedBuilder: (context, open) => closedBuilder(context, open),
      openBuilder: (context, _) => openBuilder(context),
    );
  }
}

/// عنصر يسافر بين شاشتين (Hero) بهدوء: بلا قفزة حجم، والمكان
/// الأصلي يبقى محجوزًا أثناء السفر حتى لا يهتز التخطيط.
/// مع تقليل الحركة يظهر العنصر مكانه بلا سفر.
class ThalabHero extends StatelessWidget {
  const ThalabHero({super.key, required this.tag, required this.child});

  final Object tag;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (ThalabTransitions.reduced(context)) return child;
    return Hero(
      tag: tag,
      placeholderBuilder: (context, size, child) =>
          SizedBox(width: size.width, height: size.height),
      flightShuttleBuilder: (context, animation, direction, from, to) {
        final shuttle = direction == HeroFlightDirection.push
            ? (to.widget as Hero).child
            : (from.widget as Hero).child;
        return Material(
          type: MaterialType.transparency,
          child: FittedBox(fit: BoxFit.contain, child: shuttle),
        );
      },
      child: child,
    );
  }
}
