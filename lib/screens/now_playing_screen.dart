import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/player_provider.dart';

/// Direction of a committed swipe on the now-playing artwork.
///
/// Returns 1 for "go to previous", -1 for "go to next" and 0 when the gesture
/// should spring back. A swipe only commits when it either travels past
/// [distanceThreshold] or carries more than [velocityThreshold] of velocity,
/// and only toward a direction that actually exists in the queue.
@visibleForTesting
int swipeCommitDirection({
  required double dx,
  required double velocity,
  required bool hasNext,
  required bool hasPrevious,
  double distanceThreshold = 80,
  double velocityThreshold = 250,
}) {
  final wantsPrevious = dx > 0 || (dx == 0 && velocity > 0);
  final wantsNext = dx < 0 || (dx == 0 && velocity < 0);
  final traveled = dx.abs() > distanceThreshold;

  if (wantsPrevious &&
      hasPrevious &&
      (traveled || velocity > velocityThreshold)) {
    return 1;
  }
  if (wantsNext && hasNext && (traveled || velocity < -velocityThreshold)) {
    return -1;
  }
  return 0;
}

/// Full-screen "now playing" view.
///
/// Swiping the artwork or the track details left/right skips to the
/// next/previous track, with the same actions also available as visible
/// buttons.
class NowPlayingScreen extends ConsumerStatefulWidget {
  const NowPlayingScreen({super.key});

  @override
  ConsumerState<NowPlayingScreen> createState() => _NowPlayingScreenState();
}

