import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import '../models/app_user.dart';
import '../models/daily_question.dart';
import '../services/scoring_service.dart';
import '../theme/app_theme.dart';

class ScorePagerCard extends StatefulWidget {
  const ScorePagerCard({
    super.key,
    required this.users,
    required this.resolvedQuestions,
    required this.currentUid,
  });

  final List<AppUser> users;
  final List<DailyQuestion> resolvedQuestions;
  final String currentUid;

  @override
  State<ScorePagerCard> createState() => _ScorePagerCardState();
}

class _ScorePagerCardState extends State<ScorePagerCard> {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _goToPage(int index) {
    _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final lastResolved = widget.resolvedQuestions.isNotEmpty
        ? widget.resolvedQuestions.last
        : null;

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Text(
                  _currentPage == 0 ? 'Punkteverlauf' : 'Rangliste',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Spacer(),
                SegmentedButton<int>(
                  showSelectedIcon: false,
                  style: ButtonStyle(
                    visualDensity: VisualDensity.compact,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  segments: const [
                    ButtonSegment(
                      value: 0,
                      icon: Icon(Icons.show_chart_rounded, size: 16),
                      label: Text('Graph', style: TextStyle(fontSize: 12)),
                    ),
                    ButtonSegment(
                      value: 1,
                      icon: Icon(Icons.leaderboard_rounded, size: 16),
                      label: Text('Tabelle', style: TextStyle(fontSize: 12)),
                    ),
                  ],
                  selected: {_currentPage},
                  onSelectionChanged: (selection) => _goToPage(selection.first),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 250,
              child: PageView(
                controller: _pageController,
                onPageChanged: (index) => setState(() => _currentPage = index),
                children: [
                  _ScoreGraphView(
                    users: widget.users,
                    resolvedQuestions: widget.resolvedQuestions,
                  ),
                  _LeaderboardTableView(
                    users: widget.users,
                    currentUid: widget.currentUid,
                    lastResolved: lastResolved,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(2, (index) {
                final active = _currentPage == index;
                return AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  width: active ? 20 : 7,
                  height: 7,
                  decoration: BoxDecoration(
                    color: active
                        ? theme.colorScheme.primary
                        : theme.colorScheme.primary.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(99),
                  ),
                );
              }),
            ),
          ],
        ),
      ),
    );
  }
}

class _ScoreGraphView extends StatelessWidget {
  const _ScoreGraphView({
    required this.users,
    required this.resolvedQuestions,
  });

  final List<AppUser> users;
  final List<DailyQuestion> resolvedQuestions;

