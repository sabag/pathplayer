import 'package:flutter_test/flutter_test.dart';
import 'package:pathplayer/providers/player_provider.dart';
import 'package:pathplayer/screens/now_playing_screen.dart';

void main() {
  group('swipeCommitDirection', () {
    test('does not commit without enough distance or velocity', () {
      expect(
        swipeCommitDirection(
          dx: 10,
          velocity: 0,
          hasNext: true,
          hasPrevious: true,
        ),
        0,
      );
    });

    test('commits to next on a long left drag', () {
      expect(
        swipeCommitDirection(
          dx: -120,
          velocity: 0,
          hasNext: true,
          hasPrevious: true,
        ),
        -1,
      );
    });

    test('commits to previous on a long right drag', () {
      expect(
        swipeCommitDirection(
          dx: 120,
          velocity: 0,
          hasNext: true,
          hasPrevious: true,
        ),
        1,
      );
    });

    test('commits on velocity alone', () {
      expect(
        swipeCommitDirection(
          dx: -5,
          velocity: -400,
          hasNext: true,
          hasPrevious: true,
        ),
        -1,
      );
      expect(
        swipeCommitDirection(
          dx: 5,
          velocity: 400,
          hasNext: true,
          hasPrevious: true,
        ),
        1,
      );
    });

    test('never commits toward an unavailable direction', () {
      expect(
        swipeCommitDirection(
          dx: -120,
          velocity: -400,
          hasNext: false,
          hasPrevious: true,
        ),
        0,
      );
      expect(
        swipeCommitDirection(
          dx: 120,
          velocity: 400,
          hasNext: true,
          hasPrevious: false,
        ),
        0,
      );
    });

    test('a single-track queue never commits in either direction', () {
      expect(
        swipeCommitDirection(
          dx: -160,
          velocity: -500,
          hasNext: false,
          hasPrevious: false,
        ),
        0,
      );
      expect(
        swipeCommitDirection(
          dx: 160,
          velocity: 500,
          hasNext: false,
          hasPrevious: false,
        ),
        0,
      );
    });
  });

  group('queuePositionLabelFor', () {
    test('formats a 1-based position', () {
      expect(queuePositionLabelFor(0, 12), '1 of 12');
      expect(queuePositionLabelFor(2, 12), '3 of 12');
      expect(queuePositionLabelFor(11, 12), '12 of 12');
    });

    test('is null when there is no known queue position', () {
      expect(queuePositionLabelFor(-1, 0), isNull);
      expect(queuePositionLabelFor(0, 0), isNull);
      expect(queuePositionLabelFor(5, 3), isNull);
    });
  });
}
