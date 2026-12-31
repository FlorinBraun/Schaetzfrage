import 'package:flutter/material.dart';
import '../models/app_user.dart';
import '../models/daily_question.dart';
import '../models/question_answer.dart';
import '../services/firestore_service.dart';
import '../services/scoring_service.dart';

class AdminBottomSheet extends StatefulWidget {
  const AdminBottomSheet({
    super.key,
    required this.adminUser,
    required this.todayQuestion,
    required this.openQuestions,
    required this.firestoreService,
  });

  final AppUser adminUser;
  final DailyQuestion? todayQuestion;
  final List<DailyQuestion> openQuestions;
  final FirestoreService firestoreService;

  @override
  State<AdminBottomSheet> createState() => _AdminBottomSheetState();
}

class _AdminBottomSheetState extends State<AdminBottomSheet> {
  late int _tabIndex; // 0 = Neue Frage, 1 = Auflösen
  bool _isBusy = false;

  // Create form state
  final _questionController = TextEditingController();
  final _unitController = TextEditingController();
  QuestionType _questionType = QuestionType.estimation;
  final List<TextEditingController> _optionControllers = [
    TextEditingController(),
    TextEditingController(),
    TextEditingController(),
  ];

  // Resolve form state
  final _correctNumberController = TextEditingController();
  final _noteController = TextEditingController();
  int? _correctOptionIndex;
  String? _selectedResolveQuestionId;

  @override
  void initState() {
    super.initState();
    _tabIndex = widget.openQuestions.isNotEmpty ? 1 : 0;
    if (widget.openQuestions.isNotEmpty) {
      _selectedResolveQuestionId = widget.openQuestions.first.id;
    }
  }