  @override
  Widget build(BuildContext context) {
    if (users.isEmpty || resolvedQuestions.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.insights_rounded,
              size: 40,
              color: Colors.grey.shade400,
            ),
            const SizedBox(height: 8),
            Text(
              'Noch keine aufgelösten Fragen.\nDer Graph startet nach Tag 1.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
            ),
          ],
        ),
      );
    }

    final history = ScoringService.buildScoreHistory(
      users: users,
      resolvedQuestions: resolvedQuestions,
    );

    final sortedQuestions = [...resolvedQuestions]
      ..sort((a, b) => a.dateKey.compareTo(b.dateKey));

    var maxY = 10.0;
    final lineBars = <LineChartBarData>[];

    for (final user in users) {
      final points = history[user.uid] ?? const [];
      final spots = <FlSpot>[
        const FlSpot(0, 0),
        for (var i = 0; i < points.length; i++)
          FlSpot((i + 1).toDouble(), points[i].cumulativePoints.toDouble()),
      ];
      for (final s in spots) {
        if (s.y > maxY) maxY = s.y;
      }

      final color = AppTheme.colorForIndex(user.colorIndex);
      lineBars.add(
        LineChartBarData(
          spots: spots,
          isCurved: true,
          preventCurveOverShooting: true,
          color: color,
          barWidth: 2.8,
          dotData: FlDotData(show: spots.length <= 12),
          belowBarData: BarAreaData(show: false),
        ),
      );
    }

    final paddedMaxY = ((maxY / 5).ceil() * 5 + 5).toDouble();

    return Column(
      children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(right: 12, top: 8),
            child: LineChart(
              LineChartData(
                minX: 0,
                maxX: sortedQuestions.length.toDouble(),
                minY: 0,
                maxY: paddedMaxY,
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  getDrawingHorizontalLine: (_) => FlLine(
                    color: Colors.grey.withValues(alpha: 0.15),
                    strokeWidth: 1,
                  ),
                ),
                borderData: FlBorderData(show: false),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  rightTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 32,
                      getTitlesWidget: (value, _) => Text(
                        value.toInt().toString(),
                        style: TextStyle(
                          fontSize: 11,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      interval: (sortedQuestions.length / 4).ceilToDouble().clamp(1, 30),
                      getTitlesWidget: (value, _) {
                        final idx = value.toInt();
                        if (idx == 0) {
                          return Text(
                            'Start',
                            style: TextStyle(
                              fontSize: 10,
                              color: Colors.grey.shade600,
                            ),
                          );
                        }
                        if (idx >= 1 && idx <= sortedQuestions.length) {
                          final key = sortedQuestions[idx - 1].dateKey;
                          final label = key.length >= 10
                              ? '${key.substring(8, 10)}.${key.substring(5, 7)}'
                              : key;
                          return Text(
                            label,
                            style: TextStyle(
                              fontSize: 10,
                              color: Colors.grey.shade600,
                            ),
                          );
                        }
                        return const SizedBox.shrink();
                      },
                    ),
                  ),
                ),
                lineTouchData: LineTouchData(
                  touchTooltipData: LineTouchTooltipData(
                    getTooltipItems: (touchedSpots) {
                      return touchedSpots.map((spot) {
                        final user = users[spot.barIndex];
                        return LineTooltipItem(
                          '${user.displayName}: ${spot.y.toInt()} Pkt.',
                          TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                          ),
                        );
                      }).toList();
                    },
                  ),
                ),
                lineBarsData: lineBars,
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 12,
          runSpacing: 4,
          alignment: WrapAlignment.center,
          children: users.map((user) {
            final color = AppTheme.colorForIndex(user.colorIndex);
            return Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 9,
                  height: 9,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 4),
                Text(
                  user.displayName,
                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500),
                ),
              ],
            );
          }).toList(),
        ),
      ],
    );
  }
}

class _LeaderboardTableView extends StatelessWidget {
  const _LeaderboardTableView({
    required this.users,
    required this.currentUid,
    required this.lastResolved,
  });

  final List<AppUser> users;
  final String currentUid;
  final DailyQuestion? lastResolved;

  @override
  Widget build(BuildContext context) {
    if (users.isEmpty) {
      return const Center(child: Text('Noch keine Teilnehmer.'));
    }

    final sorted = [...users]
      ..sort((a, b) => b.totalPoints.compareTo(a.totalPoints));

    return ListView.separated(
      itemCount: sorted.length,
      separatorBuilder: (_, _) => Divider(
        height: 1,
        color: Colors.grey.withValues(alpha: 0.15),
      ),
      itemBuilder: (context, index) {
        final user = sorted[index];
        final isMe = user.uid == currentUid;
        final color = AppTheme.colorForIndex(user.colorIndex);
        final lastPts = lastResolved?.pointsAwarded[user.uid];

        final medal = switch (index) {
          0 => '🥇',
          1 => '🥈',
          2 => '🥉',
          _ => '${index + 1}.',
        };

        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
          decoration: BoxDecoration(
            color: isMe
                ? Theme.of(context)
                    .colorScheme
                    .primaryContainer
                    .withValues(alpha: 0.35)
                : null,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 30,
                child: Text(
                  medal,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(width: 6),
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  isMe ? '${user.displayName} (Du)' : user.displayName,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: isMe ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ),
              if (lastPts != null && lastPts > 0) ...[
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFFDCFCE7),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    '+$lastPts',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF15803D),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
              ],
              Text(
                '${user.totalPoints} Pkt.',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
