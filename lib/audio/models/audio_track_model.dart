class AudioBookmark {
  final String id;
  final String label;
  final Duration position;

  const AudioBookmark({
    required this.id,
    required this.label,
    required this.position,
  });

  String get formattedPosition {
    final m = position.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = position.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }
}

class AudioTrack {
  final String id;
  final String title;
  final String folder;
  final Duration duration;
  final DateTime addedAt;
  final int playCount;
  final bool isFavorite;
  final bool isExtractedFromVideo;
  final Duration lastPosition;
  final List<AudioBookmark> bookmarks;

  const AudioTrack({
    required this.id,
    required this.title,
    required this.folder,
    required this.duration,
    required this.addedAt,
    this.playCount = 0,
    this.isFavorite = false,
    this.isExtractedFromVideo = false,
    this.lastPosition = Duration.zero,
    this.bookmarks = const [],
  });

  AudioTrack copyWith({
    String? title,
    bool? isFavorite,
    Duration? lastPosition,
    List<AudioBookmark>? bookmarks,
  }) {
    return AudioTrack(
      id: id,
      title: title ?? this.title,
      folder: folder,
      duration: duration,
      addedAt: addedAt,
      playCount: playCount,
      isFavorite: isFavorite ?? this.isFavorite,
      isExtractedFromVideo: isExtractedFromVideo,
      lastPosition: lastPosition ?? this.lastPosition,
      bookmarks: bookmarks ?? this.bookmarks,
    );
  }

  String get formattedDuration {
    final m = duration.inMinutes.toString().padLeft(2, '0');
    final s = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }
}
