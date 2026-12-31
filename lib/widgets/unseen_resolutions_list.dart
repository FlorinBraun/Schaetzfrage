import 'package:flutter/material.dart';
import '../models/daily_question.dart';
import '../services/firestore_service.dart';
import 'resolution_reveal_dialog.dart';

class UnseenResolutionsList extends StatefulWidget {
  const UnseenResolutionsList({
    super.key,
    required this.unseenQuestions,
    required this.currentUid,
    required this.firestoreService,
  });

  final List<DailyQuestion> unseenQuestions;
  final String currentUid;
  final FirestoreService firestoreService;

  @override
  State<UnseenResolutionsList> createState() => _UnseenResolutionsListState();
}

class _UnseenResolutionsListState extends State<UnseenResolutionsList>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;
  String? _openingQuestionId;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  Future<void> _openReveal(DailyQuestion question) async {
    if (_openingQuestionId != null) return;
    setState(() => _openingQuestionId = question.id);
    try {
      final answers =
          await widget.firestoreService.fetchQuestionAnswers(question.id);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        barrierDismissible: true,
        barrierColor: Colors.black.withValues(alpha: 0.65),
        builder: (_) => ResolutionRevealDialog(
          question: question,
          answers: answers,
          currentUid: widget.currentUid,
        ),
      );
      await widget.firestoreService.markResolvedQuestionSeen(
        uid: widget.currentUid,
        questionId: question.id,
      );
    } finally {
      if (mounted) setState(() => _openingQuestionId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.unseenQuestions.isEmpty) {
      return const SizedBox.shrink();
    }

    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Row(
            children: [
              const Icon(
                Icons.auto_awesome_rounded,
                size: 18,
                color: Color(0xFFD97706),
              ),
              const SizedBox(width: 6),
              Text(
                widget.unseenQuestions.length == 1
                    ? 'Neue Auflösung verfügbar!'
                    : '${widget.unseenQuestions.length} neue Auflösungen verfügbar!',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
        ...widget.unseenQuestions.map((q) {
          final isOpening = _openingQuestionId == q.id;
          final formattedDate = q.dateKey.length >= 10
              ? '${q.dateKey.substring(8, 10)}.${q.dateKey.substring(5, 7)}.${q.dateKey.substring(0, 4)}'
              : q.dateKey;
          final typeText = q.type == QuestionType.multipleChoice
              ? 'Multiple Choice'
              : 'Zahlenschätzung';

          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: AnimatedBuilder(
              animation: _pulseController,
              builder: (context, child) {
                final glow = 0.14 + (_pulseController.value * 0.14);
                return Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    gradient: const LinearGradient(
                      colors: [Color(0xFF1E1B4B), Color(0xFF4338CA)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF4F46E5).withValues(alpha: glow),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: child,
                );
              },
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: () => _openReveal(q),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Container(
                          width: 46,
                          height: 46,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: isOpening
                              ? const Padding(
                                  padding: EdgeInsets.all(12),
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(
                                  Icons.card_giftcard_rounded,
                                  color: Color(0xFFFDE047),
                                  size: 24,
                                ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFFACC15),
                                      borderRadius: BorderRadius.circular(99),
                                    ),
                                    child: const Text(
                                      'NEU',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w900,
                                        color: Color(0xFF1E1B4B),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    '$formattedDate · $typeText',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.white.withValues(alpha: 0.8),
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 5),
                              const Text(
                                'Auflösung verdeckt — Tippe zum Aufdecken!',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Icon(
                          Icons.chevron_right_rounded,
                          color: Colors.white70,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        }),
      ],
    );
  }
}