class _NowPlayingScreenState extends ConsumerState<NowPlayingScreen>
    with SingleTickerProviderStateMixin {
  static const double _artworkHeight = 200;
  static const double _artworkIconSize = 140;
  static const double _commitTravel = 80;
  static const Duration _settleDuration = Duration(milliseconds: 220);

  late final AnimationController _controller;
  late final StateController<bool> _visibility;
  Animation<double> _offsetAnimation = const AlwaysStoppedAnimation<double>(0);
  double _dragOffset = 0;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this)
      ..addListener(() => setState(() => _dragOffset = _offsetAnimation.value));
    _visibility = ref.read(nowPlayingVisibleProvider.notifier);
    _visibility.state = true;
  }

  @override
  void dispose() {
    _visibility.state = false;
    _controller.dispose();
    super.dispose();
  }

  String _formatDuration(Duration duration) {
    final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    final player = ref.watch(playerNotifierProvider);
    final media = player.mediaItem;
    final positionLabel = player.queuePositionLabel;

    return Scaffold(
      appBar: AppBar(title: const Text('Now Playing')),
      body: media == null
          ? const Center(child: Text('Nothing playing'))
          : Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildSwipeArea(
                    player: player,
                    title: media.title,
                    artist: media.artist,
                    album: media.album,
                    positionLabel: positionLabel,
                  ),
                  const SizedBox(height: 24),
                  Slider(
                    value: player.position.inMilliseconds
                        .clamp(0, player.duration.inMilliseconds)
                        .toDouble(),
                    max: player.duration.inMilliseconds.toDouble().clamp(
                          1,
                          double.maxFinite,
                        ),
                    onChanged: (value) {
                      ref
                          .read(playerNotifierProvider.notifier)
                          .seek(Duration(milliseconds: value.toInt()));
                    },
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(_formatDuration(player.position)),
                        Text(_formatDuration(player.duration)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      IconButton(
                        iconSize: 40,
                        icon: const Icon(Icons.skip_previous),
                        onPressed: player.hasPrevious
                            ? () => player.skipToPrevious()
                            : null,
                      ),
                      IconButton(
                        iconSize: 64,
                        icon: Icon(
                          player.isPlaying
                              ? Icons.pause_circle_filled
                              : Icons.play_circle_filled,
                        ),
                        onPressed: player.togglePlayPause,
                      ),
                      IconButton(
                        iconSize: 40,
                        icon: const Icon(Icons.skip_next),
                        onPressed:
                            player.hasNext ? () => player.skipToNext() : null,
                      ),
                    ],
                  ),
                ],
              ),
            ),
    );
  }

  /// The swipeable region: the artwork plus the track details below it, so a
  /// drag that starts on the title/artist/album works too. The seek bar is
  /// deliberately outside this region, because it is also a horizontal drag
  /// and the two gestures would otherwise fight each other.
  Widget _buildSwipeArea({
    required PlayerNotifier player,
    required String title,
    required String? artist,
    required String? album,
    required String? positionLabel,
  }) {
    final canGoPrevious = player.hasPrevious;
    final canGoNext = player.hasNext;
    final maxOvershoot = MediaQuery.sizeOf(context).width * 0.35;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onHorizontalDragStart: (_) => _controller.stop(),
      onHorizontalDragUpdate: (details) {
        final next = _applyResistance(
          _dragOffset + details.delta.dx,
          canGoNext: canGoNext,
          canGoPrevious: canGoPrevious,
          maxOvershoot: maxOvershoot,
        );
        setState(() => _dragOffset = next);
      },
      onHorizontalDragEnd: (details) => _handleDragEnd(
        details,
        canGoNext: canGoNext,
        canGoPrevious: canGoPrevious,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildArtwork(player),
          // The details slide with the artwork so the drag stays connected even
          // when it starts on the text.
          Transform.translate(
            offset: Offset(_dragOffset, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (positionLabel != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      positionLabel,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                const SizedBox(height: 16),
                Text(
                  title,
                  style: Theme.of(context).textTheme.headlineSmall,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                if (artist != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      artist,
                      style: Theme.of(context).textTheme.titleMedium,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                if (album != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      album,
                      style: Theme.of(context).textTheme.bodyMedium,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// The artwork block, with the neighbouring track peeking in and the
  /// always-visible chevrons as the hint.
  Widget _buildArtwork(PlayerNotifier player) {
    final canGoPrevious = player.hasPrevious;
    final canGoNext = player.hasNext;

    return SizedBox(
      height: _artworkHeight,
      child: Stack(
        alignment: Alignment.center,
        children: [
          _buildNeighbourPeek(player),
          Transform.translate(
            offset: Offset(_dragOffset, 0),
            child: Icon(
              Icons.album,
              size: _artworkIconSize,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
          Positioned(
            left: 0,
            child: _chevron(Icons.chevron_left, enabled: canGoPrevious),
          ),
          Positioned(
            right: 0,
            child: _chevron(Icons.chevron_right, enabled: canGoNext),
          ),
        ],
      ),
    );
  }

  Widget _chevron(IconData icon, {required bool enabled}) {
    final color = Theme.of(context).colorScheme.onSurface;
    return Icon(
      icon,
      size: 36,
      color: color.withValues(alpha: enabled ? 0.7 : 0.2),
    );
  }

  /// Resists the drag when there is nothing in that direction, so the artwork
  /// rubber-bands instead of sliding away.
  ///
  /// Uses an iOS-style curve: the content follows the finger at first and then
  /// asymptotically approaches [maxOvershoot], so it moves generously but can
  /// never fly off screen.
  double _applyResistance(
    double dx, {
    required bool canGoNext,
    required bool canGoPrevious,
    required double maxOvershoot,
  }) {
    final atStart = dx > 0 && !canGoPrevious;
    final atEnd = dx < 0 && !canGoNext;
    if (!atStart && !atEnd) return dx;

    final magnitude = dx.abs();
    final resisted = maxOvershoot * (1 - 1 / (magnitude / maxOvershoot + 1));
    return dx.isNegative ? -resisted : resisted;
  }

  /// Shows the track that the current drag would reveal, sliding in from the
  /// matching edge.
  Widget _buildNeighbourPeek(PlayerNotifier player) {
    final draggingRight = _dragOffset > 0;
    final neighbour = draggingRight ? player.previousItem : player.nextItem;
    final progress = (_dragOffset.abs() / _commitTravel).clamp(0.0, 1.0);
    if (neighbour == null || progress == 0) return const SizedBox.shrink();

    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.only(
        left: draggingRight ? 0 : 96,
        right: draggingRight ? 96 : 0,
      ),
      child: Opacity(
        opacity: progress * 0.9,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment:
              draggingRight ? CrossAxisAlignment.start : CrossAxisAlignment.end,
          children: [
            const Icon(Icons.music_note, size: 32),
            const SizedBox(height: 4),
            Text(
              neighbour.displayName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: draggingRight ? TextAlign.start : TextAlign.end,
              style: theme.textTheme.bodyMedium,
            ),
            if (neighbour.artist != null)
              Text(
                neighbour.artist!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall,
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _handleDragEnd(
    DragEndDetails details, {
    required bool canGoNext,
    required bool canGoPrevious,
  }) async {
    final direction = swipeCommitDirection(
      dx: _dragOffset,
      velocity: details.primaryVelocity ?? 0,
      hasNext: canGoNext,
      hasPrevious: canGoPrevious,
    );

    if (direction == 0) {
      await _animateOffsetTo(0, curve: Curves.easeOutCubic);
      return;
    }

    final width = MediaQuery.sizeOf(context).width;
    await HapticFeedback.mediumImpact();
    await _animateOffsetTo(direction * width, curve: Curves.easeIn);

    if (!mounted) return;
    // The neighbour is now loaded; snap the artwork back and switch tracks.
    setState(() => _dragOffset = 0);
    final player = ref.read(playerNotifierProvider.notifier);
    if (direction > 0) {
      await player.skipToPrevious();
    } else {
      await player.skipToNext();
    }
  }

  Future<void> _animateOffsetTo(double target, {required Curve curve}) {
    _offsetAnimation = Tween<double>(begin: _dragOffset, end: target).animate(
      CurvedAnimation(parent: _controller, curve: curve),
    );
    _controller.duration = _settleDuration;
    return _controller.forward(from: 0);
  }
}
