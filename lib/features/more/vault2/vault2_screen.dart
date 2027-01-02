import 'dart:async';
import 'dart:io';

import 'vault2_helpers.dart';

// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/backup_crypto.dart';
import '../../../core/haptics.dart';
import '../../../core/rafiq_notifications_service.dart';
import '../../../core/screen_secure.dart';
import '../../../core/transitions.dart';
import '../../../core/vault_visibility.dart';
import '../../../core/vault2_models.dart';
import '../../../core/vault2_search.dart';
import '../../../core/vault2_store.dart';
import '../../../core/vault2_keystore.dart';
import '../../../l10n/app_localizations.dart';
import '../more_corner_design.dart';
import 'password_generator_screen.dart';
import 'vault2_picker.dart';
import '../../../core/design/thalab_design.dart';
import '../../../core/error_log.dart';
import '../../../core/labelled_switch.dart';
import '../../../core/sensitive_clipboard.dart';

part 'vault2_design_part.dart';
part 'vault2_lock_part.dart';
part 'vault2_actions_part.dart';
part 'vault2_lock_view_part.dart';
part 'vault2_browse_part.dart';
part 'vault2_lists_part.dart';
part 'vault2_setup_part.dart';
part 'vault2_home_part.dart';

/// «خزنة الثعلب السرية» — خزنة واحدة بنظام بصري واحد «رفّ واحد»
/// (vault2_design_part.dart): هيكل ورفّ أدراج وبطاقات وأزرار
/// وأوراق وحوارات واحدة عبر الإعداد والقفل والرئيسية والأدراج
/// والقوائم، بلا أي بقايا لغة «أركان المزيد» القديمة.
///
/// الوظائف كما هي حرفيًا: نفس الرمز يفتح الخزنة الحالية بلا مسح،
/// طرق ٤/٥/٦/نمط/نص وقوة وبصمة قوية اختيارية وإخفاء من المزيد
/// وقفل تلقائي/فوري ومنع لقطة، وأربعة أدراج فقط: حسابات
/// وملاحظات وملفات وكبسولات، بحث بعد الفتح فقط، إضافة/تحرير/
/// حذف/تصدير مشفر مستقل. التشفير والتخزين لم يُمسّا.
/// الكبسولة مفتوحة عند بلوغ موعدها (openAtMs <= الآن)؛
/// وغير الكبسولات لا يحجبها موعد. يطابق منطق القوائم والتذكيرات.
bool vaultCapsuleIsOpen(Vault2Item item, int nowMs) =>
    item.kind != Vault2Kind.capsule || item.openAtMs <= nowMs;

class Vault2Screen extends StatefulWidget {
  const Vault2Screen({super.key});

  @override
  State<Vault2Screen> createState() => _Vault2ScreenState();
}

