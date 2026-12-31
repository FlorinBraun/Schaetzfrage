import 'dart:math' as math;
import '../models/app_user.dart';
import '../models/daily_question.dart';
import '../models/question_answer.dart';

class ScoreHistoryPoint {
  const ScoreHistoryPoint({
    required this.dateKey,
    required this.cumulativePoints,
    required this.dayPoints,
  });

  final String dateKey;
  final int cumulativePoints;
  final int dayPoints;
}

class ScoringService {
  static const int exactMatchBonus = 10;
  static const int closeMatchBonus = 3;
  static const double closeMatchTolerance = 0.10;
  static const double podiumCurveExponent = 1.35;
  static const double _epsilon = 1e-9;

  /// Multiple choice points scale with option count so blind guessing always has
  /// an expected value of ~2.0 points:
  /// 2 options -> 4 pts, 3 options -> 6 pts, 4+ options -> 8 pts.
  static int multipleChoiceCorrectPoints(int optionsCount) {
    if (optionsCount <= 2) return 4;
    if (optionsCount == 3) return 6;
    return 8;
  }

  /// Dynamic podium curve (10 down to 1) scaled by participant count `n`:
  /// - N=4:  10, 6, 3, 1
  /// - N=6:  10, 8, 6, 4, 2, 1
  /// - N=8:  10, 8, 7, 5, 4, 3, 2, 1
  /// - N=10: 10, 9, 7, 6, 5, 4, 3, 2, 1, 1
  static int estimationBasePointsForRank(int rankIndex, int totalParticipants) {
    if (totalParticipants <= 1) return 10;
    final ratio = ((totalParticipants - 1 - rankIndex) / (totalParticipants - 1))
        .clamp(0.0, 1.0);
    return (1 + 9 * math.pow(ratio, podiumCurveExponent)).round();
  }

  static bool isExactMatch(double guess, double correct) {
    return (guess - correct).abs() <= _epsilon;
  }

  /// Returns true if guess is within ±10% of correct (excluding exact match).
  static bool isCloseMatch(double guess, double correct) {
    if (isExactMatch(guess, correct)) return false;
    if (correct.abs() <= _epsilon) return false;
    final relError = (guess - correct).abs() / correct.abs();
    return relError <= closeMatchTolerance + _epsilon;
  }

  /// Non-stacking bonus: +10 for exact hit, otherwise +3 for within ±10%.
  static int estimationBonusPoints(double guess, double correct) {
    if (isExactMatch(guess, correct)) return exactMatchBonus;
    if (isCloseMatch(guess, correct)) return closeMatchBonus;
    return 0;
  }

  /// Calculates awarded points per user ID for a resolved question.
  static Map<String, int> calculatePoints({
    required DailyQuestion question,
    required List<QuestionAnswer> answers,
    int? correctOptionIndex,
    double? correctNumber,
  }) {
    final result = <String, int>{};
    if (answers.isEmpty) return result;

    if (question.type == QuestionType.multipleChoice) {
      final target = correctOptionIndex ?? question.correctOptionIndex;
      if (target == null) return result;
      final reward = multipleChoiceCorrectPoints(question.options.length);
      for (final answer in answers) {
        result[answer.uid] = answer.selectedOptionIndex == target ? reward : 0;
      }
      return result;
    }

    // Estimation: sort by absolute distance to correctNumber.
    final target = correctNumber ?? question.correctNumber;
    if (target == null) return result;

    final validAnswers = answers
        .where((a) => a.numericAnswer != null)
        .map(
          (a) => (
            answer: a,
            distance: (a.numericAnswer! - target).abs(),
          ),
        )
        .toList()
      ..sort((a, b) => a.distance.compareTo(b.distance));

    final n = validAnswers.length;
    var currentRankIndex = 0;

    for (var i = 0; i < n; i++) {
      final item = validAnswers[i];
      if (i > 0 &&
          (item.distance - validAnswers[i - 1].distance).abs() > _epsilon) {
        // Standard competition ranking (1, 1, 3, 4...)
        currentRankIndex = i;
      }

      final basePoints = estimationBasePointsForRank(currentRankIndex, n);
      final bonus = estimationBonusPoints(item.answer.numericAnswer!, target);
      result[item.answer.uid] = basePoints + bonus;
    }

    return result;
  }

  /// Builds cumulative score timelines per user across resolved questions
  /// ordered chronologically by dateKey.
  static Map<String, List<ScoreHistoryPoint>> buildScoreHistory({
    required List<AppUser> users,
    required List<DailyQuestion> resolvedQuestions,
  }) {
    final sorted = [...resolvedQuestions]
      ..sort((a, b) => a.dateKey.compareTo(b.dateKey));

    final histories = <String, List<ScoreHistoryPoint>>{};
    for (final user in users) {
      var running = 0;
      final points = <ScoreHistoryPoint>[];
      for (final q in sorted) {
        final earned = q.pointsAwarded[user.uid] ?? 0;
        running += earned;
        points.add(
          ScoreHistoryPoint(
            dateKey: q.dateKey,
            cumulativePoints: running,
            dayPoints: earned,
          ),
        );
      }
      histories[user.uid] = points;
    }
    return histories;
  }
}
