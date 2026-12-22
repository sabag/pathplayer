import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/auth_controller.dart';
import '../providers/player_provider.dart';
import '../providers/recent_plays_provider.dart';
import '../providers/root_indexes_provider.dart';
import '../utils/error_message.dart';
import '../widgets/folder_tile.dart';
import '../widgets/mini_player.dart';
import '../widgets/track_tile.dart';
import 'directory_screen.dart';
import 'history_screen.dart';
import 'search_screen.dart';

class BrowseScreen extends ConsumerWidget {
  const BrowseScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final itemsAsync = ref.watch(rootItemsProvider);
    final hasHistory = ref.watch(recentPlaysProvider).isNotEmpty;
    // Screen-level context: viewPadding.bottom here is the unstripped window
    // value. Scaffold strips the body's bottom padding/viewPadding (a
    // bottomNavigationBar is always present), so the list needs explicit
    // bottom padding to keep the last item above the system navigation bar.
    final bottomPadding = MediaQuery.viewPaddingOf(context).bottom + 8;

    return Scaffold(
      appBar: AppBar(
        title: const Text('PathPlayer'),
        actions: [
          IconButton(
            icon: const Icon(Icons.search),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const SearchScreen(),
                ),
              );
            },
          ),
          PopupMenuButton<String>(
            onSelected: (value) async {
              if (value == 'logout') {
                await ref.read(authControllerProvider.notifier).logout();
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem<String>(
                value: 'logout',
                child: Row(
                  children: [
                    Icon(Icons.logout),
                    SizedBox(width: 12),
                    Text('Logout'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: itemsAsync.when(
        data: (items) {
          final offset = hasHistory ? 1 : 0;
          return ListView.builder(
            padding: EdgeInsets.only(bottom: bottomPadding),
            itemCount: items.length + offset,
            itemBuilder: (context, index) {
              if (hasHistory && index == 0) {
                return ListTile(
                  leading: const Icon(Icons.history),
                  title: const Text('היסטוריית השמעה'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const HistoryScreen(),
                      ),
                    );
                  },
                );
              }

              final item = items[index - offset];
              if (item.isAudio) {
                return TrackTile(
                  item: item,
                  onTap: () {
                    ref.read(playerNotifierProvider.notifier).playItem(item);
                  },
                );
              }
              return FolderTile(
                title: item.displayName,
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => DirectoryScreen(
                        id: item.id,
                        name: item.displayName,
                      ),
                    ),
                  );
                },
              );
            },
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('Failed to load library: ${apiErrorMessage(error)}'),
          ),
        ),
      ),
      bottomNavigationBar: const MiniPlayer(),
    );
  }
}
