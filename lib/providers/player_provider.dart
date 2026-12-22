import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../audio/audio_handler.dart';
import '../models/jellyfin_item.dart';
import '../models/recent_play.dart';
import '../services/jellyfin_api.dart';
import 'auth_controller.dart';
import 'recent_plays_provider.dart';

final playerNotifierProvider = ChangeNotifierProvider<PlayerNotifier>(
  (ref) => PlayerNotifier(
    ref.watch(audioHandlerProvider),
    ref.watch(apiClientProvider),
    ref.watch(recentPlaysProvider.notifier),
  ),
);

/// UI-facing player state backed by the global [AudioPlayerHandler].
class PlayerNotifier extends ChangeNotifier {
  PlayerNotifier(this._handler, this._api, this._history) {
    _handler.player.currentIndexStream.listen((_) => notifyListeners());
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

  MediaItem? _mediaItem;
  Duration _duration = Duration.zero;

  MediaItem? get mediaItem => _mediaItem;

  bool get hasMedia => _mediaItem != null;

  bool get isPlaying => _handler.player.playing;

  Duration get position => _handler.player.position;

  Duration get duration => _duration;

  /// Plays a single track and records it in the recently-played list.
  Future<void> playItem(JellyfinItem item) async {
    await _handler.playItem(item);
    await _history.record(_songEntry(item));
  }

  /// Plays [items] starting from [startIndex] and records the chosen track in
  /// the recently-played list.
  Future<void> playItemsFrom(List<JellyfinItem> items, int startIndex) async {
    await _handler.playItemsFrom(items, startIndex);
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
