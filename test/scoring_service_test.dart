import 'package:flutter_test/flutter_test.dart';
import 'package:schaetzfrage_app/models/app_user.dart';
import 'package:schaetzfrage_app/models/daily_question.dart';
import 'package:schaetzfrage_app/models/question_answer.dart';
import 'package:schaetzfrage_app/services/scoring_service.dart';

void main() {
  DailyQuestion makeEstimationQuestion() => DailyQuestion(
        id: '2026-12-31',
        dateKey: '2026-12-31',
        questionText: 'Wie hoch ist der Eiffelturm?',
        type: QuestionType.estimation,
        options: const [],
        unit: 'm',
        createdAt: DateTime(2026, 12, 31, 9),
        createdBy: 'admin',
        isResolved: false,
        pointsAwarded: const {},
      );

  DailyQuestion makeMcQuestion(List<String> options) => DailyQuestion(
        id: '2026-12-31',
        dateKey: '2026-12-31',
        questionText: 'Welche Hauptstadt liegt am nördlichsten?',
        type: QuestionType.multipleChoice,
        options: options,
        createdAt: DateTime(2026, 12, 31, 9),
        createdBy: 'admin',
        isResolved: false,
        pointsAwarded: const {},
      );

  group('ScoringService - Estimation (Podium-Kurve + Boni)', () {
    test('produces dynamic podium curve for N=8 (10, 8, 7, 5, 4, 3, 2, 1)', () {
      final curve8 = List.generate(
        8,
        (r) => ScoringService.estimationBasePointsForRank(r, 8),
      );
      expect(curve8, [10, 8, 7, 5, 4, 3, 2, 1]);

      final curve4 = List.generate(
        4,
        (r) => ScoringService.estimationBasePointsForRank(r, 4),
      );
      expect(curve4, [10, 6, 3, 1]);
    });

    test('awards podium curve + close bonus (+3 within ±10%)', () {
      final q = makeEstimationQuestion();
      // Target = 1000: ±10% is [900, 1100]
      final answers = [
        QuestionAnswer(uid: 'u1', displayName: 'A', submittedAt: DateTime.now(), numericAnswer: 980),  // 1st (10) + close (3) = 13
        QuestionAnswer(uid: 'u2', displayName: 'B', submittedAt: DateTime.now(), numericAnswer: 1100), // 2nd (6)  + close (3) = 9
        QuestionAnswer(uid: 'u3', displayName: 'C', submittedAt: DateTime.now(), numericAnswer: 800),  // 3rd (3)  + 0         = 3
        QuestionAnswer(uid: 'u4', displayName: 'D', submittedAt: DateTime.now(), numericAnswer: 1500), // 4th (1)  + 0         = 1
      ];

      final points = ScoringService.calculatePoints(
        question: q,
        answers: answers,
        correctNumber: 1000,
      );

      expect(points, {'u1': 13, 'u2': 9, 'u3': 3, 'u4': 1});
    });

    test('awards +10 exact match bonus (not stacked with +3 close bonus)', () {
      final q = makeEstimationQuestion();
      final answers = [
        QuestionAnswer(uid: 'u1', displayName: 'A', submittedAt: DateTime.now(), numericAnswer: 330), // 1st (10) + exact (10) = 20
        QuestionAnswer(uid: 'u2', displayName: 'B', submittedAt: DateTime.now(), numericAnswer: 340), // 2nd (1)  + close (3)  = 4
      ];

      final points = ScoringService.calculatePoints(
        question: q,
        answers: answers,
        correctNumber: 330,
      );

      expect(points, {'u1': 20, 'u2': 4});
    });

    test('handles ties with standard competition ranking', () {
      final q = makeEstimationQuestion();
      // Target = 1000, all outside ±10% so pure base points for N=4: [10, 6, 3, 1]
      final answers = [
        QuestionAnswer(uid: 'u1', displayName: 'A', submittedAt: DateTime.now(), numericAnswer: 800),  // diff 200 -> 1st (10)
        QuestionAnswer(uid: 'u2', displayName: 'B', submittedAt: DateTime.now(), numericAnswer: 1200), // diff 200 -> 1st (10)
        QuestionAnswer(uid: 'u3', displayName: 'C', submittedAt: DateTime.now(), numericAnswer: 1300), // diff 300 -> 3rd (3)
        QuestionAnswer(uid: 'u4', displayName: 'D', submittedAt: DateTime.now(), numericAnswer: 1500), // diff 500 -> 4th (1)
      ];

      final points = ScoringService.calculatePoints(
        question: q,
        answers: answers,
        correctNumber: 1000,
      );

      expect(points, {'u1': 10, 'u2': 10, 'u3': 3, 'u4': 1});
    });

    test('handles correctNumber == 0 safely without division by zero', () {
      expect(ScoringService.estimationBonusPoints(0, 0), 10);
      expect(ScoringService.estimationBonusPoints(1, 0), 0);
    });
  });

  group('ScoringService - Multiple Choice', () {
    test('awards 4 pts for 2 options, 6 pts for 3 options, 8 pts for 4+ options', () {
      expect(ScoringService.multipleChoiceCorrectPoints(2), 4);
      expect(ScoringService.multipleChoiceCorrectPoints(3), 6);
      expect(ScoringService.multipleChoiceCorrectPoints(4), 8);
      expect(ScoringService.multipleChoiceCorrectPoints(5), 8);
    });

    test('awards 6 pts for correct and 0 for wrong on 3-option MC', () {
      final q = makeMcQuestion(['Oslo', 'Helsinki', 'Reykjavik']);
      final answers = [
        QuestionAnswer(uid: 'u1', displayName: 'A', submittedAt: DateTime.now(), selectedOptionIndex: 2),
        QuestionAnswer(uid: 'u2', displayName: 'B', submittedAt: DateTime.now(), selectedOptionIndex: 0),
      ];

      final points = ScoringService.calculatePoints(
        question: q,
        answers: answers,
        correctOptionIndex: 2,
      );

      expect(points, {'u1': 6, 'u2': 0});
    });
  });

  group('QuestionAttempt 5-minute window', () {
    test('tracks remaining duration and expiration accurately', () {
      final start = DateTime(2026, 12, 31, 14, 0, 0);
      final attempt = QuestionAttempt(uid: 'u1', startedAt: start);

      expect(
        attempt.remainingAt(DateTime(2026, 12, 31, 14, 2, 30)),
        const Duration(minutes: 2, seconds: 30),
      );
      expect(attempt.isExpiredAt(DateTime(2026, 12, 31, 14, 4, 59)), isFalse);
      expect(attempt.isExpiredAt(DateTime(2026, 12, 31, 14, 5, 0)), isTrue);
    });
  });

  group('ScoringService - Score History', () {
    test('accumulates daily points chronologically per user', () {
      const users = [
        AppUser(uid: 'u1', displayName: 'A', email: 'a@b.c', isAdmin: true, totalPoints: 16, colorIndex: 0),
        AppUser(uid: 'u2', displayName: 'B', email: 'b@b.c', isAdmin: false, totalPoints: 7, colorIndex: 1),
      ];

      final q2 = DailyQuestion(
        id: '2026-12-31',
        dateKey: '2026-12-31',
        questionText: 'Q2',
        type: QuestionType.multipleChoice,
        options: const ['A', 'B', 'C'],
        createdAt: DateTime(2026, 12, 31),
        createdBy: 'u1',
        isResolved: true,
        pointsAwarded: const {'u1': 6, 'u2': 0},
      );
      final q1 = DailyQuestion(
        id: '2026-12-30',
        dateKey: '2026-12-30',
        questionText: 'Q1',
        type: QuestionType.estimation,
        options: const [],
        createdAt: DateTime(2026, 12, 30),
        createdBy: 'u1',
        isResolved: true,
        pointsAwarded: const {'u1': 10, 'u2': 7},
      );

      final history = ScoringService.buildScoreHistory(
        users: users,
        resolvedQuestions: [q2, q1],
      );

      expect(history['u1']!.map((p) => p.cumulativePoints).toList(), [10, 16]);
      expect(history['u2']!.map((p) => p.cumulativePoints).toList(), [7, 7]);
    });
  });
}
