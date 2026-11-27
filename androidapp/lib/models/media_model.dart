class MediaModel {
  final String title;
  final String artist;
  final String album;
  final String source;
  final bool isPlaying;
  final Duration position;
  final Duration duration;

  const MediaModel({
    this.title = 'No Media Active',
    this.artist = 'Windows Host',
    this.album = '',
    this.source = 'Windows Media',
    this.isPlaying = false,
    this.position = Duration.zero,
    this.duration = const Duration(minutes: 3, seconds: 30),
  });

  MediaModel copyWith({
    String? title,
    String? artist,
    String? album,
    String? source,
    bool? isPlaying,
    Duration? position,
    Duration? duration,
  }) {
    return MediaModel(
      title: title ?? this.title,
      artist: artist ?? this.artist,
      album: album ?? this.album,
      source: source ?? this.source,
      isPlaying: isPlaying ?? this.isPlaying,
      position: position ?? this.position,
      duration: duration ?? this.duration,
    );
  }

  static const empty = MediaModel();
}
