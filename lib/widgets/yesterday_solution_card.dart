import 'package:flutter/material.dart';
import '../models/daily_question.dart';
import '../models/question_answer.dart';
import '../services/firestore_service.dart';

class YesterdaySolutionCard extends StatelessWidget {
  const YesterdaySolutionCard({
    super.key,
    required this.question,
    required this.currentUid,
    required this.firestoreService,
  });

  final DailyQuestion? question;
  final String currentUid;
  final FirestoreService firestoreService;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final q = question;
    if (q == null) {
      return const SizedBox.shrink();
    }

    final isToday = q.dateKey == FirestoreService.todayDateKey;
    final formattedDate = q.dateKey.length >= 10
        ? '${q.dateKey.substring(8, 10)}.${q.dateKey.substring(5, 7)}.${q.dateKey.substring(0, 4)}'
        : q.dateKey;

    final myPoints = q.pointsAwarded[currentUid];

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Text(
                  isToday ? 'Heutige Lösung' : 'Lösung von gestern',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    formattedDate,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Colors.black54,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              q.questionText,
              style: theme.textTheme.bodyLarge?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFECFDF5),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFA7F3D0)),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.verified_rounded,
                    color: Color(0xFF059669),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Richtige Antwort',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF047857),
                          ),
                        ),
                        Text(
                          q.formattedCorrectAnswer(),
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF065F46),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (myPoints != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF059669),
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        '+$myPoints Pkt.',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (q.resolutionNote != null && q.resolutionNote!.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                q.resolutionNote!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: Colors.black87,
                  height: 1.35,
                ),
              ),
            ],
            const SizedBox(height: 12),
            StreamBuilder<List<QuestionAnswer>>(
              stream: firestoreService.watchQuestionAnswers(q.id),
              builder: (context, snapshot) {
                final answers = snapshot.data ?? const [];
                if (answers.isEmpty) {
                  return const Text(
                    'Keine Antworten abgegeben.',
                    style: TextStyle(fontSize: 12.5, color: Colors.black45),
                  );
                }

                final sorted = [...answers]
                  ..sort((a, b) {
                    final ptsA = a.pointsEarned ?? q.pointsAwarded[a.uid] ?? 0;
                    final ptsB = b.pointsEarned ?? q.pointsAwarded[b.uid] ?? 0;
                    return ptsB.compareTo(ptsA);
                  });

                return ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  childrenPadding: const EdgeInsets.only(top: 4),
                  shape: const Border(),
                  title: Text(
                    'Alle Tipps ansehen (${sorted.length})',
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  children: sorted.map((ans) {
                    final pts = ans.pointsEarned ?? q.pointsAwarded[ans.uid] ?? 0;
                    final isMe = ans.uid == currentUid;
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              isMe ? '${ans.displayName} (Du)' : ans.displayName,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight:
                                    isMe ? FontWeight.w700 : FontWeight.w500,
                              ),
                            ),
                          ),
                          Text(
                            ans.formattedAnswer(q),
                            style: const TextStyle(
                              fontSize: 13.5,
                              color: Colors.black87,
                            ),
                          ),
                          const SizedBox(width: 12),
                          SizedBox(
                            width: 56,
                            child: Text(
                              '+$pts Pkt.',
                              textAlign: TextAlign.right,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: pts > 0
                                    ? const Color(0xFF059669)
                                    : Colors.black45,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
