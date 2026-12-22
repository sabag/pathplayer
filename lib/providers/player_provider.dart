import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../audio/audio_handler.dart';
import '../models/jellyfin_item.dart';
import '../models/recent_play.dart';
import '../services/jellyfin_api.dart';
import 'auth_controller.dart';
import 'recent_plays_provider.dart';

/// Increments whenever the UI should bring the Now Playing page to the front.
/// Bumped when the user starts playback of a track or a directory.
final nowPlayingRequestsProvider = StateProvider<int>((ref) => 0);

/// Whether the Now Playing page is currently on screen, so an automatic
/// request never pushes it a second time.
final nowPlayingVisibleProvider = StateProvider<bool>((ref) => false);

/// Formats the "n of m" position label for [index] in a queue of [length]
/// items, or null when the position is unknown.
String? queuePositionLabelFor(int index, int length) {
  if (index < 0 || length <= 0 || index >= length) return null;
  return '${index + 1} of $length';
}

final playerNotifierProvider = ChangeNotifierProvider<PlayerNotifier>(
  (ref) => PlayerNotifier(
    ref.watch(audioHandlerProvider),
    ref.watch(apiClientProvider),
    ref.watch(recentPlaysProvider.notifier),
    ref.watch(nowPlayingRequestsProvider.notifier),
  ),
);

/// UI-facing player state backed by the global [AudioPlayerHandler].
class PlayerNotifier extends ChangeNotifier {
  PlayerNotifier(this._handler, this._api, this._history, this._openRequests) {
    _handler.queueRevision.addListener(notifyListeners);
    _handler.player.playingStream.listen((_) => notifyListeners());
    _handler.player.positionStream.listen((_) => notifyListeners());
    _handler.player.durationStream.listen((duration) {
      _duration = duration ?? Duration.zero;
      notifyListeners();
    });
    _handler.mediaItem.listen((item) {
      _mediaItem = item;
      notifyListeners();
    });
  }

  final AudioPlayerHandler _handler;
  final JellyfinApiClient _api;
  final RecentPlaysController _history;
  final StateController<int> _openRequests;

  MediaItem? _mediaItem;
  Duration _duration = Duration.zero;

  MediaItem? get mediaItem => _mediaItem;

  bool get hasMedia => _mediaItem != null;

  bool get isPlaying => _handler.player.playing;

  Duration get position => _handler.player.position;

  Duration get duration => _duration;

  int get queueIndex => _handler.queueIndex;

  int get queueLength => _handler.queueItems.length;

  bool get hasPrevious => _handler.queueIndex > 0;

  bool get hasNext =>
      _handler.queueIndex >= 0 &&
      _handler.queueIndex < _handler.queueItems.length - 1;

  JellyfinItem? get previousItem => _itemAt(_handler.queueIndex - 1);

  JellyfinItem? get nextItem => _itemAt(_handler.queueIndex + 1);

  /// A short "3 of 12" label for the now-playing page, or null when unknown.
  String? get queuePositionLabel =>
      queuePositionLabelFor(_handler.queueIndex, _handler.queueItems.length);

  JellyfinItem? _itemAt(int index) {
    final items = _handler.queueItems;
    return index >= 0 && index < items.length ? items[index] : null;
  }

  /// Plays a single track and records it in the recently-played list.
  Future<void> playItem(JellyfinItem item) async {
    await _handler.playItem(item);
    _openRequests.state++;
    await _history.record(_songEntry(item));
  }

  /// Plays [items] starting from [startIndex] and records the chosen track in
  /// the recently-played list.
  Future<void> playItemsFrom(List<JellyfinItem> items, int startIndex) async {
    await _handler.playItemsFrom(items, startIndex);
    _openRequests.state++;
    if (startIndex >= 0 && startIndex < items.length) {
      await _history.record(_songEntry(items[startIndex]));
    }
  }

  /// Loads every audio track under the directory [id] and starts shuffled
  /// playback, recording the directory in the recently-played list.
  ///
  /// Returns `false` when the folder contains no audio (nothing is played or
  /// recorded). Throws when the tracks could not be loaded, so the caller can
  /// surface a user-friendly error.
  Future<bool> shuffleDirectory(String id, String name) async {
    final audio = await _api.getRecursiveAudio(id);
    if (audio.isEmpty) return false;

    await _handler.playItems(audio, shuffle: true);
    _openRequests.state++;
    await _history.record(
      RecentPlay(
        id: id,
        name: name,
        kind: RecentPlayKind.directory,
        playedAt: DateTime.now(),
      ),
    );
    return true;
  }

  RecentPlay _songEntry(JellyfinItem item) => RecentPlay(
        id: item.id,
        name: item.displayName,
        artist: item.artist,
        kind: RecentPlayKind.song,
        playedAt: DateTime.now(),
      );

  Future<void> togglePlayPause() async {
    if (_handler.player.playing) {
      await _handler.pause();
    } else {
      await _handler.play();
    }
  }

  Future<void> seek(Duration position) => _handler.seek(position);

  Future<void> skipToNext() => _handler.skipToNext();

  Future<void> skipToPrevious() => _handler.skipToPrevious();
}