class _Vault2ScreenState extends State<Vault2Screen>
    with WidgetsBindingObserver {
  final _store = Vault2Store.instance;
  final _localAuth = LocalAuthentication();

  bool _ready = false;
  bool _hasPin = false;
  bool _orphanIndex = false;
  bool _unlocked = false;
  bool _busy = false;
  bool _changing = false;
  bool _authBusy = false;
  // نافذة نظام مفتوحة (اختيار ملف/مشاركة): لا نقفل الجيب بسببها.
  bool _pauseLock = false;
  bool _bioEnabled = false;

  /// طريقة قفل الخزنة الحالية/المختارة عند الإعداد أو التغيير.
  /// القائمة بلا اختيار محفوظ = ٦ أرقام وتفتح كما هي.
  Vault2CredentialMethod _credMethod = Vault2CredentialMethod.pin6;
  Vault2CredentialMethod _chosenMethod = Vault2CredentialMethod.pin6;

  /// خطوة الإعداد: اختيار الطريقة ثم إدخال الرمز وتأكيده.
  bool _choosingMethod = false;

  /// البصمة اختيار صريح فقط: تبدأ مطفأة دائمًا، ولا تُفعَّل
  /// إلا إن حرّك المستخدم المفتاح بنفسه في الإعداد/الإعدادات.
  bool _bioWanted = false;

  /// التحقق من الرمز الحالي قبل تغيير الطريقة (غير الرقم ٦).
  bool _verifyingCurrent = false;

  /// جيل القفل: يزيد مع كل قفل، فأي تحقق/فتح جارٍ أثناء القفل
  /// يعرف أن نتيجته بطلت ولا يطبّقها بعد العودة من الخلفية.
  int _lockEpoch = 0;

  /// داخل الخزنة: الخزانة المعتمدة أولًا، والدرج المفتوح بعدها.
  bool _drawerOpen = false;
  String _entered = '';
  String? _first;
  int _fails = 0;
  DateTime? _lockUntil;
  Timer? _ticker;
  Timer? _autoLockTimer;
  Timer? _clipTimer;

  /// قفل تلقائي بعد خمول: أي لمس داخل الجيب المفتوح يعيد التسليح.
  /// المدة اختيار المستخدم (١/٣/٥/١٠ دقائق) من إعدادات الجيب.
  int _autoLockMinutes = 3;

  /// الدرج الحالي: 0 حسابات، 1 ملاحظات، 2 ملفات، 3 كبسولات.
  int _tab = 0;

  // بحث داخل الجيب المفتوح فقط؛ يُمسح مع أي قفل حتى لا يبقى أثر
  // لما كان يبحث عنه المستخدم بعد إغلاق الجيب.
  final _searchController = TextEditingController();
  String _query = '';

  /// فلتر الدرج الحالي (٠ الكل، ثم خيارات الدرج) واتجاه الفرز.
  /// عرض فقط: لا يمس التخزين، ويُصفَّر مع القفل وتبديل الدرج.
  int _vaultFilter = 0;
  bool _sortNewest = true;

  /// جسر setState لأجزاء part (امتدادات على هذه الحالة).
  void _setState(VoidCallback fn) => setState(fn);

  void _clearSearch() {
    _query = '';
    _searchController.clear();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // منع لقطات الشاشة وإخفاء الجيب في التطبيقات الأخيرة ما دامت
    // الشاشة مفتوحة (إعداد في الإعدادات، والافتراضي مفعّل).
    // M-07: التفعيل متزامن قبل قراءة prefs فلا نافذة غير محمية
    // عند الفتح؛ إن كان الإعداد مطفأً يُلغى عند وصول prefs، وردّها
    // بعد الخروج محروس حتى لا يعيد التفعيل بعد dispose ولا يلغي
    // علم شاشة خزنة أحدث.
    ScreenSecure.apply(true);
    ScreenSecure.enabled().then((on) {
      if (!mounted) return;
      if (!on) ScreenSecure.apply(false);
    });
    _init();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker?.cancel();
    _autoLockTimer?.cancel();
    // مؤقّت مسح الحافظة لا يُلغى هنا قصدًا (كنمط النسخ
    // الاحتياطي): السر المنسوخ لازم يتمسح بعد 30 ثانية حتى لو
    // المستخدم ساب الجيب قبلها، وإغلاق الشاشة لا يلغي الوعد.
    _searchController.dispose();
    // M-07: الإلغاء مشروط بالعلم المطبّق فعلًا، لا بلا شرط —
    // إطفاء المستخدم من داخل الخزنة لا يُلغى مرتين، وتفعيله
    // من داخلها بعد إطفاء افتراضي يُلغى هنا فلا يلتصق بالتطبيق.
    if (ScreenSecure.applied) ScreenSecure.apply(false);
    final store = _store;
    Future.microtask(() async {
      store.lock();
      await store.clearExportTemp();
    });
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // عدّاد الحظر بالموعد النهائي لا بالنبضات: إيقافه في
      // الخلفية لا يمدّ الحظر، والاستئناف يعرض المتبقي الصحيح
      // فورًا (حظر انتهى في الخلفية يزول بلا انتظار نبضة).
      if (_lockUntil != null && DateTime.now().isAfter(_lockUntil!)) {
        _lockUntil = null;
        if (mounted) setState(() {});
      }
      _startTicker();
      return;
    }
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      if (_authBusy || _pauseLock) return;
      _ticker?.cancel();
      _lockNow();
    }
  }

  /// قفل فوري لأي حالة غير مقفولة: مفتوحة أو تغيير أو تحقق
  /// من الرمز الحالي أو إدخال جزئي/أول إدخال — المفتاح
  /// والمحتوى والبحث والسر الجزئي يخرجون من الذاكرة. التحقق
  /// الحالي يدخله المستخدم من خزنة مفتوحة فمفتاح المخزن حي
  /// أثناءه، وحارسه القديم (`_unlocked || _changing`) كان
  /// يتركه كله بعد الخلفية. أول إعداد بلا خزنة يبقى على
  /// اختيار الطريقة (لا شيء يُقفل) مع مسح أي إدخال.
  void _lockNow() {
    _autoLockTimer?.cancel();
    _lockEpoch++;
    if (mounted) {
      setState(() {
        _unlocked = false;
        _changing = false;
        _choosingMethod = !_hasPin && !_orphanIndex;
        _verifyingCurrent = false;
        _drawerOpen = false;
        _vaultFilter = 0;
        _first = null;
        _entered = '';
        _clearSearch();
      });
    }
    _store.lock();
  }

  /// تسليح/إعادة تسليح القفل التلقائي بالخمول. لا يعمل أثناء
  /// نافذة نظام (منتقي/مشاركة/بصمة) حتى لا يقفل فوقها.
  void _armAutoLock() {
    _autoLockTimer?.cancel();
    if (!_unlocked) return;
    _autoLockTimer = Timer(Duration(minutes: _autoLockMinutes), () {
      if (_authBusy || _pauseLock) {
        _armAutoLock();
        return;
      }
      _lockNow();
    });
  }

  /// مزامنة إشعارات الكبسولات القادمة عبر خدمة الإشعارات الحالية.
  /// النص عام: لا عنوان كبسولة ولا محتواها في الإشعار أبدًا.
  Future<void> _syncCapsuleReminders() async {
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final reminders = <String, DateTime>{
      for (final i in _store.items)
        if (i.kind == Vault2Kind.capsule && i.openAtMs > nowMs)
          i.id: DateTime.fromMillisecondsSinceEpoch(i.openAtMs),
    };
    await RafiqNotificationsService.instance.syncPocketCapsuleReminders(
      reminders,
      title: l10n.vaultKindCapsule,
      body: l10n.vaultCapsuleOpen,
    );
  }

  // ------------------------------------------------------------- الواجهة
  @override
  Widget build(BuildContext context) {
    if (!_ready) {
      return _vaultShell(
        context,
        subtitle: AppLocalizations.of(context).vaultVerifying,
        body: _vaultLoading(
          context,
          AppLocalizations.of(context).vaultVerifying,
        ),
      );
    }
    if (!_unlocked) {
      // أول فتح أو تغيير الطريقة: شاشة الاختيار المعتمدة ثم
      // الإدخال. خزنة قائمة برقم ٦: شاشة قفل بنفس النظام.
      if (_choosingMethod) return _buildMethodChoice(context);
      // فهرس يتيم بلا مفتاح: شاشة قفل تعرضه صراحة (احتفاظ/حذف)
      // بدل إدخال إعداد يصطدم به عند الحفظ.
      if (_orphanIndex && !_hasPin) return _buildLock(context);
      if (!_hasPin || _changing || _verifyingCurrent) {
        return _buildCredentialEntry(context);
      }
      if (_credMethod != Vault2CredentialMethod.pin6) {
        return _buildCredentialEntry(context);
      }
      return _buildLock(context);
    }
    // أي لمس يعيد تسليح قفل الخمول.
    return Listener(
      onPointerDown: (_) => _armAutoLock(),
      child: _drawerOpen
          ? PopScope(
              canPop: false,
              onPopInvokedWithResult: (didPop, _) {
                if (!didPop) setState(() => _drawerOpen = false);
              },
              child: _buildVault(context),
            )
          : _buildVaultHome(context),
    );
  }
}
