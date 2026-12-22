import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/recent_play.dart';
import '../services/recent_plays_store.dart';

final recentPlaysStoreProvider = Provider<RecentPlaysStore>(
  (ref) => const RecentPlaysStore(),
);

/// The up-to-[RecentPlaysStore.maxEntries] most recently played songs and
/// directories, newest first.
final recentPlaysProvider =
    StateNotifierProvider<RecentPlaysController, List<RecentPlay>>(
  (ref) => RecentPlaysController(ref.watch(recentPlaysStoreProvider)),
);

/// Owns the in-memory "recently played" list and keeps it in sync with the
/// persistent store.
class RecentPlaysController extends StateNotifier<List<RecentPlay>> {
  RecentPlaysController(this._store) : super(const []) {
    _ready = _load();
  }

  final RecentPlaysStore _store;

  /// Completes once the persisted entries have been loaded. [record] awaits
  /// this so an early play cannot be overwritten by the initial load.
  late final Future<void> _ready;

  Future<void> _load() async {
    final entries = await _store.load();
    if (!mounted) return;
    state = _sortAndTrim(entries);
  }

  /// Records that [entry] was just played.
  ///
  /// The entry is deduplicated (by id and kind) so replaying an item moves it
  /// back to the top instead of adding a duplicate, and the list is trimmed to
  /// [RecentPlaysStore.maxEntries] newest-first.
  Future<void> record(RecentPlay entry) async {
    await _ready;
    if (!mounted) return;

    final updated = <RecentPlay>[
      entry,
      ...state.where((existing) => !existing.isSameEntry(entry)),
    ];
    final trimmed = updated.take(RecentPlaysStore.maxEntries).toList();

    state = trimmed;
    await _store.save(trimmed);
  }

  List<RecentPlay> _sortAndTrim(List<RecentPlay> entries) {
    final sorted = List<RecentPlay>.from(entries)
      ..sort((a, b) => b.playedAt.compareTo(a.playedAt));
    return sorted.take(RecentPlaysStore.maxEntries).toList();
  }
}
