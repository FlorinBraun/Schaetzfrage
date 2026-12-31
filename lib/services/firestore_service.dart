import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import '../models/app_user.dart';
import '../models/daily_question.dart';
import '../models/question_answer.dart';
import 'scoring_service.dart';

class FirestoreService {
  FirestoreService({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  static const String usersCollection = 'schaetz_users';
  static const String questionsCollection = 'schaetz_questions';

  static String dateKeyFor(DateTime date) => DateFormat('yyyy-MM-dd').format(date);
  static String get todayDateKey => dateKeyFor(DateTime.now());

  CollectionReference<Map<String, dynamic>> get _users =>
      _firestore.collection(usersCollection);

  CollectionReference<Map<String, dynamic>> get _questions =>
      _firestore.collection(questionsCollection);

  Stream<List<AppUser>> watchUsers() {
    return _users.orderBy('totalPoints', descending: true).snapshots().map(
          (snap) => snap.docs
              .map((doc) => AppUser.fromMap(doc.id, doc.data()))
              .toList(),
        );
  }

  Stream<AppUser?> watchUser(String uid) {
    return _users.doc(uid).snapshots().map((doc) {
      final data = doc.data();
      if (!doc.exists || data == null) return null;
      return AppUser.fromMap(doc.id, data);
    });
  }

  Stream<DailyQuestion?> watchTodayQuestion() {
    return _questions.doc(todayDateKey).snapshots().map((doc) {
      final data = doc.data();
      if (!doc.exists || data == null) return null;
      return DailyQuestion.fromMap(doc.id, data);
    });
  }

  Stream<List<DailyQuestion>> watchOpenQuestions() {
    return _questions.orderBy('dateKey', descending: true).snapshots().map(
          (snap) => snap.docs
              .map((doc) => DailyQuestion.fromMap(doc.id, doc.data()))
              .where((q) => !q.isResolved)
              .toList(),
        );
  }

  Stream<List<DailyQuestion>> watchResolvedQuestions() {
    return _questions.orderBy('dateKey').snapshots().map(
          (snap) => snap.docs
              .map((doc) => DailyQuestion.fromMap(doc.id, doc.data()))
              .where((q) => q.isResolved)
              .toList(),
        );
  }

  Stream<QuestionAttempt?> watchUserAttempt(String questionId, String uid) {
    return _questions
        .doc(questionId)
        .collection('attempts')
        .doc(uid)
        .snapshots()
        .map((doc) {
      final data = doc.data();
      if (!doc.exists || data == null) return null;
      return QuestionAttempt.fromMap(doc.id, data);
    });
  }

  Stream<QuestionAnswer?> watchUserAnswer(String questionId, String uid) {
    return _questions
        .doc(questionId)
        .collection('answers')
        .doc(uid)
        .snapshots()
        .map((doc) {
      final data = doc.data();
      if (!doc.exists || data == null) return null;
      return QuestionAnswer.fromMap(doc.id, data);
    });
  }

  Stream<List<QuestionAnswer>> watchQuestionAnswers(String questionId) {
    return _questions
        .doc(questionId)
        .collection('answers')
        .snapshots()
        .map(
          (snap) => snap.docs
              .map((doc) => QuestionAnswer.fromMap(doc.id, doc.data()))
              .toList(),
        );
  }

  /// Starts the 5-minute countdown for a user once they reveal the question.
  /// Uses a transaction so reopening the app cannot reset `startedAt`.
  Future<QuestionAttempt> revealQuestion({
    required String questionId,
    required String uid,
  }) async {
    final attemptRef =
        _questions.doc(questionId).collection('attempts').doc(uid);

    return _firestore.runTransaction((tx) async {
      final snap = await tx.get(attemptRef);
      if (snap.exists && snap.data() != null) {
        return QuestionAttempt.fromMap(uid, snap.data()!);
      }
      final now = DateTime.now();
      final attempt = QuestionAttempt(uid: uid, startedAt: now);
      tx.set(attemptRef, attempt.toMap());
      return attempt;
    });
  }

  /// Submits a user's answer if the 5-minute window has not expired and no
  /// previous answer exists.
  Future<void> submitAnswer({
    required String questionId,
    required AppUser user,
    double? numericAnswer,
    int? selectedOptionIndex,
  }) async {
    final questionRef = _questions.doc(questionId);
    final attemptRef = questionRef.collection('attempts').doc(user.uid);
    final answerRef = questionRef.collection('answers').doc(user.uid);

    await _firestore.runTransaction((tx) async {
      final questionSnap = await tx.get(questionRef);
      if (!questionSnap.exists) {
        throw StateError('Frage existiert nicht mehr.');
      }
      if (questionSnap.data()?['isResolved'] == true) {
        throw StateError('Diese Frage wurde bereits aufgelöst.');
      }

      final existingAnswer = await tx.get(answerRef);
      if (existingAnswer.exists) {
        throw StateError('Du hast heute bereits geantwortet.');
      }

      final attemptSnap = await tx.get(attemptRef);
      if (attemptSnap.exists && attemptSnap.data() != null) {
        final attempt = QuestionAttempt.fromMap(user.uid, attemptSnap.data()!);
        // 10s grace period for network latency
        final deadline = attempt.expiresAt.add(const Duration(seconds: 10));
        if (DateTime.now().isAfter(deadline)) {
          throw StateError('Deine 5 Minuten sind leider abgelaufen.');
        }
      }

      final answer = QuestionAnswer(
        uid: user.uid,
        displayName: user.displayName,
        submittedAt: DateTime.now(),
        numericAnswer: numericAnswer,
        selectedOptionIndex: selectedOptionIndex,
      );
      tx.set(answerRef, answer.toMap());
    });
  }

  /// Admin: Creates today's question. Triggers Cloud Function push notification.
  Future<void> createTodayQuestion({
    required String adminUid,
    required String questionText,
    required QuestionType type,
    List<String> options = const [],
    String? unit,
  }) async {
    final dateKey = todayDateKey;
    final docRef = _questions.doc(dateKey);
    final existing = await docRef.get();
    if (existing.exists) {
      throw StateError('Für heute ($dateKey) existiert bereits eine Frage.');
    }

    final question = DailyQuestion(
      id: dateKey,
      dateKey: dateKey,
      questionText: questionText.trim(),
      type: type,
      options: options.map((o) => o.trim()).where((o) => o.isNotEmpty).toList(),
      unit: unit?.trim().isNotEmpty == true ? unit!.trim() : null,
      createdAt: DateTime.now(),
      createdBy: adminUid,
      isResolved: false,
      pointsAwarded: const {},
    );

    await docRef.set(question.toMap());
  }

  /// Admin: Resolves a question, calculates points for all participants,
  /// stores per-answer points, and increments user totalPoints atomically.
  Future<Map<String, int>> resolveQuestion({
    required DailyQuestion question,
    int? correctOptionIndex,
    double? correctNumber,
    String? resolutionNote,
  }) async {
    if (question.isResolved) {
      throw StateError('Diese Frage wurde bereits aufgelöst.');
    }

    final questionRef = _questions.doc(question.id);
    final answersSnap = await questionRef.collection('answers').get();
    final answers = answersSnap.docs
        .map((doc) => QuestionAnswer.fromMap(doc.id, doc.data()))
        .toList();

    final pointsByUid = ScoringService.calculatePoints(
      question: question,
      answers: answers,
      correctOptionIndex: correctOptionIndex,
      correctNumber: correctNumber,
    );

    final batch = _firestore.batch();

    batch.update(questionRef, {
      'isResolved': true,
      'resolvedAt': FieldValue.serverTimestamp(),
      'correctOptionIndex': correctOptionIndex,
      'correctNumber': correctNumber,
      'resolutionNote':
          resolutionNote?.trim().isNotEmpty == true ? resolutionNote!.trim() : null,
      'pointsAwarded': pointsByUid,
    });

    for (final entry in pointsByUid.entries) {
      final uid = entry.key;
      final points = entry.value;

      batch.update(
        questionRef.collection('answers').doc(uid),
        {'pointsEarned': points},
      );

      if (points != 0) {
        batch.update(
          _users.doc(uid),
          {'totalPoints': FieldValue.increment(points)},
        );
      }
    }

    await batch.commit();
    return pointsByUid;
  }

  Future<void> markResolvedQuestionSeen({
    required String uid,
    required String questionId,
  }) {
    return _users.doc(uid).update({
      'seenResolvedIds': FieldValue.arrayUnion([questionId]),
    });
  }

  Future<List<QuestionAnswer>> fetchQuestionAnswers(String questionId) async {
    final snap = await _questions.doc(questionId).collection('answers').get();
    return snap.docs
        .map((doc) => QuestionAnswer.fromMap(doc.id, doc.data()))
        .toList();
  }

  /// Admin helper: Seeds 3 already-resolved, unseen questions from the past
  /// 3 days with realistic guesses for the admin and 3 demo friends.
  Future<void> seedUnseenResolvedTestQuestions(AppUser admin) async {
    final now = DateTime.now();
    final day3 = now.subtract(const Duration(days: 3));
    final day2 = now.subtract(const Duration(days: 2));
    final day1 = now.subtract(const Duration(days: 1));

    final key3 = dateKeyFor(day3);
    final key2 = dateKeyFor(day2);
    final key1 = dateKeyFor(day1);

    final demoUsers = [
      (uid: 'demo_alex', name: 'Alex', colorIndex: 1),
      (uid: 'demo_mira', name: 'Mira', colorIndex: 2),
      (uid: 'demo_jonas', name: 'Jonas', colorIndex: 3),
    ];

    final specs = [
      (
        date: day3,
        key: key3,
        question: DailyQuestion(
          id: key3,
          dateKey: key3,
          questionText: 'Wie lang ist die Chinesische Mauer insgesamt?',
          type: QuestionType.estimation,
          options: const [],
          unit: 'km',
          createdAt: day3,
          createdBy: admin.uid,
          isResolved: true,
          resolvedAt: day3.add(const Duration(hours: 10)),
          correctNumber: 21196,
          resolutionNote:
              'Inklusive aller Nebenmauern, Türme und Gräben — offiziell vermessen 2012.',
          pointsAwarded: const {},
        ),
        answers: [
          QuestionAnswer(uid: admin.uid, displayName: admin.displayName, submittedAt: day3, numericAnswer: 18500),
          QuestionAnswer(uid: 'demo_alex', displayName: 'Alex', submittedAt: day3, numericAnswer: 8800),
          QuestionAnswer(uid: 'demo_mira', displayName: 'Mira', submittedAt: day3, numericAnswer: 20400),
          QuestionAnswer(uid: 'demo_jonas', displayName: 'Jonas', submittedAt: day3, numericAnswer: 15000),
        ],
      ),
      (
        date: day2,
        key: key2,
        question: DailyQuestion(
          id: key2,
          dateKey: key2,
          questionText: 'Welches Land hat die meisten natürlichen Seen der Welt?',
          type: QuestionType.multipleChoice,
          options: const ['Finnland', 'Kanada', 'Russland'],
          createdAt: day2,
          createdBy: admin.uid,
          isResolved: true,
          resolvedAt: day2.add(const Duration(hours: 10)),
          correctOptionIndex: 1,
          resolutionNote:
              'Über die Hälfte aller natürlichen Seen weltweit liegt in Kanada (über 879.000!).',
          pointsAwarded: const {},
        ),
        answers: [
          QuestionAnswer(uid: admin.uid, displayName: admin.displayName, submittedAt: day2, selectedOptionIndex: 1),
          QuestionAnswer(uid: 'demo_alex', displayName: 'Alex', submittedAt: day2, selectedOptionIndex: 0),
          QuestionAnswer(uid: 'demo_mira', displayName: 'Mira', submittedAt: day2, selectedOptionIndex: 1),
          QuestionAnswer(uid: 'demo_jonas', displayName: 'Jonas', submittedAt: day2, selectedOptionIndex: 2),
        ],
      ),
      (
        date: day1,
        key: key1,
        question: DailyQuestion(
          id: key1,
          dateKey: key1,
          questionText: 'Wie viele Treppenstufen hat der Eiffelturm bis zur Spitze?',
          type: QuestionType.estimation,
          options: const [],
          unit: 'Stufen',
          createdAt: day1,
          createdBy: admin.uid,
          isResolved: true,
          resolvedAt: day1.add(const Duration(hours: 10)),
          correctNumber: 1665,
          resolutionNote:
              'Für Besucher sind allerdings nur die ersten 674 Stufen bis zur 2. Etage freigegeben.',
          pointsAwarded: const {},
        ),
        answers: [
          QuestionAnswer(uid: admin.uid, displayName: admin.displayName, submittedAt: day1, numericAnswer: 1665),
          QuestionAnswer(uid: 'demo_alex', displayName: 'Alex', submittedAt: day1, numericAnswer: 1450),
          QuestionAnswer(uid: 'demo_mira', displayName: 'Mira', submittedAt: day1, numericAnswer: 1680),
          QuestionAnswer(uid: 'demo_jonas', displayName: 'Jonas', submittedAt: day1, numericAnswer: 1920),
        ],
      ),
    ];

    final totals = <String, int>{
      admin.uid: 0,
      'demo_alex': 0,
      'demo_mira': 0,
      'demo_jonas': 0,
    };

    final batch = _firestore.batch();

    for (final spec in specs) {
      final pts = ScoringService.calculatePoints(
        question: spec.question,
        answers: spec.answers,
        correctNumber: spec.question.correctNumber,
        correctOptionIndex: spec.question.correctOptionIndex,
      );

      final qRef = _questions.doc(spec.key);
      final qData = spec.question.toMap()..['pointsAwarded'] = pts;
      batch.set(qRef, qData);

      for (final ans in spec.answers) {
        final earned = pts[ans.uid] ?? 0;
        totals[ans.uid] = (totals[ans.uid] ?? 0) + earned;
        final ansData = ans.toMap()..['pointsEarned'] = earned;
        batch.set(qRef.collection('answers').doc(ans.uid), ansData);
      }
    }

    for (final u in demoUsers) {
      batch.set(
        _users.doc(u.uid),
        {
          'displayName': u.name,
          'email': '${u.uid}@demo.local',
          'isAdmin': false,
          'totalPoints': totals[u.uid] ?? 0,
          'colorIndex': u.colorIndex,
          'seenResolvedIds': <String>[],
          'createdAt': Timestamp.fromDate(day3),
        },
        SetOptions(merge: true),
      );
    }

    // Mark the 3 test questions as unseen for the admin so they appear in the
    // hidden reveal list immediately, and set admin totalPoints cleanly.
    batch.update(_users.doc(admin.uid), {
      'totalPoints': totals[admin.uid] ?? 0,
      'seenResolvedIds': FieldValue.arrayRemove([key3, key2, key1]),
    });

    await batch.commit();
  }

  /// Admin helper: Seeds an unresolved question for yesterday with sample
  /// players and answers so the resolve flow and full UI can be tested.
  Future<void> seedYesterdayTestQuestion(AppUser admin) async {
    final yesterday = DateTime.now().subtract(const Duration(days: 1));
    final dateKey = dateKeyFor(yesterday);
    final questionRef = _questions.doc(dateKey);

    final batch = _firestore.batch();

    final demoUsers = [
      (uid: 'demo_alex', name: 'Alex', colorIndex: 1, guess: 1450.0),
      (uid: 'demo_mira', name: 'Mira', colorIndex: 2, guess: 1680.0),
      (uid: 'demo_jonas', name: 'Jonas', colorIndex: 3, guess: 1920.0),
    ];

    for (final u in demoUsers) {
      batch.set(
        _users.doc(u.uid),
        {
          'displayName': u.name,
          'email': '${u.uid}@demo.local',
          'isAdmin': false,
          'totalPoints': 0,
          'colorIndex': u.colorIndex,
          'createdAt': Timestamp.fromDate(yesterday),
        },
        SetOptions(merge: true),
      );
    }

    final question = DailyQuestion(
      id: dateKey,
      dateKey: dateKey,
      questionText: 'Wie viele Treppenstufen hat der Eiffelturm bis zur Spitze?',
      type: QuestionType.estimation,
      options: const [],
      unit: 'Stufen',
      createdAt: yesterday,
      createdBy: admin.uid,
      isResolved: false,
      pointsAwarded: const {},
    );
    batch.set(questionRef, question.toMap());

    for (final u in demoUsers) {
      batch.set(
        questionRef.collection('answers').doc(u.uid),
        QuestionAnswer(
          uid: u.uid,
          displayName: u.name,
          submittedAt: yesterday.add(const Duration(hours: 2)),
          numericAnswer: u.guess,
        ).toMap(),
      );
    }

    // Also include a sample guess for the admin so they see their own points!
    batch.set(
      questionRef.collection('answers').doc(admin.uid),
      QuestionAnswer(
        uid: admin.uid,
        displayName: admin.displayName,
        submittedAt: yesterday.add(const Duration(hours: 1)),
        numericAnswer: 1650.0,
      ).toMap(),
    );

    await batch.commit();
  }
}
