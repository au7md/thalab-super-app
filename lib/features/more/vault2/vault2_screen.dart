import 'dart:async';
import 'vault2_helpers.dart';
import 'dart:io';
import 'dart:typed_data';

// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/fox_mascot.dart';
import '../../../core/haptics.dart';
import '../../../core/motion.dart';
import '../../../core/pin_hash.dart';
import '../../../core/screen_secure.dart';
import '../../../core/thalab_hub_service.dart';
import '../../../core/theme.dart';
import '../../../core/ui_kit.dart';
import '../../../core/vault2_models.dart';
import '../../../core/vault2_search.dart';
import '../../../core/vault2_store.dart';
import '../../../l10n/app_localizations.dart';
import '../vault/vault_screen.dart';
import 'vault2_picker.dart';
import '../../../core/design/thalab_design.dart';

part 'vault2_lock_part.dart';
part 'vault2_actions_part.dart';
part 'vault2_lock_view_part.dart';
part 'vault2_browse_part.dart';
part 'vault2_lists_part.dart';

// مفاتيح الخزنة القديمة (قراءة فقط، للاستيراد). لا نكتب فيها شيئاً هنا.
const String _kOldPinHash = 'vault_pin_hash_v2';
const String _kOldPinSalt = 'vault_pin_salt_v2';
const String _kOldPlainPin = 'vault_pin_code';
const String _kOldNotesCount = 'vault_notes_count';
const String _kOldCapsCount = 'vault_capsules_count';
const String _kOldNotesJson = 'thalab_vault_notes_json';
const String _kOldCapsJson = 'thalab_time_capsules_json';
const String _kOldDekSalt = 'vault_dek_salt_v1';
const String _kOldDekWrapped = 'vault_dek_wrapped_v1';
const String _kOldSecureDek = 'thalab_vault_dek_v1';

/// الخزنة الجديدة: صور وملفات وملاحظات مشفّرة، مجلدات، ورقم سري من 6 أرقام.
///
/// مستقلّة عن «خزنة الثعلب» القديمة تماماً: لا تقرأ مفاتيحها ولا تكتب فيها
/// إلا في مسار الاستيراد، وهو نسخ بلا أي حذف من القديم.
class Vault2Screen extends StatefulWidget {
  const Vault2Screen({super.key});

  @override
  State<Vault2Screen> createState() => _Vault2ScreenState();
}

class _Vault2ScreenState extends State<Vault2Screen>
    with WidgetsBindingObserver {
  final _store = Vault2Store.instance;
  final _hub = ThalabHubService.instance;
  final _localAuth = LocalAuthentication();

  bool _ready = false;
  bool _hasPin = false;
  bool _orphanIndex = false;
  bool _unlocked = false;
  bool _busy = false;
  bool _changing = false;
  bool _authBusy = false;
  // نافذة نظام مفتوحة (اختيار ملف/مشاركة): لا نقفل الخزنة بسببها.
  bool _pauseLock = false;
  bool _bioEnabled = false;
  String _entered = '';
  String? _first;
  int _fails = 0;
  DateTime? _lockUntil;
  Timer? _ticker;
  int _tab = 0; // 0 صور، 1 ملفات، 2 ملاحظات، 3 مجلدات
  String _folder = ''; // '' الكل، 'root' بدون مجلد، أو معرّف مجلد
  int _legacyCount = 0;
  int _legacyCapsCount = 0;
  bool _migrationOffered = false;
  // بحث داخل الخزنة المفتوحة فقط؛ يُمسح مع أي قفل حتى لا يبقى أثر
  // لما كان يبحث عنه المستخدم بعد إغلاق الخزنة.
  final _searchController = TextEditingController();
  String _query = '';

  /// جسر setState لأجزاء part (امتدادات على هذه الحالة): setState
  /// محمية لا تُستدعى من امتداد، وهذا الاستدعاء نفسه حرفيًا.
  void _setState(VoidCallback fn) => setState(fn);

  void _clearSearch() {
    _query = '';
    _searchController.clear();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    ScreenSecure.enabled().then((on) {
      if (on) ScreenSecure.apply(true);
    });
    _init();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker?.cancel();
    _searchController.dispose();
    ScreenSecure.apply(false);
    final store = _store;
    Future.microtask(() async {
      store.lock();
      await store.clearExportTemp();
    });
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      if (_authBusy || _pauseLock) return;
      if ((_unlocked || _changing) && mounted) {
        setState(() {
          _unlocked = false;
          _changing = false;
          _first = null;
          _entered = '';
          _clearSearch();
        });
        _store.lock();
      }
    }
  }

  // ------------------------------------------------------------- الواجهة
  @override
  Widget build(BuildContext context) {
    if (!_ready) {
      return const Scaffold(
        backgroundColor: Colors.transparent,
        body: Center(child: CircularProgressIndicator()),
      );
    }
    if (!_unlocked) return _buildLock(context);
    return _buildVault(context);
  }
}
