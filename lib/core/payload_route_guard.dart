// ignore: deprecated_member_use
import 'package:flutter/material.dart';

/// قرار فتح وجهة حمولة ودجت/إشعار فوق المكدس الحالي بدل
/// مسحه بـpopUntil: حوار/ورقة مفتوحة أو شاشة تحرير غير
/// محفوظ يحرسها PopScope مانع، وpopUntil كان يتجاوز
/// الحارس ويمسح العمل والحوار معًا بلا سؤال.
bool payloadShouldPushAbove({
  required bool hasPopupAboveRoot,
  required bool hasBlockingPopScopeAboveRoot,
}) => hasPopupAboveRoot || hasBlockingPopScopeAboveRoot;

/// مراقب مسارات يعرف ما فوق الجذر الآن: أي PopupRoute
/// (حوار/ورقة) أو مسار PopScope فيه مانع للرجوع
/// (popDisposition == doNotPop، كتحرير غير محفوظ).
/// مسار الجذر نفسه مستثنى: قشرته PopScope مانع دائمًا
/// وpopUntil يُبقيه أصلًا.
class PayloadRouteGuard extends NavigatorObserver {
  PayloadRouteGuard._();
  static final PayloadRouteGuard instance = PayloadRouteGuard._();

  final List<Route<dynamic>> _stack = [];

  bool get shouldPushAbove {
    final aboveRoot = _stack.skip(1);
    return payloadShouldPushAbove(
      hasPopupAboveRoot: aboveRoot.any((r) => r is PopupRoute),
      hasBlockingPopScopeAboveRoot: aboveRoot.any(
        (r) => r.popDisposition == RoutePopDisposition.doNotPop,
      ),
    );
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _stack.add(route);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _stack.remove(route);
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _stack.remove(route);
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    final i = oldRoute == null ? -1 : _stack.indexOf(oldRoute);
    if (i >= 0 && newRoute != null) {
      _stack[i] = newRoute;
    } else if (newRoute != null) {
      _stack.add(newRoute);
    }
  }
}
