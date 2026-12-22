import 'package:meta/meta.dart';

/// Whether a recently played entry refers to a single song or a directory.
enum RecentPlayKind { song, directory }

/// A single entry in the "recently played" shortcut list.
///
/// Only the data needed to replay the entry is stored: the Jellyfin id, the
/// label shown to the user (captured at play time, because a [JellyfinItem]'s
/// `displayName` is derived from its filesystem path and history rows have no
/// path), an optional artist for songs, and the play timestamp.
@immutable
class RecentPlay {
  const RecentPlay({
    required this.id,
    required this.name,
    required this.kind,
    required this.playedAt,
    this.artist,
  });

  final String id;
  final String name;
  final String? artist;
  final RecentPlayKind kind;
  final DateTime playedAt;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        if (artist != null) 'artist': artist,
        'kind': kind.name,
        'playedAt': playedAt.millisecondsSinceEpoch,
      };

  factory RecentPlay.fromJson(Map<String, dynamic> json) {
    return RecentPlay(
      id: json['id'] as String,
      name: (json['name'] as String?) ?? '',
      artist: json['artist'] as String?,
      kind: RecentPlayKind.values.firstWhere(
        (kind) => kind.name == json['kind'],
        orElse: () => RecentPlayKind.song,
      ),
      playedAt: DateTime.fromMillisecondsSinceEpoch(json['playedAt'] as int),
    );
  }

  /// Whether [other] refers to the same playable item (same id and kind).
  bool isSameEntry(RecentPlay other) => id == other.id && kind == other.kind;

  @override
  String toString() => 'RecentPlay(id: $id, name: $name, kind: ${kind.name})';
}
