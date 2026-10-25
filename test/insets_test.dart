import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Reproduction + fix verification for: on Android (edge-to-edge, targetSdk
/// 35+, 3-button navigation bar), the system navigation bar is drawn on top of
/// long lists and the last item cannot be tapped.
///
/// Root cause (verified against the vendored Flutter 3.44.3 source):
///  1. Scaffold strips the body's MediaQuery.padding.bottom whenever
///     bottomNavigationBar != null (scaffold.dart ~3035) — and this app always
///     passes MiniPlayer, which is a zero-height SizedBox.shrink() when
///     nothing is playing (lib/widgets/mini_player.dart).
///  2. _ScaffoldLayout lifts the body by max(minInsets.bottom,
///     bottomWidgetsHeight) (scaffold.dart ~1088), where minInsets.bottom is
///     overwritten with viewInsets.bottom (0 without a keyboard,
///     scaffold.dart ~3220) — so with a zero-height MiniPlayer the body
///     extends to the very bottom of the edge-to-edge window.
///  3. Result: the last list row sits underneath the system navigation bar,
///     whether or not the device reports padding.bottom correctly.
///  4. When the MiniPlayer is visible its height (120 + viewPadding.bottom)
///     lifts the body above the nav bar, but the nav bar then covers the
///     bottom strip of the MiniPlayer itself.
///
/// The harness mirrors the app's list screens exactly and models the system
/// navigation bar as an opaque overlay at the bottom of the window, which is
/// how Android draws it over an edge-to-edge app window.
void main() {
  const windowSize = Size(412, 892);
  const navBarHeight = 48.0;
  const itemCount = 30;
  const itemExtent = 60.0;
  const fixMargin = 8.0;

  final taps = <String>[];

  setUp(taps.clear);

  Future<void> pumpHarness(
    WidgetTester tester, {
    required double padding,
    required double viewPadding,
    required bool miniPlayerVisible,
    ScrollController? scrollController,
    EdgeInsetsGeometry? listPadding,
  }) async {
    tester.view.physicalSize = windowSize;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        home: Stack(
          fit: StackFit.expand,
          children: [
            Builder(
              builder: (context) {
                final mediaQuery = MediaQuery.of(context);
                return MediaQuery(
                  data: mediaQuery.copyWith(
                    padding: mediaQuery.padding.copyWith(bottom: padding),
                    viewPadding:
                        mediaQuery.viewPadding.copyWith(bottom: viewPadding),
                  ),
                  child: Scaffold(
                    appBar: AppBar(title: const Text('PathPlayer')),
                    body: ListView.builder(
                      controller: scrollController,
                      padding: listPadding,
                      itemCount: itemCount,
                      itemExtent: itemExtent,
                      itemBuilder: (context, index) => ListTile(
                        key: ValueKey('item-$index'),
                        title: Text('Item $index'),
                        onTap: () => taps.add('item $index'),
                      ),
                    ),
                    // Faithful to lib/widgets/mini_player.dart: always passed
                    // as bottomNavigationBar, zero-height when nothing is
                    // playing, and its height/padding come from
                    // viewPadding.bottom.
                    bottomNavigationBar: miniPlayerVisible
                        ? _MiniPlayerReplica(
                            height: 120 + viewPadding,
                            bottomPadding: 8 + viewPadding,
                          )
                        : const SizedBox.shrink(),
                  ),
                );
              },
            ),
            // The Android system navigation bar, drawn by the OS on top of the
            // edge-to-edge window and opaque to touches.
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: navBarHeight,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => taps.add('system nav bar'),
                child: const ColoredBox(color: Colors.black),
              ),
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> scrollToEnd(
    WidgetTester tester,
    ScrollController controller,
  ) async {
    // Simulates a user scrolling all the way to the end of the list: with
    // clamping physics the list rests exactly at maxScrollExtent.
    controller.jumpTo(controller.position.maxScrollExtent);
    await tester.pumpAndSettle();
  }

  Rect lastItemRect(WidgetTester tester) =>
      tester.getRect(find.text('Item ${itemCount - 1}'));

  final double navBarTop = windowSize.height - navBarHeight;

  testWidgets(
    'BUG A: padding.bottom misreported as 0 + nothing playing -> nav bar '
    'covers the last item and swallows its tap',
    (tester) async {
      final controller = ScrollController();
      await pumpHarness(
        tester,
        padding: 0,
        viewPadding: navBarHeight,
        miniPlayerVisible: false,
        scrollController: controller,
      );
      await scrollToEnd(tester, controller);

      expect(
        lastItemRect(tester).bottom,
        greaterThan(navBarTop),
        reason: 'the last list item extends underneath the system nav bar',
      );

      await tester.tap(find.text('Item ${itemCount - 1}'), warnIfMissed: false);
      expect(
        taps,
        ['system nav bar'],
        reason: 'the tap lands on the system nav bar instead of the list item',
      );
    },
  );

  testWidgets(
    'BUG B: even with CORRECTLY reported insets the bug reproduces, because '
    'the always-present zero-height MiniPlayer strips the body bottom padding '
    'and does not lift the body',
    (tester) async {
      final controller = ScrollController();
      await pumpHarness(
        tester,
        padding: navBarHeight,
        viewPadding: navBarHeight,
        miniPlayerVisible: false,
        scrollController: controller,
      );
      await scrollToEnd(tester, controller);

      expect(
        lastItemRect(tester).bottom,
        greaterThan(navBarTop),
        reason: 'the last list item still extends underneath the system nav bar',
      );

      await tester.tap(find.text('Item ${itemCount - 1}'), warnIfMissed: false);
      expect(
        taps,
        ['system nav bar'],
        reason: 'the tap lands on the system nav bar instead of the list item',
      );
    },
  );

  testWidgets(
    'CONTROL: with the MiniPlayer visible the list stays tappable even under '
    'the misreport (the nav bar covers the MiniPlayer instead)',
    (tester) async {
      final controller = ScrollController();
      await pumpHarness(
        tester,
        padding: 0,
        viewPadding: navBarHeight,
        miniPlayerVisible: true,
        scrollController: controller,
      );
      await scrollToEnd(tester, controller);

      expect(lastItemRect(tester).bottom, lessThanOrEqualTo(navBarTop));
      await tester.tap(find.text('Item ${itemCount - 1}'));
      expect(taps, ['item ${itemCount - 1}']);

      // Secondary symptom: the nav bar covers the bottom of the MiniPlayer.
      expect(
        tester.getRect(find.byKey(const ValueKey('mini-player'))).bottom,
        greaterThan(navBarTop),
      );
    },
  );

  testWidgets(
    'FIX A: explicit ListView bottom padding (viewPadding.bottom + margin) '
    'keeps the last item tappable under the misreport',
    (tester) async {
      final controller = ScrollController();
      await pumpHarness(
        tester,
        padding: 0,
        viewPadding: navBarHeight,
        miniPlayerVisible: false,
        scrollController: controller,
        listPadding: EdgeInsets.only(bottom: navBarHeight + fixMargin),
      );
      await scrollToEnd(tester, controller);

      expect(lastItemRect(tester).bottom, lessThanOrEqualTo(navBarTop));
      await tester.tap(find.text('Item ${itemCount - 1}'));
      expect(taps, ['item ${itemCount - 1}']);
    },
  );

  testWidgets(
    'FIX B: the same explicit padding also fixes the correctly-reported-insets '
    'case',
    (tester) async {
      final controller = ScrollController();
      await pumpHarness(
        tester,
        padding: navBarHeight,
        viewPadding: navBarHeight,
        miniPlayerVisible: false,
        scrollController: controller,
        listPadding: EdgeInsets.only(bottom: navBarHeight + fixMargin),
      );
      await scrollToEnd(tester, controller);

      expect(lastItemRect(tester).bottom, lessThanOrEqualTo(navBarTop));
      await tester.tap(find.text('Item ${itemCount - 1}'));
      expect(taps, ['item ${itemCount - 1}']);
    },
  );

  testWidgets(
    'FIX C: with the MiniPlayer visible and the fix applied, the list stays '
    'tappable (at the cost of extra bottom whitespace)',
    (tester) async {
      final controller = ScrollController();
      await pumpHarness(
        tester,
        padding: 0,
        viewPadding: navBarHeight,
        miniPlayerVisible: true,
        scrollController: controller,
        listPadding: EdgeInsets.only(bottom: navBarHeight + fixMargin),
      );
      await scrollToEnd(tester, controller);

      expect(lastItemRect(tester).bottom, lessThanOrEqualTo(navBarTop));
      await tester.tap(find.text('Item ${itemCount - 1}'));
      expect(taps, ['item ${itemCount - 1}']);
    },
  );
}

class _MiniPlayerReplica extends StatelessWidget {
  const _MiniPlayerReplica({required this.height, required this.bottomPadding});

  final double height;
  final double bottomPadding;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('mini-player'),
      height: height,
      padding: EdgeInsets.only(bottom: bottomPadding),
      color: const Color(0xFF123456),
      child: const SizedBox.expand(),
    );
  }
}
