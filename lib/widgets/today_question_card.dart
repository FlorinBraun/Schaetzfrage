import 'dart:async';
import 'package:flutter/material.dart';
import '../models/app_user.dart';
import '../models/daily_question.dart';
import '../models/question_answer.dart';
import '../services/firestore_service.dart';
import '../services/scoring_service.dart';

class TodayQuestionCard extends StatefulWidget {
  const TodayQuestionCard({
    super.key,
    required this.question,
    required this.attempt,
    required this.answer,
    required this.currentUser,
    required this.firestoreService,
  });

  final DailyQuestion? question;
  final QuestionAttempt? attempt;
  final QuestionAnswer? answer;
  final AppUser currentUser;
  final FirestoreService firestoreService;

  @override
  State<TodayQuestionCard> createState() => _TodayQuestionCardState();
}

class _TodayQuestionCardState extends State<TodayQuestionCard> {
  final _numberController = TextEditingController();
  int? _selectedOptionIndex;
  bool _isBusy = false;
  Timer? _ticker;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    _syncTicker();
  }

  @override
  void didUpdateWidget(covariant TodayQuestionCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.question?.id != widget.question?.id) {
      _numberController.clear();
      _selectedOptionIndex = null;
    }
    _syncTicker();
  }

  void _syncTicker() {
    final shouldTick = widget.question != null &&
        !widget.question!.isResolved &&
        widget.attempt != null &&
        widget.answer == null;

    if (shouldTick && _ticker == null) {
      _now = DateTime.now();
      _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) {
          setState(() => _now = DateTime.now());
        }
      });
    } else if (!shouldTick && _ticker != null) {
      _ticker?.cancel();
      _ticker = null;
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _numberController.dispose();
    super.dispose();
  }

  Future<void> _reveal() async {
    final q = widget.question;
    if (q == null) return;
    setState(() => _isBusy = true);
    try {
      await widget.firestoreService.revealQuestion(
        questionId: q.id,
        uid: widget.currentUser.uid,
      );
    } catch (e) {
      _showMessage('Fehler beim Aufdecken: $e');
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _submit() async {
    final q = widget.question;
    if (q == null) return;

    double? numericValue;
    int? optionIdx;

    if (q.type == QuestionType.estimation) {
      final raw = _numberController.text.trim().replaceAll(',', '.');
      numericValue = double.tryParse(raw);
      if (numericValue == null) {
        _showMessage('Bitte gib eine gültige Zahl ein.');
        return;
      }
    } else {
      optionIdx = _selectedOptionIndex;
      if (optionIdx == null) {
        _showMessage('Bitte wähle eine Antwort aus.');
        return;
      }
    }

    setState(() => _isBusy = true);
    try {
      await widget.firestoreService.submitAnswer(
        questionId: q.id,
        user: widget.currentUser,
        numericAnswer: numericValue,
        selectedOptionIndex: optionIdx,
      );
      _showMessage('Antwort gespeichert! Viel Glück!');
    } catch (e) {
      _showMessage(e.toString().replaceFirst('Bad state: ', ''));
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  void _showMessage(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  String _formatDuration(Duration d) {
    final minutes = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final question = widget.question;

    // If today's question is already resolved, it's shown in the solution card.
    if (question != null && question.isResolved) {
      return const SizedBox.shrink();
    }

    // No question posted for today yet.
    if (question == null) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primaryContainer.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  Icons.hourglass_empty_rounded,
                  color: theme.colorScheme.primary,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Heutige Frage',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Noch keine Frage für heute online. Du bekommst eine Push-Nachricht, sobald es losgeht.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: Colors.black54,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    // Already answered today!
    if (widget.answer != null) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFDCFCE7),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.check_circle_rounded,
                  color: Color(0xFF16A34A),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Heutige Frage beantwortet',
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Dein Tipp: ${widget.answer!.formattedAnswer(question)} · Auflösung folgt heute Abend.',
                      style: const TextStyle(fontSize: 13, color: Colors.black54),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    // Question is available, NOT revealed yet (verdeckt!).
    if (widget.attempt == null) {
      final typeLabel = question.type == QuestionType.multipleChoice
          ? 'Multiple Choice (${ScoringService.multipleChoiceCorrectPoints(question.options.length)} Pkt.)'
          : 'Zahlenschätzung (bis 10 Pkt. + Bonus)';

      return Card(
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: LinearGradient(
              colors: [
                theme.colorScheme.primary,
                theme.colorScheme.primary.withValues(alpha: 0.82),
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Text(
                      typeLabel,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const Spacer(),
                  const Icon(Icons.lock_clock_rounded, color: Colors.white),
                ],
              ),
              const SizedBox(height: 14),
              const Text(
                'Heutige Frage ist bereit!',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Die Frage ist noch verdeckt. Sobald du sie öffnest, hast du genau 5 Minuten Zeit für deine Antwort.',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.9),
                  fontSize: 13.5,
                ),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: theme.colorScheme.primary,
                ),
                onPressed: _isBusy ? null : _reveal,
                icon: const Icon(Icons.visibility_rounded),
                label: Text(_isBusy ? 'Wird geöffnet...' : 'Frage aufdecken (5:00)'),
              ),
            ],
          ),
        ),
      );
    }

    // Question revealed -> countdown active or expired.
    final remaining = widget.attempt!.remainingAt(_now);
    final isExpired = remaining == Duration.zero;

    final timerColor = remaining.inSeconds <= 30
        ? Colors.red.shade700
        : (remaining.inSeconds <= 60
            ? Colors.orange.shade800
            : theme.colorScheme.primary);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Text(
                  'Heutige Frage',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: timerColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.timer_outlined, size: 16, color: timerColor),
                      const SizedBox(width: 4),
                      Text(
                        isExpired ? 'Abgelaufen' : _formatDuration(remaining),
                        style: TextStyle(
                          color: timerColor,
                          fontWeight: FontWeight.w800,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              question.questionText,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
                height: 1.3,
              ),
            ),
            const SizedBox(height: 16),
            if (isExpired)
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    Icon(Icons.timer_off_rounded, color: Colors.red.shade700),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text(
                        'Deine 5 Minuten sind leider abgelaufen. Morgen gibt es die nächste Chance!',
                        style: TextStyle(fontSize: 13.5),
                      ),
                    ),
                  ],
                ),
              )
            else if (question.type == QuestionType.estimation) ...[
              TextField(
                controller: _numberController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                  signed: true,
                ),
                decoration: InputDecoration(
                  labelText: 'Deine Schätzung',
                  hintText: 'Zahl eingeben',
                  suffixText: question.unit?.trim().isNotEmpty == true
                      ? question.unit!.trim()
                      : null,
                  suffixStyle: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              FilledButton(
                onPressed: _isBusy ? null : _submit,
                child: Text(_isBusy ? 'Wird gesendet...' : 'Schätzung absenden'),
              ),
            ] else ...[
              ...List.generate(question.options.length, (index) {
                final selected = _selectedOptionIndex == index;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => setState(() => _selectedOptionIndex = index),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: selected
                            ? theme.colorScheme.primaryContainer
                                .withValues(alpha: 0.65)
                            : const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: selected
                              ? theme.colorScheme.primary
                              : const Color(0xFFE2E8F0),
                          width: selected ? 1.8 : 1,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            selected
                                ? Icons.radio_button_checked
                                : Icons.radio_button_off,
                            size: 20,
                            color: selected
                                ? theme.colorScheme.primary
                                : Colors.grey.shade500,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              question.options[index],
                              style: TextStyle(
                                fontWeight: selected
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
              const SizedBox(height: 8),
              FilledButton(
                onPressed: _isBusy ? null : _submit,
                child: Text(_isBusy ? 'Wird gesendet...' : 'Antwort absenden'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
