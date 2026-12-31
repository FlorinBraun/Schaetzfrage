import 'package:cloud_firestore/cloud_firestore.dart';

enum QuestionType {
  multipleChoice,
  estimation;

  String get firestoreValue => switch (this) {
    QuestionType.multipleChoice => 'multiple_choice',
    QuestionType.estimation => 'estimation',
  };

  static QuestionType fromString(String? value) {
    return switch (value) {
      'multiple_choice' => QuestionType.multipleChoice,
      _ => QuestionType.estimation,
    };
  }
}

class DailyQuestion {
  const DailyQuestion({
    required this.id,
    required this.dateKey,
    required this.questionText,
    required this.type,
    required this.options,
    required this.createdAt,
    required this.createdBy,
    required this.isResolved,
    required this.pointsAwarded,
    this.unit,
    this.resolvedAt,
    this.correctOptionIndex,
    this.correctNumber,
    this.resolutionNote,
  });

  final String id;
  final String dateKey;
  final String questionText;
  final QuestionType type;
  final List<String> options;
  final String? unit;
  final DateTime createdAt;
  final String createdBy;
  final bool isResolved;
  final DateTime? resolvedAt;
  final int? correctOptionIndex;
  final double? correctNumber;
  final String? resolutionNote;
  final Map<String, int> pointsAwarded;

  factory DailyQuestion.fromMap(String id, Map<String, dynamic> map) {
    DateTime parseDate(dynamic raw, DateTime fallback) {
      if (raw is Timestamp) return raw.toDate();
      if (raw is DateTime) return raw;
      return fallback;
    }

    final rawPoints = map['pointsAwarded'];
    final points = <String, int>{};
    if (rawPoints is Map) {
      for (final entry in rawPoints.entries) {
        if (entry.value is num) {
          points[entry.key.toString()] = (entry.value as num).toInt();
        }
      }
    }

    final rawOptions = map['options'];
    final options = rawOptions is List
        ? rawOptions.map((e) => e.toString()).toList()
        : <String>[];

    return DailyQuestion(
      id: id,
      dateKey: map['dateKey'] as String? ?? id,
      questionText: map['questionText'] as String? ?? '',
      type: QuestionType.fromString(map['type'] as String?),
      options: options,
      unit: map['unit'] as String?,
      createdAt: parseDate(map['createdAt'], DateTime.now()),
      createdBy: map['createdBy'] as String? ?? '',
      isResolved: map['isResolved'] as bool? ?? false,
      resolvedAt: map['resolvedAt'] != null
          ? parseDate(map['resolvedAt'], DateTime.now())
          : null,
      correctOptionIndex: (map['correctOptionIndex'] as num?)?.toInt(),
      correctNumber: (map['correctNumber'] as num?)?.toDouble(),
      resolutionNote: map['resolutionNote'] as String?,
      pointsAwarded: points,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'dateKey': dateKey,
      'questionText': questionText,
      'type': type.firestoreValue,
      'options': options,
      'unit': unit,
      'createdAt': Timestamp.fromDate(createdAt),
      'createdBy': createdBy,
      'isResolved': isResolved,
      'resolvedAt': resolvedAt != null ? Timestamp.fromDate(resolvedAt!) : null,
      'correctOptionIndex': correctOptionIndex,
      'correctNumber': correctNumber,
      'resolutionNote': resolutionNote,
      'pointsAwarded': pointsAwarded,
    };
  }

  String formattedCorrectAnswer() {
    if (type == QuestionType.multipleChoice) {
      final idx = correctOptionIndex;
      if (idx != null && idx >= 0 && idx < options.length) {
        return options[idx];
      }
      return '-';
    }
    if (correctNumber == null) return '-';
    final numberText = formatNumber(correctNumber!);
    if (unit != null && unit!.trim().isNotEmpty) {
      return '$numberText ${unit!.trim()}';
    }
    return numberText;
  }

  static String formatNumber(double value) {
    if (value == value.roundToDouble()) {
      return value.toInt().toString();
    }
    return value.toStringAsFixed(2).replaceAll(RegExp(r'\.?0+$'), '');
  }
}
