part of 'music_controller.dart';

/// مقاطع التدريب والتفريغ — اتقصّت من music_controller.dart زي ما هي.
extension MusicControllerPractice on MusicController {
  Future<void> _savePracticeSegments() async {
    final prefs = await SharedPreferences.getInstance();
    if (practiceSegments.isEmpty) {
      await prefs.remove(practiceSegmentsPrefsKey);
    } else {
      await prefs.setString(
          practiceSegmentsPrefsKey, encodePracticeSegments(practiceSegments));
    }
  }

  Future<void> _saveTranscripts() async {
    final prefs = await SharedPreferences.getInstance();
    if (transcripts.isEmpty) {
      await prefs.remove(transcriptsPrefsKey);
    } else {
      await prefs.setString(
          transcriptsPrefsKey, encodeTranscripts(transcripts));
    }
  }

  Future<bool> savePracticeSegment(PracticeSegment segment) async {
    if (!segment.isValid) return false;
    practiceSegments = upsertPracticeSegment(practiceSegments, segment);
    _notify();
    await _savePracticeSegments();
    return true;
  }

  Future<void> deletePracticeSegment(String id) async {
    if (activePracticeLoop.value?.id == id) activePracticeLoop.value = null;
    practiceSegments = practiceSegments.where((s) => s.id != id).toList();
    _notify();
    await _savePracticeSegments();
  }

  List<PracticeSegment> practiceSegmentsFor(ThalabAudioTrack track) {
    final key = practiceTrackKeyOf(titleOf(track), track.durationSeconds);
    return practiceSegments.where((s) => s.trackKey == key).toList();
  }

  void setPracticeLoop(PracticeSegment? segment) {
    if (segment != null) {
      final playing = current;
      if (playing == null ||
          practiceTrackKeyOf(titleOf(playing), playing.durationSeconds) !=
              segment.trackKey) {
        return;
      }
    }
    activePracticeLoop.value = segment;
    _notify();
  }

  void _enforcePracticeLoop(Duration p) {
    final loop = activePracticeLoop.value;
    if (loop == null || _practiceSeeking || !player.playing) return;
    final playing = current;
    if (playing == null ||
        practiceTrackKeyOf(titleOf(playing), playing.durationSeconds) !=
            loop.trackKey) {
      activePracticeLoop.value = null;
      return;
    }
    if (!loop.shouldLoopBack(p.inSeconds)) return;
    _practiceSeeking = true;
    unawaited(player
        .seek(Duration(seconds: loop.startSeconds))
        .catchError((_) {})
        .whenComplete(() => _practiceSeeking = false));
  }

  Future<bool> playPracticeSegment(PracticeSegment segment) async {
    final track = resolvePracticeTrack(segment, tracks, titleOf);
    if (track == null) return false;
    await setSpeed(segment.speed);
    await playList(
      <ThalabAudioTrack>[track],
      0,
      exactOrder: true,
      startAt: Duration(seconds: segment.startSeconds),
    );
    activePracticeLoop.value = segment;
    _notify();
    return true;
  }

  TranscriptDoc transcriptFor(ThalabAudioTrack track) {
    final key = practiceTrackKeyOf(titleOf(track), track.durationSeconds);
    for (final doc in transcripts) {
      if (doc.trackKey == key) return doc;
    }
    return TranscriptDoc(
      trackKey: key,
      trackTitle: titleOf(track),
      durationSeconds: track.durationSeconds,
    );
  }

  Future<void> saveTranscript(TranscriptDoc doc) async {
    transcripts = upsertTranscript(transcripts, doc);
    _notify();
    await _saveTranscripts();
  }

  Future<int> transcriptToFlashcards(
    TranscriptDoc doc, {
    required String Function(TranscriptLine line) frontOf,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    String? existing;
    try {
      existing = prefs.getString(flashcardsPrefsKey);
    } catch (_) {
      existing = null;
    }
    final merged = mergeTranscriptFlashcards(existing, doc, frontOf: frontOf);
    if (merged.added > 0) {
      await prefs.setString(flashcardsPrefsKey, merged.encoded);
    }
    return merged.added;
  }
}
