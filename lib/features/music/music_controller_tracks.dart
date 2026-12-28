part of 'music_controller.dart';

/// أسماء الملفات وحذفها وتصديرها — اتقصّت من music_controller.dart زي ما هي.
extension MusicControllerTracks on MusicController {
  Future<void> renameTrack(ThalabAudioTrack t, String newName) async {
    final n = newName.trim();
    if (n.isEmpty) return;
    customTitles[t.id] = n;
    _notify();
    await AudioStudioUtils.saveCustomTitles(customTitles);
  }

  Future<void> resetTitle(ThalabAudioTrack t) async {
    customTitles.remove(t.id);
    _notify();
    await AudioStudioUtils.saveCustomTitles(customTitles);
  }

  Future<int> deleteTracks(List<ThalabAudioTrack> list) async {
    if (list.isEmpty) return 0;
    final deletedIds = <String>{};
    final deviceIds = <String>[];
    final devicePaths = <String>[];
    final cur = current;

    for (final t in list) {
      if (t.isFileOnly) {
        try {
          final f = File(t.path);
          // احترام نتيجة الحذف الداخلي (AUD-13): الغياب وحده ليس
          // حذفًا — مسار على تخزين غير مركّب يبدو غائبًا، وحسابه
          // محذوفًا يطهر المفضلة والقوائم والعناوين لملف قد يعود.
          // لا يُحسب إلا ملف كان موجودًا وحُذف وتأكد زواله.
          if (await f.exists()) {
            await f.delete();
            if (!await f.exists()) deletedIds.add(t.id);
          }
        } catch (e) {
          debugPrint('music_controller.dart: delete recording file failed: $e');
        }
      } else {
        deviceIds.add(t.id);
        devicePaths.add(t.path);
      }
    }
    if (deviceIds.isNotEmpty) {
      try {
        // العقد: قائمة المحذوف فعلًا — الدفعة المختلطة قد تنجح جزئيًا.
        final removed = await AudioChannelHub.channel
            .invokeMethod<List<dynamic>>('deleteAudios', <String, dynamic>{
              'ids': deviceIds,
              'paths': devicePaths,
            });
        if (removed != null) {
          // لا يُقبل من الإرجاع إلا معرّف طُلب في هذه الدفعة فعلًا،
          // فلا يدخل تطهير التنظيم مقطع لم يُطلب حذفه.
          deletedIds.addAll(
            removed.map((e) => e.toString()).where(deviceIds.contains),
          );
        }
      } catch (e) {
        debugPrint('music_controller.dart: delete device recording failed: $e');
      }
    }
    if (deletedIds.isEmpty) return 0;

    if (cur != null && deletedIds.contains(cur.id)) {
      await player.stop();
      // بفحص مالك: حذف الحالي لا يقتل إشعار تلاوة جارية.
      await _hub.hideMediaNotification('music');
    }
    _purgeFromQueue(deletedIds);
    if (cur != null && deletedIds.contains(cur.id)) _endSession();
    favorites.removeAll(deletedIds);
    for (final id in deletedIds) {
      playCounts.remove(id);
      listeningStats.remove(id);
    }
    recentIds.removeWhere(deletedIds.contains);
    for (final l in playlists.values) {
      l.removeWhere(deletedIds.contains);
    }
    // لا يتامى في بقية الخرائط أيضًا (كانت بتتراكم للأبد).
    recentIds.removeWhere(deletedIds.contains);
    playCounts.removeWhere((id, _) => deletedIds.contains(id));
    customTitles.removeWhere((id, _) => deletedIds.contains(id));
    _resume.removeWhere((id, _) => deletedIds.contains(id));
    // كلمات مقطع محذوف يتيمة بلا مقطع: تُحذف معه لا تبقى للأبد.
    final hadLyrics = lyrics.length;
    lyrics.removeWhere((id, _) => deletedIds.contains(id));
    _notify();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('audio_favorite_ids', favorites.toList());
    await prefs.setStringList('audio_recent_ids', recentIds);
    await _saveJson('audio_custom_playlists', playlists);
    await _saveJson('audio_play_counts', playCounts);
    await _saveJson('audio_custom_titles', customTitles);
    await _saveJson('audio_resume_positions', _resume);
    if (lyrics.length != hadLyrics) await _saveLyrics();
    await _saveListeningStats();
    await loadLibrary(silent: true);
    return deletedIds.length;
  }

  Future<int> exportToMusicFolder(List<ThalabAudioTrack> list) async {
    var n = 0;
    for (final t in list) {
      try {
        final out =
            await AudioChannelHub.channel.invokeMethod<String>(
              'exportToMusicFolder',
              <String, dynamic>{
                'srcPath': t.path,
                'title': AudioStudioUtils.safeFileName(titleOf(t)),
                'subFolder': 'Thalab Recordings',
              },
            ) ??
            '';
        if (out.isNotEmpty) n++;
      } catch (e) {
        ErrorLog.instance.record(
          'music: export track to folder failed',
          StackTrace.current,
          kind: 'media',
          where: 'music:export-to-folder',
          errorType: '${e.runtimeType}',
        );
      }
    }
    if (n > 0) await loadLibrary(silent: true);
    return n;
  }
}
