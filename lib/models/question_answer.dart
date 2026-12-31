import 'package:cloud_firestore/cloud_firestore.dart';
import 'daily_question.dart';

class QuestionAnswer {
  const QuestionAnswer({
    required this.uid,
    required this.displayName,
    required this.submittedAt,
    this.numericAnswer,
    this.selectedOptionIndex,
    this.pointsEarned,
  });

  final String uid;
  final String displayName;
  final DateTime submittedAt;
  final double? numericAnswer;
  final int? selectedOptionIndex;
  final int? pointsEarned;

  factory QuestionAnswer.fromMap(String uid, Map<String, dynamic> map) {
    final submittedRaw = map['submittedAt'];
    final submittedAt = submittedRaw is Timestamp
        ? submittedRaw.toDate()
        : (submittedRaw is DateTime ? submittedRaw : DateTime.now());

    return QuestionAnswer(
      uid: uid,
      displayName: map['displayName'] as String? ?? 'Spieler',
      submittedAt: submittedAt,
      numericAnswer: (map['numericAnswer'] as num?)?.toDouble(),
      selectedOptionIndex: (map['selectedOptionIndex'] as num?)?.toInt(),
      pointsEarned: (map['pointsEarned'] as num?)?.toInt(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'displayName': displayName,
      'submittedAt': Timestamp.fromDate(submittedAt),
      'numericAnswer': numericAnswer,
      'selectedOptionIndex': selectedOptionIndex,
      'pointsEarned': pointsEarned,
    };
  }

  String formattedAnswer(DailyQuestion question) {
    if (question.type == QuestionType.multipleChoice) {
      final idx = selectedOptionIndex;
      if (idx != null && idx >= 0 && idx < question.options.length) {
        return question.options[idx];
      }
      return '-';
    }
    if (numericAnswer == null) return '-';
    final numberText = DailyQuestion.formatNumber(numericAnswer!);
    if (question.unit != null && question.unit!.trim().isNotEmpty) {
      return '$numberText ${question.unit!.trim()}';
    }
    return numberText;
  }
}

class QuestionAttempt {
  const QuestionAttempt({
    required this.uid,
    required this.startedAt,
  });

  static const Duration answerWindow = Duration(minutes: 5);

  final String uid;
  final DateTime startedAt;

  DateTime get expiresAt => startedAt.add(answerWindow);

  Duration remainingAt(DateTime now) {
    final diff = expiresAt.difference(now);
    return diff.isNegative ? Duration.zero : diff;
  }

  bool isExpiredAt(DateTime now) => remainingAt(now) == Duration.zero;

  factory QuestionAttempt.fromMap(String uid, Map<String, dynamic> map) {
    final raw = map['startedAt'];
    final startedAt = raw is Timestamp
        ? raw.toDate()
        : (raw is DateTime ? raw : DateTime.now());
    return QuestionAttempt(uid: uid, startedAt: startedAt);
  }

  Map<String, dynamic> toMap() {
    return {
      'startedAt': Timestamp.fromDate(startedAt),
    };
  }
}
