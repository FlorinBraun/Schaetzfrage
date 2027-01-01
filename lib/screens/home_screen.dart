import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../models/app_user.dart';
import '../models/daily_question.dart';
import '../models/question_answer.dart';
import '../services/auth_service.dart';
import '../services/firestore_service.dart';
import '../services/notification_service.dart';
import '../widgets/admin_bottom_sheet.dart';
import '../widgets/score_pager_card.dart';
import '../widgets/today_question_card.dart';
import '../widgets/unseen_resolutions_list.dart';
import '../widgets/yesterday_solution_card.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.firebaseUser,
    required this.authService,
    required this.firestoreService,
  });

  final User firebaseUser;
  final AuthService authService;
  final FirestoreService firestoreService;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool? _lastScheduledReminderState;

  @override
  void initState() {
    super.initState();
    _initUserAndNotifications();
  }

  Future<void> _initUserAndNotifications() async {
    await widget.authService.ensureUserProfile(widget.firebaseUser);
    await NotificationService.instance.initialize(
      onToken: (token) => widget.authService.updateFcmToken(
        widget.firebaseUser.uid,
        token,
      ),
    );
  }

  void _syncReminderIfNeeded(bool hasOpenUnansweredQuestionToday) {
    if (_lastScheduledReminderState == hasOpenUnansweredQuestionToday) return;
    _lastScheduledReminderState = hasOpenUnansweredQuestionToday;
    NotificationService.instance.syncEveningReminder(
      hasOpenUnansweredQuestionToday: hasOpenUnansweredQuestionToday,
    );
  }

  Future<void> _editDisplayName(AppUser currentUser) async {
    final controller = TextEditingController(text: currentUser.displayName);
    String? errorText;

    final newName = await showDialog<String>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Anzeigename'),
          content: TextField(
            controller: controller,
            autofocus: true,
            maxLength: 24,
            textInputAction: TextInputAction.done,
            decoration: InputDecoration(
              labelText: 'Dein Name in der Challenge',
              errorText: errorText,
            ),
            onSubmitted: (_) {
              final trimmed = controller.text.trim();
              if (trimmed.length < 2) {
                setDialogState(() => errorText = 'Mindestens 2 Zeichen');
              } else {
                Navigator.of(context).pop(trimmed);
              }
            },
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Abbrechen'),
            ),
            FilledButton(
              onPressed: () {
                final trimmed = controller.text.trim();
                if (trimmed.length < 2) {
                  setDialogState(() => errorText = 'Mindestens 2 Zeichen');
                } else {
                  Navigator.of(context).pop(trimmed);
                }
              },
              child: const Text('Speichern'),
            ),
          ],
        ),
      ),
    );

    controller.dispose();
    if (newName == null || newName == currentUser.displayName) return;

    try {
      await widget.authService.updateDisplayName(
        uid: currentUser.uid,
        displayName: newName,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Anzeigename geändert zu „$newName“')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Fehler beim Speichern: $e')),
        );
      }
    }
  }

  Future<void> _confirmSignOut() async {
    final shouldSignOut = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Abmelden?'),
        content: const Text('Möchtest du dich wirklich abmelden?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Abbrechen'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Abmelden'),
          ),
        ],
      ),
    );
    if (shouldSignOut == true) {
      await widget.authService.signOut();
    }
  }

  void _openAdminSheet(
    AppUser currentUser,
    DailyQuestion? todayQuestion,
    List<DailyQuestion> openQuestions,
  ) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => AdminBottomSheet(
        adminUser: currentUser,
        todayQuestion: todayQuestion,
        openQuestions: openQuestions,
        firestoreService: widget.firestoreService,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final uid = widget.firebaseUser.uid;

    return StreamBuilder<AppUser?>(
      stream: widget.firestoreService.watchUser(uid),
      builder: (context, userSnap) {
        final currentUser = userSnap.data;

        return StreamBuilder<List<AppUser>>(
          stream: widget.firestoreService.watchUsers(),
          builder: (context, usersSnap) {
            final users = usersSnap.data ?? const <AppUser>[];

            return StreamBuilder<DailyQuestion?>(
              stream: widget.firestoreService.watchTodayQuestion(),
              builder: (context, todaySnap) {
                final todayQuestion = todaySnap.data;

                return StreamBuilder<List<DailyQuestion>>(
                  stream: widget.firestoreService.watchOpenQuestions(),
                  builder: (context, openSnap) {
                    final openQuestions =
                        openSnap.data ?? const <DailyQuestion>[];

                    return StreamBuilder<List<DailyQuestion>>(
                      stream: widget.firestoreService.watchResolvedQuestions(),
                      builder: (context, resolvedSnap) {
                        final resolvedQuestions =
                            resolvedSnap.data ?? const <DailyQuestion>[];
                        final seenSet =
                            currentUser?.seenResolvedIds.toSet() ?? const <String>{};
                        final unseenResolved = resolvedQuestions
                            .where((q) => !seenSet.contains(q.id))
                            .toList();
                        final seenResolved = resolvedQuestions
                            .where((q) => seenSet.contains(q.id))
                            .toList();
                        final latestSeenResolved = seenResolved.isNotEmpty
                            ? seenResolved.last
                            : null;

                        return Scaffold(
                          appBar: AppBar(
                            title: const Text(
                              'Schätzfrage',
                              style: TextStyle(fontWeight: FontWeight.w800),
                            ),
                            actions: [
                              if (currentUser != null)
                                Padding(
                                  padding: const EdgeInsets.only(right: 2),
                                  child: TextButton.icon(
                                    style: TextButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 6,
                                      ),
                                      minimumSize: Size.zero,
                                      tapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap,
                                    ),
                                    onPressed: () =>
                                        _editDisplayName(currentUser),
                                    icon: const Icon(
                                      Icons.person_outline_rounded,
                                      size: 18,
                                    ),
                                    label: ConstrainedBox(
                                      constraints:
                                          const BoxConstraints(maxWidth: 100),
                                      child: Text(
                                        currentUser.displayName,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              if (currentUser != null && currentUser.isAdmin)
                                IconButton(
                                  tooltip: 'Admin: Frage erstellen / auflösen',
                                  icon: const Icon(
                                    Icons.admin_panel_settings_outlined,
                                  ),
                                  onPressed: () => _openAdminSheet(
                                    currentUser,
                                    todayQuestion,
                                    openQuestions,
                                  ),
                                ),
                              IconButton(
                                tooltip: 'Abmelden',
                                icon: const Icon(Icons.logout_rounded),
                                onPressed: _confirmSignOut,
                              ),
                            ],
                          ),
                          body: currentUser == null
                              ? const Center(child: CircularProgressIndicator())
                              : _TodayQuestionStreams(
                                  todayQuestion: todayQuestion,
                                  currentUser: currentUser,
                                  firestoreService: widget.firestoreService,
                                  onReminderStateChanged: _syncReminderIfNeeded,
                                  builder: (context, attempt, answer) {
                                    return SingleChildScrollView(
                                      padding: const EdgeInsets.fromLTRB(
                                        16,
                                        4,
                                        16,
                                        28,
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          ScorePagerCard(
                                            users: users,
                                            resolvedQuestions:
                                                resolvedQuestions,
                                            currentUid: uid,
                                          ),
                                          const SizedBox(height: 14),
                                          TodayQuestionCard(
                                            question: todayQuestion,
                                            attempt: attempt,
                                            answer: answer,
                                            currentUser: currentUser,
                                            firestoreService:
                                                widget.firestoreService,
                                          ),
                                          if (unseenResolved.isNotEmpty) ...[
                                            const SizedBox(height: 14),
                                            UnseenResolutionsList(
                                              unseenQuestions: unseenResolved,
                                              currentUid: uid,
                                              firestoreService:
                                                  widget.firestoreService,
                                            ),
                                          ],
                                          if (latestSeenResolved != null) ...[
                                            const SizedBox(height: 14),
                                            YesterdaySolutionCard(
                                              question: latestSeenResolved,
                                              currentUid: uid,
                                              firestoreService:
                                                  widget.firestoreService,
                                            ),
                                          ],
                                        ],
                                      ),
                                    );
                                  },
                                ),
                        );
                      },
                    );
                  },
                );
              },
            );
          },
        );
      },
    );
  }
}

