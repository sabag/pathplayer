import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:pathplayer/models/recent_play.dart';
import 'package:pathplayer/providers/recent_plays_provider.dart';
import 'package:pathplayer/services/recent_plays_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  RecentPlay song(String id, int millis) => RecentPlay(
        id: id,
        name: id,
        kind: RecentPlayKind.song,
        playedAt: DateTime.fromMillisecondsSinceEpoch(millis),
      );

  group('RecentPlay', () {
    test('round-trips through JSON', () {
      final entry = RecentPlay(
        id: 'dir-1',
        name: 'Album',
        kind: RecentPlayKind.directory,
        playedAt: DateTime.fromMillisecondsSinceEpoch(1700000000000),
      );

      final restored = RecentPlay.fromJson(entry.toJson());

      expect(restored.id, 'dir-1');
      expect(restored.name, 'Album');
      expect(restored.kind, RecentPlayKind.directory);
      expect(restored.playedAt.millisecondsSinceEpoch, 1700000000000);
    });

    test('isSameEntry matches on id and kind', () {
      final a = song('x', 1);
      final sameIdDifferentKind = RecentPlay(
        id: 'x',
        name: 'other',
        kind: RecentPlayKind.directory,
        playedAt: DateTime.fromMillisecondsSinceEpoch(2),
      );

      expect(a.isSameEntry(song('x', 9)), isTrue);
      expect(a.isSameEntry(sameIdDifferentKind), isFalse);
    });
  });

  group('RecentPlaysStore', () {
    test('saves and loads entries', () async {
      const store = RecentPlaysStore();
      await store.save([song('a', 1000)]);

      final loaded = await store.load();

      expect(loaded, hasLength(1));
      expect(loaded.first.id, 'a');
      expect(loaded.first.kind, RecentPlayKind.song);
    });

    test('returns an empty list for corrupt data', () async {
      SharedPreferences.setMockInitialValues({'recent_plays_v1': 'not json'});
      const store = RecentPlaysStore();

      expect(await store.load(), isEmpty);
    });
  });

  group('RecentPlaysController', () {
    test('keeps the newest entry first', () async {
      final controller = RecentPlaysController(const RecentPlaysStore());
      await controller.record(song('a', 1000));
      await controller.record(song('b', 2000));

      expect(controller.state.map((e) => e.id), ['b', 'a']);
    });

    test('deduplicates by id and kind and moves the entry to the top', () async {
      final controller = RecentPlaysController(const RecentPlaysStore());
      await controller.record(song('a', 1000));
      await controller.record(song('b', 2000));
      await controller.record(song('a', 3000));

      expect(controller.state.map((e) => e.id), ['a', 'b']);
      expect(controller.state, hasLength(2));
    });

    test('caps the list at maxEntries', () async {
      final controller = RecentPlaysController(const RecentPlaysStore());
      for (var i = 0; i < 20; i++) {
        await controller.record(song('s$i', 1000 + i));
      }

      expect(controller.state, hasLength(RecentPlaysStore.maxEntries));
      expect(controller.state.first.id, 's19');
      expect(controller.state.last.id, 's5');
    });

    test('persists entries so a fresh controller reloads them', () async {
      final first = RecentPlaysController(const RecentPlaysStore());
      await first.record(song('a', 1000));
      await first.record(song('b', 2000));

      final second = RecentPlaysController(const RecentPlaysStore());
      await pumpEventQueue();

      expect(second.state.map((e) => e.id), ['b', 'a']);
    });

    test('loads persisted entries newest first', () async {
      SharedPreferences.setMockInitialValues({
        'recent_plays_v1': jsonEncode([
          {'id': 'old', 'name': 'old', 'kind': 'song', 'playedAt': 1000},
          {'id': 'new', 'name': 'new', 'kind': 'directory', 'playedAt': 2000},
        ]),
      });

      final controller = RecentPlaysController(const RecentPlaysStore());
      await pumpEventQueue();

      expect(controller.state.map((e) => e.id), ['new', 'old']);
    });
  });
}
