import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/jellyfin_item.dart';
import '../models/recent_play.dart';
import '../providers/player_provider.dart';
import '../providers/recent_plays_provider.dart';
import '../utils/error_message.dart';
import '../widgets/folder_tile.dart';
import '../widgets/mini_player.dart';
import '../widgets/track_tile.dart';

/// Shortcut list of the most recently played songs and directories, newest
/// first. Tapping a song plays it again; tapping a directory re-shuffles it.
class HistoryScreen extends ConsumerWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entries = ref.watch(recentPlaysProvider);
    // Screen-level context: viewPadding.bottom here is the unstripped window
    // value. Scaffold strips the body's bottom padding (the MiniPlayer is
    // always present as bottomNavigationBar), so the list needs explicit
    // bottom padding to keep the last item above the system navigation bar.
    final bottomPadding = MediaQuery.viewPaddingOf(context).bottom + 8;

    return Scaffold(
      appBar: AppBar(title: const Text('היסטוריית השמעה')),
      body: entries.isEmpty
          ? const Center(child: Text('עדיין לא הושמעה מוזיקה'))
          : ListView.builder(
              padding: EdgeInsets.only(bottom: bottomPadding),
              itemCount: entries.length,
              itemBuilder: (context, index) {
                final entry = entries[index];
                if (entry.kind == RecentPlayKind.directory) {
                  return FolderTile(
                    title: entry.name,
                    trailing: const Icon(Icons.shuffle),
                    onTap: () => _shuffleDirectory(context, ref, entry),
                  );
                }
                final item = _toItem(entry);
                return TrackTile(
                  item: item,
                  onTap: () =>
                      ref.read(playerNotifierProvider.notifier).playItem(item),
                );
              },
            ),
      bottomNavigationBar: const MiniPlayer(),
    );
  }

  /// Rebuilds a minimal playable item from a stored song entry. The history row
  /// has no filesystem path, so the stored label is used as the name.
  static JellyfinItem _toItem(RecentPlay entry) => JellyfinItem(
        id: entry.id,
        name: entry.name,
        type: 'Audio',
        artist: entry.artist,
      );

  Future<void> _shuffleDirectory(
    BuildContext context,
    WidgetRef ref,
    RecentPlay entry,
  ) async {
    try {
      final started = await ref
          .read(playerNotifierProvider.notifier)
          .shuffleDirectory(entry.id, entry.name);

      if (!context.mounted) return;
      if (!started) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('לא נמצאו קבצי אודיו בתיקייה זו.')),
        );
      }
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('לא ניתן לטעון שירים: ${apiErrorMessage(e)}')),
      );
    }
  }
}