  @override
  void dispose() {
    _questionController.dispose();
    _unitController.dispose();
    _correctNumberController.dispose();
    _noteController.dispose();
    for (final c in _optionControllers) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _createQuestion() async {
    final text = _questionController.text.trim();
    if (text.isEmpty) {
      _toast('Bitte eine Frage eingeben.');
      return;
    }

    final options = _optionControllers
        .map((c) => c.text.trim())
        .where((o) => o.isNotEmpty)
        .toList();

    if (_questionType == QuestionType.multipleChoice && options.length < 2) {
      _toast('Bitte mindestens 2 Antwortmöglichkeiten eingeben.');
      return;
    }

    setState(() => _isBusy = true);
    try {
      await widget.firestoreService.createTodayQuestion(
        adminUid: widget.adminUser.uid,
        questionText: text,
        type: _questionType,
        options: _questionType == QuestionType.multipleChoice ? options : const [],
        unit: _questionType == QuestionType.estimation ? _unitController.text : null,
      );
      if (mounted) {
        Navigator.of(context).pop();
        _toast('Tagesfrage veröffentlicht! Push-Nachricht wird gesendet.');
      }
    } catch (e) {
      _toast(e.toString().replaceFirst('Bad state: ', ''));
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _resolveQuestion(DailyQuestion question) async {
    double? correctNumber;
    int? correctOption;

    if (question.type == QuestionType.estimation) {
      final raw = _correctNumberController.text.trim().replaceAll(',', '.');
      correctNumber = double.tryParse(raw);
      if (correctNumber == null) {
        _toast('Bitte die richtige Zahl eingeben.');
        return;
      }
    } else {
      correctOption = _correctOptionIndex;
      if (correctOption == null) {
        _toast('Bitte die richtige Antwort auswählen.');
        return;
      }
    }

    setState(() => _isBusy = true);
    try {
      final points = await widget.firestoreService.resolveQuestion(
        question: question,
        correctOptionIndex: correctOption,
        correctNumber: correctNumber,
        resolutionNote: _noteController.text,
      );
      if (mounted) {
        Navigator.of(context).pop();
        _toast('Frage aufgelöst! Punkte an ${points.length} Teilnehmer verteilt.');
      }
    } catch (e) {
      _toast(e.toString().replaceFirst('Bad state: ', ''));
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _seedUnseenResolutions() async {
    setState(() => _isBusy = true);
    try {
      await widget.firestoreService
          .seedUnseenResolvedTestQuestions(widget.adminUser);
      if (mounted) {
        Navigator.of(context).pop();
        _toast('3 ungesehene Auflösungen + Tipps angelegt! Tippe sie auf der Startseite an.');
      }
    } catch (e) {
      _toast('Fehler: $e');
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final todayQuestion = widget.todayQuestion;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 16, 20, bottomInset + 24),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                const Icon(Icons.admin_panel_settings_rounded),
                const SizedBox(width: 8),
                Text(
                  'Admin-Steuerung',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            SegmentedButton<int>(
              segments: const [
                ButtonSegment(
                  value: 0,
                  icon: Icon(Icons.add_circle_outline),
                  label: Text('Neue Frage'),
                ),
                ButtonSegment(
                  value: 1,
                  icon: Icon(Icons.check_circle_outline),
                  label: Text('Auflösen'),
                ),
              ],
              selected: {_tabIndex},
              onSelectionChanged: (s) => setState(() => _tabIndex = s.first),
            ),
            const SizedBox(height: 18),
            if (_tabIndex == 0)
              _buildCreateTab(todayQuestion)
            else
              _buildResolveTab(widget.openQuestions),
            const SizedBox(height: 12),
            const Divider(),
            TextButton.icon(
              onPressed: _isBusy ? null : _seedUnseenResolutions,
              icon: const Icon(Icons.auto_awesome_outlined, size: 18),
              label: const Text('3 ungesehene Auflösungen (Test) anlegen'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCreateTab(DailyQuestion? todayQuestion) {
    if (todayQuestion != null) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Text(
          todayQuestion.isResolved
              ? 'Die heutige Frage (${todayQuestion.dateKey}) wurde bereits gestellt und aufgelöst. Morgen kannst du die nächste erstellen.'
              : 'Für heute (${todayQuestion.dateKey}) ist bereits eine Frage aktiv. Wechsle zum Tab „Auflösen“, um sie am Abend aufzulösen.',
          style: const TextStyle(fontSize: 13.5),
        ),
      );
    }

    final filledOptionsCount =
        _optionControllers.where((c) => c.text.trim().isNotEmpty).length;
    final mcPreviewPoints =
        ScoringService.multipleChoiceCorrectPoints(filledOptionsCount.clamp(2, 6));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SegmentedButton<QuestionType>(
          segments: const [
            ButtonSegment(
              value: QuestionType.estimation,
              label: Text('Zahlenschätzung'),
            ),
            ButtonSegment(
              value: QuestionType.multipleChoice,
              label: Text('Multiple Choice'),
            ),
          ],
          selected: {_questionType},
          onSelectionChanged: (s) => setState(() => _questionType = s.first),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _questionController,
          maxLines: 3,
          minLines: 2,
          decoration: const InputDecoration(
            labelText: 'Frage für heute',
            hintText: 'z. B. Wie viele Treppenstufen hat der Eiffelturm?',
          ),
        ),
        const SizedBox(height: 14),
        if (_questionType == QuestionType.estimation) ...[
          TextField(
            controller: _unitController,
            decoration: const InputDecoration(
              labelText: 'Einheit (optional)',
              hintText: 'z. B. km, €, Jahre, Stufen, %',
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Punkte: 1. Platz 10 · 2. Platz 7 · 3. Platz 5 · 4. Platz 3 · Rest 1 (+3 bei Volltreffer)',
            style: TextStyle(fontSize: 12, color: Colors.black54),
          ),
        ] else ...[
          ...List.generate(_optionControllers.length, (index) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _optionControllers[index],
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        labelText: 'Antwort ${index + 1}',
                      ),
                    ),
                  ),
                  if (_optionControllers.length > 2)
                    IconButton(
                      icon: const Icon(Icons.remove_circle_outline),
                      onPressed: () {
                        setState(() {
                          _optionControllers.removeAt(index).dispose();
                        });
                      },
                    ),
                ],
              ),
            );
          }),
          if (_optionControllers.length < 6)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () {
                  setState(() {
                    _optionControllers.add(TextEditingController());
                  });
                },
                icon: const Icon(Icons.add),
                label: const Text('Option hinzufügen'),
              ),
            ),
          Text(
            'Punkte bei richtig: $mcPreviewPoints Pkt. (2 Opt. = 4 · 3 Opt. = 6 · 4+ Opt. = 8)',
            style: const TextStyle(fontSize: 12, color: Colors.black54),
          ),
        ],
        const SizedBox(height: 18),
        FilledButton.icon(
          onPressed: _isBusy ? null : _createQuestion,
          icon: const Icon(Icons.send_rounded),
          label: Text(_isBusy ? 'Wird veröffentlicht...' : 'Frage veröffentlichen'),
        ),
      ],
    );
  }

  Widget _buildResolveTab(List<DailyQuestion> openQuestions) {
    if (openQuestions.isEmpty) {
      return const Text(
        'Aktuell gibt es keine offene Frage, die aufgelöst werden könnte.',
        style: TextStyle(fontSize: 13.5, color: Colors.black54),
      );
    }

    final selectedQuestion = openQuestions.firstWhere(
      (q) => q.id == _selectedResolveQuestionId,
      orElse: () => openQuestions.first,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (openQuestions.length > 1) ...[
          DropdownButtonFormField<String>(
            initialValue: selectedQuestion.id,
            decoration: const InputDecoration(labelText: 'Offene Frage wählen'),
            items: openQuestions.map((q) {
              final label = q.dateKey == FirestoreService.todayDateKey
                  ? 'Heute (${q.dateKey})'
                  : q.dateKey;
              return DropdownMenuItem(value: q.id, child: Text(label));
            }).toList(),
            onChanged: (val) => setState(() {
              _selectedResolveQuestionId = val;
              _correctOptionIndex = null;
              _correctNumberController.clear();
            }),
          ),
          const SizedBox(height: 12),
        ],
        StreamBuilder<List<QuestionAnswer>>(
          stream: widget.firestoreService.watchQuestionAnswers(selectedQuestion.id),
          builder: (context, snapshot) {
            final count = snapshot.data?.length ?? 0;
            return Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Datum: ${selectedQuestion.dateKey}',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: Colors.black54,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    selectedQuestion.questionText,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '$count ${count == 1 ? 'Antwort' : 'Antworten'} bisher eingegangen',
                    style: const TextStyle(fontSize: 12.5, color: Colors.black54),
                  ),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 14),
        if (selectedQuestion.type == QuestionType.estimation)
          TextField(
            controller: _correctNumberController,
            keyboardType: const TextInputType.numberWithOptions(
              decimal: true,
              signed: true,
            ),
            decoration: InputDecoration(
              labelText: 'Richtige Lösung (Zahl)',
              suffixText: selectedQuestion.unit,
            ),
          )
        else
          ...List.generate(selectedQuestion.options.length, (index) {
            final selected = _correctOptionIndex == index;
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: ChoiceChip(
                selected: selected,
                label: SizedBox(
                  width: double.infinity,
                  child: Text(selectedQuestion.options[index]),
                ),
                onSelected: (_) => setState(() => _correctOptionIndex = index),
              ),
            );
          }),
        const SizedBox(height: 12),
        TextField(
          controller: _noteController,
          maxLines: 2,
          decoration: const InputDecoration(
            labelText: 'Kurze Erklärung / Fun Fact (optional)',
          ),
        ),
        const SizedBox(height: 18),
        FilledButton.icon(
          onPressed: _isBusy ? null : () => _resolveQuestion(selectedQuestion),
          icon: const Icon(Icons.emoji_events_rounded),
          label: Text(
            _isBusy ? 'Wird aufgelöst...' : 'Auflösen & Punkte verteilen',
          ),
        ),
      ],
    );
  }
}
