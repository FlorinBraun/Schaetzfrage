import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/daily_question.dart';
import '../models/question_answer.dart';
import '../services/scoring_service.dart';

class ResolutionRevealDialog extends StatefulWidget {
  const ResolutionRevealDialog({
    super.key,
    required this.question,
    required this.answers,
    required this.currentUid,
  });

  final DailyQuestion question;
  final List<QuestionAnswer> answers;
  final String currentUid;

  @override
  State<ResolutionRevealDialog> createState() => _ResolutionRevealDialogState();
}

class _ResolutionRevealDialogState extends State<ResolutionRevealDialog>
    with SingleTickerProviderStateMixin {
  /// 0 = Frage
  /// 1 = Deine Schätzung
  /// 2 = Richtige Lösung (+ Count-Up)
  /// 3 = Punkte & Ergebnisliste
  int _step = 0;

  late final AnimationController _confettiController;
  late final List<_Particle> _particles;
  late final List<QuestionAnswer> _sortedAnswers;

  @override
  void initState() {
    super.initState();

    _sortedAnswers = [...widget.answers]
      ..sort((a, b) {
        final ptsA = a.pointsEarned ?? widget.question.pointsAwarded[a.uid] ?? 0;
        final ptsB = b.pointsEarned ?? widget.question.pointsAwarded[b.uid] ?? 0;
        return ptsB.compareTo(ptsA);
      });

    final rng = math.Random(widget.question.id.hashCode);
    const palette = [
      Color(0xFFF59E0B),
      Color(0xFF10B981),
      Color(0xFF4F46E5),
      Color(0xFFEC4899),
      Color(0xFF38BDF8),
      Color(0xFFFACC15),
    ];
    _particles = List.generate(18, (i) {
      final angle = rng.nextDouble() * math.pi * 2;
      final speed = 45 + rng.nextDouble() * 90;
      return _Particle(
        vx: math.cos(angle) * speed,
        vy: math.sin(angle) * speed - 55,
        size: 4 + rng.nextDouble() * 3.5,
        color: palette[i % palette.length],
        rotationSpeed: (rng.nextDouble() - 0.5) * 5,
      );
    });

    _confettiController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
  }

  @override
  void dispose() {
    _confettiController.dispose();
    super.dispose();
  }

  void _advance() {
    if (_step < 3) {
      setState(() => _step++);
      HapticFeedback.lightImpact();
      if (_step == 3) {
        final myPts = widget.question.pointsAwarded[widget.currentUid] ?? 0;
        if (myPts > 0) {
          _confettiController.forward(from: 0);
        }
      }
    } else {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final q = widget.question;
    final myPoints = q.pointsAwarded[widget.currentUid];
    final myAnswer = _sortedAnswers
        .where((a) => a.uid == widget.currentUid)
        .cast<QuestionAnswer?>()
        .firstOrNull;

    final isExactHit = q.type == QuestionType.estimation &&
        q.correctNumber != null &&
        myAnswer?.numericAnswer != null &&
        ScoringService.isExactMatch(myAnswer!.numericAnswer!, q.correctNumber!);

    final isCloseHit = q.type == QuestionType.estimation &&
        q.correctNumber != null &&
        myAnswer?.numericAnswer != null &&
        ScoringService.isCloseMatch(myAnswer!.numericAnswer!, q.correctNumber!);

    final formattedDate = q.dateKey.length >= 10
        ? '${q.dateKey.substring(8, 10)}.${q.dateKey.substring(5, 7)}.${q.dateKey.substring(0, 4)}'
        : q.dateKey;

    final buttonLabel = switch (_step) {
      0 => 'Deine Schätzung anzeigen',
      1 => 'Lösung aufdecken',
      2 => 'Punkte anzeigen',
      _ => 'Fertig',
    };

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _step < 3 ? _advance : null,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            Container(
              constraints: const BoxConstraints(maxWidth: 440, maxHeight: 680),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(28),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.22),
                    blurRadius: 28,
                    offset: const Offset(0, 12),
                  ),
                ],
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Header with date badge, step dots, and close button
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.primaryContainer,
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: Text(
                            'Auflösung · $formattedDate',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: theme.colorScheme.primary,
                            ),
                          ),
                        ),
                        const Spacer(),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: List.generate(4, (i) {
                            final active = i <= _step;
                            return AnimatedContainer(
                              duration: const Duration(milliseconds: 220),
                              margin: const EdgeInsets.symmetric(horizontal: 2.5),
                              width: i == _step ? 14 : 6,
                              height: 6,
                              decoration: BoxDecoration(
                                color: active
                                    ? theme.colorScheme.primary
                                    : Colors.grey.shade300,
                                borderRadius: BorderRadius.circular(99),
                              ),
                            );
                          }),
                        ),
                        const SizedBox(width: 4),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(Icons.close_rounded, size: 20),
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),

                    // STEP 0: Question
                    Text(
                      q.questionText,
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                        height: 1.3,
                      ),
                    ),

                    // STEP 1: Your guess
                    AnimatedSize(
                      duration: const Duration(milliseconds: 300),
                      curve: Curves.easeOutCubic,
                      child: _step >= 1
                          ? Padding(
                              padding: const EdgeInsets.only(top: 16),
                              child: _FadeSlideIn(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 14,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF1F5F9),
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: const Color(0xFFE2E8F0),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.person_rounded,
                                        size: 20,
                                        color: theme.colorScheme.primary,
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            const Text(
                                              'DEINE SCHÄTZUNG',
                                              style: TextStyle(
                                                fontSize: 10.5,
                                                letterSpacing: 0.9,
                                                fontWeight: FontWeight.w700,
                                                color: Colors.black54,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              myAnswer != null
                                                  ? myAnswer.formattedAnswer(q)
                                                  : 'Du hast diesmal nicht getippt',
                                              style: const TextStyle(
                                                fontSize: 17,
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            )
                          : const SizedBox.shrink(),
                    ),

                    // STEP 2: Correct solution
                    AnimatedSize(
                      duration: const Duration(milliseconds: 340),
                      curve: Curves.easeOutCubic,
                      child: _step >= 2
                          ? Padding(
                              padding: const EdgeInsets.only(top: 14),
                              child: _FadeSlideIn(
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    _buildSolutionCard(q, isExactHit),
                                    if (q.resolutionNote != null &&
                                        q.resolutionNote!.isNotEmpty) ...[
                                      const SizedBox(height: 10),
                                      Container(
                                        padding: const EdgeInsets.all(12),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFF8FAFC),
                                          borderRadius:
                                              BorderRadius.circular(12),
                                          border: Border.all(
                                            color: const Color(0xFFE2E8F0),
                                          ),
                                        ),
                                        child: Text(
                                          q.resolutionNote!,
                                          style: const TextStyle(
                                            fontSize: 12.5,
                                            color: Colors.black87,
                                            height: 1.35,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            )
                          : const SizedBox.shrink(),
                    ),

                    // STEP 3: Points badge & full ranking
                    AnimatedSize(
                      duration: const Duration(milliseconds: 360),
                      curve: Curves.easeOutCubic,
                      child: _step >= 3
                          ? Padding(
                              padding: const EdgeInsets.only(top: 16),
                              child: _FadeSlideIn(
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    if (myPoints != null)
                                      Center(
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 18,
                                            vertical: 9,
                                          ),
                                          decoration: BoxDecoration(
                                            gradient: LinearGradient(
                                              colors: isExactHit
                                                  ? const [
                                                      Color(0xFFF59E0B),
                                                      Color(0xFFEA580C),
                                                    ]
                                                  : myPoints > 0
                                                      ? const [
                                                          Color(0xFF10B981),
                                                          Color(0xFF059669),
                                                        ]
                                                      : const [
                                                          Color(0xFF64748B),
                                                          Color(0xFF475569),
                                                        ],
                                            ),
                                            borderRadius:
                                                BorderRadius.circular(99),
                                          ),
                                          child: Text(
                                            isExactHit
                                                ? '🎯 VOLLTREFFER (+10)! +$myPoints Pkt.'
                                                : isCloseHit
                                                    ? '🔥 Nah dran (+3)! +$myPoints Pkt.'
                                                    : myPoints > 0
                                                        ? '🎉 Du bekommst +$myPoints Punkte!'
                                                        : 'Leider 0 Punkte diesmal',
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontWeight: FontWeight.w800,
                                              fontSize: 14.5,
                                            ),
                                          ),
                                        ),
                                      ),
                                    if (_sortedAnswers.isNotEmpty) ...[
                                      const SizedBox(height: 16),
                                      const Text(
                                        'Ergebnisse der Runde',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 13.5,
                                          color: Colors.black54,
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      ...List.generate(
                                        _sortedAnswers.length,
                                        (index) {
                                          final ans = _sortedAnswers[index];
                                          final pts = ans.pointsEarned ??
                                              q.pointsAwarded[ans.uid] ??
                                              0;
                                          final isMe =
                                              ans.uid == widget.currentUid;
                                          final medal = switch (index) {
                                            0 => '👑',
                                            1 => '🥈',
                                            2 => '🥉',
                                            _ => '${index + 1}.',
                                          };

                                          return Container(
                                            margin:
                                                const EdgeInsets.only(bottom: 6),
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 12,
                                              vertical: 9,
                                            ),
                                            decoration: BoxDecoration(
                                              color: isMe
                                                  ? theme
                                                      .colorScheme
                                                      .primaryContainer
                                                      .withValues(alpha: 0.55)
                                                  : const Color(0xFFF8FAFC),
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                              border: isMe
                                                  ? Border.all(
                                                      color: theme
                                                          .colorScheme.primary
                                                          .withValues(
                                                              alpha: 0.45),
                                                    )
                                                  : null,
                                            ),
                                            child: Row(
                                              children: [
                                                SizedBox(
                                                  width: 26,
                                                  child: Text(
                                                    medal,
                                                    textAlign: TextAlign.center,
                                                    style: const TextStyle(
                                                        fontSize: 15),
                                                  ),
                                                ),
                                                const SizedBox(width: 6),
                                                Expanded(
                                                  child: Text(
                                                    isMe
                                                        ? '${ans.displayName} (Du)'
                                                        : ans.displayName,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: TextStyle(
                                                      fontWeight: isMe
                                                          ? FontWeight.w800
                                                          : FontWeight.w600,
                                                      fontSize: 13.5,
                                                    ),
                                                  ),
                                                ),
                                                Text(
                                                  ans.formattedAnswer(q),
                                                  style: const TextStyle(
                                                    fontSize: 13,
                                                    color: Colors.black87,
                                                  ),
                                                ),
                                                const SizedBox(width: 10),
                                                SizedBox(
                                                  width: 54,
                                                  child: Text(
                                                    '+$pts Pkt.',
                                                    textAlign: TextAlign.right,
                                                    style: TextStyle(
                                                      fontWeight:
                                                          FontWeight.w800,
                                                      fontSize: 13,
                                                      color: pts > 0
                                                          ? const Color(
                                                              0xFF059669)
                                                          : Colors.black45,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          );
                                        },
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            )
                          : const SizedBox.shrink(),
                    ),

                    const SizedBox(height: 20),
                    FilledButton(
                      onPressed: _advance,
                      child: Text(buttonLabel),
                    ),
                    if (_step < 3) ...[
                      const SizedBox(height: 6),
                      Text(
                        'Oder einfach irgendwo tippen',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: Colors.grey.shade500,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),

            // Subtle confetti overlay on step 3
            IgnorePointer(
              child: AnimatedBuilder(
                animation: _confettiController,
                builder: (context, _) {
                  if (_confettiController.value == 0 ||
                      _confettiController.isCompleted) {
                    return const SizedBox.shrink();
                  }
                  return CustomPaint(
                    size: const Size(360, 360),
                    painter: _ConfettiPainter(
                      particles: _particles,
                      progress: _confettiController.value,
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSolutionCard(DailyQuestion q, bool isExactHit) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: LinearGradient(
          colors: isExactHit
              ? const [Color(0xFFFEF3C7), Color(0xFFFDE68A)]
              : const [Color(0xFFECFDF5), Color(0xFFD1FAE5)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(
          color: isExactHit
              ? const Color(0xFFF59E0B)
              : const Color(0xFF34D399),
          width: 1.6,
        ),
      ),
      child: Column(
        children: [
          Text(
            'RICHTIGE ANTWORT',
            style: TextStyle(
              fontSize: 11,
              letterSpacing: 1.1,
              fontWeight: FontWeight.w800,
              color: isExactHit
                  ? const Color(0xFFB45309)
                  : const Color(0xFF047857),
            ),
          ),
          const SizedBox(height: 6),
          if (q.type == QuestionType.estimation && q.correctNumber != null)
            TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0, end: q.correctNumber!),
              duration: const Duration(milliseconds: 650),
              curve: Curves.easeOutCubic,
              builder: (context, value, _) {
                final formatted =
                    q.correctNumber! == q.correctNumber!.roundToDouble()
                        ? value.round().toString()
                        : DailyQuestion.formatNumber(value);
                final text = (q.unit != null && q.unit!.trim().isNotEmpty)
                    ? '$formatted ${q.unit!.trim()}'
                    : formatted;
                return Text(
                  text,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w900,
                    color: isExactHit
                        ? const Color(0xFF92400E)
                        : const Color(0xFF065F46),
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                );
              },
            )
          else
            Text(
              q.formattedCorrectAnswer(),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w900,
                color: isExactHit
                    ? const Color(0xFF92400E)
                    : const Color(0xFF065F46),
              ),
            ),
        ],
      ),
    );
  }
}

class _FadeSlideIn extends StatelessWidget {
  const _FadeSlideIn({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) {
        return Opacity(
          opacity: value,
          child: Transform.translate(
            offset: Offset(0, (1 - value) * 12),
            child: child,
          ),
        );
      },
      child: child,
    );
  }
}

class _Particle {
  const _Particle({
    required this.vx,
    required this.vy,
    required this.size,
    required this.color,
    required this.rotationSpeed,
  });

  final double vx;
  final double vy;
  final double size;
  final Color color;
  final double rotationSpeed;
}

class _ConfettiPainter extends CustomPainter {
  const _ConfettiPainter({
    required this.particles,
    required this.progress,
  });

  final List<_Particle> particles;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height * 0.45);
    final t = progress * 1.3;
    final opacity = (1.0 - progress).clamp(0.0, 1.0);

    for (final p in particles) {
      final dx = center.dx + p.vx * t;
      final dy = center.dy + p.vy * t + 0.5 * 280 * t * t;
      final paint = Paint()..color = p.color.withValues(alpha: opacity);

      canvas.save();
      canvas.translate(dx, dy);
      canvas.rotate(p.rotationSpeed * t);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset.zero,
            width: p.size,
            height: p.size * 0.6,
          ),
          const Radius.circular(2),
        ),
        paint,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter oldDelegate) {
    return oldDelegate.progress != progress;
  }
}
