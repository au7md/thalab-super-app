enum MediaType { image, video }

class MediaItem {
  final String id;
  final String name;
  final String path;
  final String? thumbnailPath;
  final MediaType type;
  final DateTime createdAt;
  final Duration? duration;
  final int sizeBytes;
  final bool isFavorite;
  final bool isPrivate;
  final bool isScreenshot;
  final String? duplicateGroupId;

  const MediaItem({
    required this.id,
    required this.name,
    required this.path,
    this.thumbnailPath,
    required this.type,
    required this.createdAt,
    this.duration,
    required this.sizeBytes,
    this.isFavorite = false,
    this.isPrivate = false,
    this.isScreenshot = false,
    this.duplicateGroupId,
  });

  MediaItem copyWith({
    bool? isFavorite,
    bool? isPrivate,
    String? thumbnailPath,
  }) {
    return MediaItem(
      id: id,
      name: name,
      path: path,
      thumbnailPath: thumbnailPath ?? this.thumbnailPath,
      type: type,
      createdAt: createdAt,
      duration: duration,
      sizeBytes: sizeBytes,
      isFavorite: isFavorite ?? this.isFavorite,
      isPrivate: isPrivate ?? this.isPrivate,
      isScreenshot: isScreenshot,
      duplicateGroupId: duplicateGroupId,
    );
  }

  String get formattedDuration {
    if (duration == null) return '';
    final minutes = duration!.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = duration!.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  String get formattedSize {
    final mb = sizeBytes / (1024 * 1024);
    return '${mb.toStringAsFixed(1)} MB';
  }
}