class _TodayQuestionStreams extends StatelessWidget {
  const _TodayQuestionStreams({
    required this.todayQuestion,
    required this.currentUser,
    required this.firestoreService,
    required this.onReminderStateChanged,
    required this.builder,
  });

  final DailyQuestion? todayQuestion;
  final AppUser currentUser;
  final FirestoreService firestoreService;
  final void Function(bool hasOpenUnansweredQuestionToday)
      onReminderStateChanged;
  final Widget Function(
    BuildContext context,
    QuestionAttempt? attempt,
    QuestionAnswer? answer,
  ) builder;

  @override
  Widget build(BuildContext context) {
    final q = todayQuestion;
    if (q == null || q.isResolved) {
      onReminderStateChanged(false);
      return builder(context, null, null);
    }

    return StreamBuilder<QuestionAttempt?>(
      stream: firestoreService.watchUserAttempt(q.id, currentUser.uid),
      builder: (context, attemptSnap) {
        return StreamBuilder<QuestionAnswer?>(
          stream: firestoreService.watchUserAnswer(q.id, currentUser.uid),
          builder: (context, answerSnap) {
            final answer = answerSnap.data;
            final hasOpenUnanswered = !q.isResolved && answer == null;
            onReminderStateChanged(hasOpenUnanswered);
            return builder(context, attemptSnap.data, answer);
          },
        );
      },
    );
  }
}
