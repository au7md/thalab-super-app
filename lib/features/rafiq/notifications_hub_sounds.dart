part of 'notifications_hub_screen.dart';

// جزء من نفس مكتبة notifications_hub_screen.dart، فالدوال دي أعضاء في
// _NotificationsHubScreenState و`setState` عليها مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member

/// أصوات الأذان: استيراد صوت المستخدم وتسميته وحذفه ومعاينته.
/// اتقصّ من notifications_hub_screen.dart زي ما هو، بلا أي تغيير.

extension _NotificationsHubSounds on _NotificationsHubScreenState {
  /// استيراد صوت أذان خاص عبر نافذة ملفات النظام (SAF بلا صلاحية
  /// تخزين)، ثم نسخة داخل تخزين التطبيق — الأصل على الجهاز لا يُمس.
  Future<void> _importUserSound() async {
    if (_importingUserSound) return;
    final l10n = AppLocalizations.of(context);
    Haptics.selectionClick();
    setState(() => _importingUserSound = true);
    List<Vault2PickedFile> picked = const [];
    try {
      picked = await Vault2Picker.pick(
        imagesOnly: false,
        multiple: false,
        mimeType: 'audio/*',
        maxBytes: UserAdhanSounds.maxBytes,
      );
      if (picked.isEmpty || !mounted) return;
      final file = picked.first;
      final sound = await UserAdhanSounds.importFile(
        sourcePath: file.path,
        originalName: file.name,
        mime: file.mime,
        fallbackName: l10n.notifUserSoundDefaultName,
      );
      await _refreshAvailable();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.notifUserSoundImported(sound.name))),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(_userSoundError(l10n, e))));
    } finally {
      await Vault2Picker.cleanup(picked);
      if (mounted) setState(() => _importingUserSound = false);
    }
  }

  Future<void> _renameUserSound(UserAdhanSound sound) async {
    final l10n = AppLocalizations.of(context);
    final controller = TextEditingController(text: sound.name);
    final newName = await showDialog<String>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Text(l10n.notifUserSoundRenameTitle),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: UserAdhanSounds.maxNameLength,
          textInputAction: TextInputAction.done,
          decoration: InputDecoration(
            labelText: l10n.notifUserSoundRenameTitle,
          ),
          onSubmitted: (v) => Navigator.of(dialogCtx).pop(v),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(),
            child: Text(l10n.commonCancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(controller.text),
            child: Text(l10n.commonSave),
          ),
        ],
      ),
    );
    controller.dispose();
    if (newName == null || !mounted) return;
    try {
      final renamed = await UserAdhanSounds.rename(sound.id, newName);
      await _refreshAvailable();
      // الاسم الجديد لازم يوصل لنص إشعارات الأذان المجدولة —
      // في الخلفية، بلا تعليق رسالة النجاح على مئات الجدولات.
      RafiqNotificationsService.instance.requestResyncFromSavedLocation();
      _diagStale = true;
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.notifUserSoundRenamed(renamed.name))),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(_userSoundError(l10n, e))));
    }
  }

  Future<void> _deleteUserSound(UserAdhanSound sound) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Text(l10n.notifUserSoundDeleteTitle(sound.name)),
        content: Text(l10n.notifUserSoundDeleteBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: Text(l10n.commonCancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            child: Text(l10n.commonDelete),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    if (_previewing == sound.id) {
      await RafiqNotificationsService.instance.nativeAction('stop');
      if (mounted) setState(() => _previewing = null);
    }
    await UserAdhanSounds.delete(sound.id);
    // أي صلاة كانت تستخدمه ترجع لمؤذنها الافتراضي صراحة، لا
    // اختيار معلّق ولا تنبيه نظام.
    final prefs = await SharedPreferences.getInstance();
    for (final prayer in _prayers) {
      if (_muezzin[prayer.key] == sound.id) {
        _muezzin[prayer.key] = AdhanSounds.defaultMuezzinFor(prayer.key);
        await prefs.setString(
          'prayer_muezzin_${prayer.key}',
          _muezzin[prayer.key]!,
        );
      }
    }
    await _refreshAvailable();
    RafiqNotificationsService.instance.requestResyncFromSavedLocation();
    _diagStale = true;
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(l10n.notifSoundDeleted(sound.name))));
  }

  Future<void> _previewMuezzin(String key, String muezzinId) async {
    final l10n = AppLocalizations.of(context);
    Haptics.selectionClick();
    if (_previewing == muezzinId) {
      await RafiqNotificationsService.instance.nativeAction('stop');
      if (mounted) setState(() => _previewing = null);
      return;
    }
    // لا معاينة وهمية: اختيار بلا تسجيل على الجهاز (كتالوج غير
    // مربوط مثلًا) لا يُشغِّل صوتًا آخر على أنه صوته؛ نقول السبب.
    if (!_available.contains(muezzinId)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.notifCatalogPreviewUnavailable)),
      );
      return;
    }
    final playId = await AdhanSounds.resolvedId(muezzinId);
    final ok = await RafiqNotificationsService.instance.nativeAction(
      'playNow',
      {
        'title': l10n.notifPreviewListen,
        'body': _nameOf(muezzinId),
        'muezzin': nativeMuezzinArg(muezzinId, playId),
        'followRinger': false,
        'strength': 1,
        'vibrate': false,
      },
    );
    if (!mounted) return;
    setState(() => _previewing = ok ? muezzinId : null);
  }

  /// معاينة صوت قبل الفجر بنفس مشغّل المنبّه الأصلي (مرة
  /// واحدة وبمستوى صوت المنبّه المضبوط)، والضغط ثانية يوقف.
  Future<void> _previewFajrPre(String sound, int volumePct) async {
    final l10n = AppLocalizations.of(context);
    Haptics.selectionClick();
    if (_previewing == sound) {
      await RafiqNotificationsService.instance.nativeAction('stop');
      if (mounted) setState(() => _previewing = null);
      return;
    }
    final ok = await RafiqNotificationsService.instance.nativeAction(
      'playNow',
      {
        'title': l10n.notifFajrPreTitle,
        'body': FajrPreAlarmSettings.displayNameFor(
          sound,
          arabic: l10n.localeName.startsWith('ar'),
        ),
        'muezzin': sound,
        'followRinger': false,
        'strength': 1,
        'vibrate': false,
        'repeatCount': 1,
        'volumePct': volumePct,
        'stopLabel': l10n.notifFajrPreStop,
        'prayerKey': 'fajr_pre',
      },
    );
    if (mounted) setState(() => _previewing = ok ? sound : null);
  }
}
