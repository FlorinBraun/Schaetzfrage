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
  static const List<int> estimationRankPoints = [10, 7, 5, 3];
  static const int estimationParticipationPoints = 1;
  static const int exactMatchBonus = 3;

  /// Multiple choice points scale with option count so blind guessing always has
  /// an expected value of ~2.0 points:
  /// 2 options -> 4 pts, 3 options -> 6 pts, 4+ options -> 8 pts.
  static int multipleChoiceCorrectPoints(int optionsCount) {
    if (optionsCount <= 2) return 4;
    if (optionsCount == 3) return 6;
    return 8;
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

    const epsilon = 1e-9;
    var currentRankIndex = 0;

    for (var i = 0; i < validAnswers.length; i++) {
      final item = validAnswers[i];
      if (i > 0 && (item.distance - validAnswers[i - 1].distance).abs() > epsilon) {
        // Standard competition ranking (1, 1, 3, 4...)
        currentRankIndex = i;
      }

      final basePoints = currentRankIndex < estimationRankPoints.length
          ? estimationRankPoints[currentRankIndex]
          : estimationParticipationPoints;

      final isExact = item.distance <= epsilon;
      result[item.answer.uid] = basePoints + (isExact ? exactMatchBonus : 0);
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
