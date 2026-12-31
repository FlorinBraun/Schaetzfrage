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
    with TickerProviderStateMixin {
  late final AnimationController _sequenceController;
  late final AnimationController _confettiController;
  bool _triggeredRevealHaptic = false;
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
      final speed = 45 + rng.nextDouble() * 95;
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

    _sequenceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..addListener(() {
        if (!_triggeredRevealHaptic && _sequenceController.value >= 0.30) {
          _triggeredRevealHaptic = true;
          HapticFeedback.lightImpact();
          _confettiController.forward(from: 0);
        }
      });

    _sequenceController.forward();
  }

  @override
  void dispose() {
    _sequenceController.dispose();
    _confettiController.dispose();
    super.dispose();
  }

  void _skipAnimation() {
    if (_sequenceController.value < 0.99) {
      _sequenceController.value = 1.0;
      if (!_triggeredRevealHaptic) {
        _triggeredRevealHaptic = true;
        _confettiController.forward(from: 0);
      }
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

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: GestureDetector(
        onTap: _skipAnimation,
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
                    color: Colors.black.withValues(alpha: 0.25),
                    blurRadius: 32,
                    offset: const Offset(0, 14),
                  ),
                ],
              ),
              child: AnimatedBuilder(
                animation: _sequenceController,
                builder: (context, _) {
                  final t = _sequenceController.value;

                  // Smooth 3D flip from t=0.14 to t=0.38 (no shaking)
                  final flipProgress = ((t - 0.14) / 0.24).clamp(0.0, 1.0);
                  final flipCurve = Curves.easeInOutCubic.transform(flipProgress);
                  final angle = flipCurve * math.pi;
                  final showFront = angle >= math.pi / 2;

                  // Smooth count-up for numeric estimation (t=0.28..0.56)
                  final countProgress = Curves.easeOutCubic.transform(
                    ((t - 0.28) / 0.28).clamp(0.0, 1.0),
                  );

                  // Gentle fade & scale for points badge (t=0.52..0.72)
                  final badgeProgress = Curves.easeOutCubic.transform(
                    ((t - 0.52) / 0.20).clamp(0.0, 1.0),
                  );

                  return SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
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
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(Icons.close_rounded),
                              onPressed: () => Navigator.of(context).pop(),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          q.questionText,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            height: 1.3,
                          ),
                        ),
                        if (myAnswer != null) ...[
                          const SizedBox(height: 8),
                          Text(
                            'Dein Tipp: ${myAnswer.formattedAnswer(q)}',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: Colors.black54,
                            ),
                          ),
                        ],
                        const SizedBox(height: 16),

                        // 3D Flip Card: ??? -> Revealed Answer
                        Transform(
                          alignment: Alignment.center,
                          transform: Matrix4.identity()
                            ..setEntry(3, 2, 0.0012)
                            ..rotateY(angle),
                          child: showFront
                              ? Transform(
                                  alignment: Alignment.center,
                                  transform: Matrix4.identity()
                                    ..rotateY(math.pi),
                                  child: _buildRevealedCard(
                                    q,
                                    countProgress,
                                    isExactHit,
                                  ),
                                )
                              : _buildHiddenBackCard(theme),
                        ),

                        // Your earned points gentle fade-in badge
                        if (myPoints != null && t >= 0.52) ...[
                          const SizedBox(height: 14),
                          Opacity(
                            opacity: badgeProgress,
                            child: Transform.scale(
                              scale: 0.92 + (0.08 * badgeProgress),
                              child: Center(
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 18,
                                  vertical: 8,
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
                                  borderRadius: BorderRadius.circular(99),
                                  boxShadow: [
                                    BoxShadow(
                                      color: (isExactHit
                                              ? const Color(0xFFF59E0B)
                                              : const Color(0xFF10B981))
                                          .withValues(alpha: 0.35),
                                      blurRadius: 14,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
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
                            ),
                          ),
                        ],

                        // Fun fact / note
                        if (q.resolutionNote != null &&
                            q.resolutionNote!.isNotEmpty &&
                            t >= 0.62) ...[
                          const SizedBox(height: 12),
                          Opacity(
                            opacity: ((t - 0.62) / 0.15).clamp(0.0, 1.0),
                            child: Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF8FAFC),
                                borderRadius: BorderRadius.circular(12),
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
                          ),
                        ],

                        // Staggered ranking list
                        if (_sortedAnswers.isNotEmpty && t >= 0.64) ...[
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
                          ...List.generate(_sortedAnswers.length, (index) {
                            final ans = _sortedAnswers[index];
                            final pts = ans.pointsEarned ??
                                q.pointsAwarded[ans.uid] ??
                                0;
                            final isMe = ans.uid == widget.currentUid;
                            final start = 0.65 + (index * 0.06);
                            final itemProgress = Curves.easeOutCubic.transform(
                              ((t - start) / 0.14).clamp(0.0, 1.0),
                            );
                            final medal = switch (index) {
                              0 => '👑',
                              1 => '🥈',
                              2 => '🥉',
                              _ => '${index + 1}.',
                            };

                            return Opacity(
                              opacity: itemProgress,
                              child: Transform.translate(
                                offset: Offset(0, (1 - itemProgress) * 18),
                                child: Container(
                                  margin: const EdgeInsets.only(bottom: 6),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 9,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isMe
                                        ? theme.colorScheme.primaryContainer
                                            .withValues(alpha: 0.55)
                                        : const Color(0xFFF8FAFC),
                                    borderRadius: BorderRadius.circular(12),
                                    border: isMe
                                        ? Border.all(
                                            color: theme.colorScheme.primary
                                                .withValues(alpha: 0.5),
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
                                          style: const TextStyle(fontSize: 15),
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          isMe
                                              ? '${ans.displayName} (Du)'
                                              : ans.displayName,
                                          overflow: TextOverflow.ellipsis,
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
                                            fontWeight: FontWeight.w800,
                                            fontSize: 13,
                                            color: pts > 0
                                                ? const Color(0xFF059669)
                                                : Colors.black45,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          }),
                        ],

                        const SizedBox(height: 16),
                        FilledButton(
                          onPressed: () => Navigator.of(context).pop(),
                          child: Text(t < 0.85 ? 'Überspringen / Weiter' : 'Weiter'),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),

            // Confetti particle overlay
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

  Widget _buildHiddenBackCard(ThemeData theme) {
    return Container(
      height: 112,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(
          colors: [
            theme.colorScheme.primary,
            const Color(0xFF7C3AED),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: const Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.auto_awesome_rounded, color: Colors.amberAccent, size: 30),
          SizedBox(height: 6),
          Text(
            'Lösung wird enthüllt...',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
              fontSize: 16,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRevealedCard(
    DailyQuestion q,
    double countProgress,
    bool isExactHit,
  ) {
    String displayAnswer;
    if (q.type == QuestionType.estimation && q.correctNumber != null) {
      final animatedValue = q.correctNumber! * countProgress;
      final formatted = q.correctNumber! == q.correctNumber!.roundToDouble()
          ? animatedValue.round().toString()
          : DailyQuestion.formatNumber(animatedValue);
      displayAnswer = (q.unit != null && q.unit!.trim().isNotEmpty)
          ? '$formatted ${q.unit!.trim()}'
          : formatted;
    } else {
      displayAnswer = q.formattedCorrectAnswer();
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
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
          width: 1.8,
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            'RICHTIGE ANTWORT',
            style: TextStyle(
              fontSize: 11,
              letterSpacing: 1.2,
              fontWeight: FontWeight.w800,
              color: isExactHit
                  ? const Color(0xFFB45309)
                  : const Color(0xFF047857),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            displayAnswer,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w900,
              color: isExactHit
                  ? const Color(0xFF92400E)
                  : const Color(0xFF065F46),
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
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
    final center = Offset(size.width / 2, size.height * 0.35);
    final t = progress * 1.4;
    final opacity = (1.0 - progress).clamp(0.0, 1.0);

    for (final p in particles) {
      final dx = center.dx + p.vx * t;
      final dy = center.dy + p.vy * t + 0.5 * 320 * t * t;
      final paint = Paint()..color = p.color.withValues(alpha: opacity);

      canvas.save();
      canvas.translate(dx, dy);
      canvas.rotate(p.rotationSpeed * t);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset.zero, width: p.size, height: p.size * 0.6),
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
