const { onDocumentCreated } = require("firebase-functions/v2/firestore");
const { onSchedule } = require("firebase-functions/v2/scheduler");
const admin = require("firebase-admin");

admin.initializeApp();

const DAILY_TOPIC = "schaetz_daily_question";

function todayBerlinDateKey() {
  const formatter = new Intl.DateTimeFormat("en-CA", {
    timeZone: "Europe/Berlin",
    year: "numeric",
    month: "2-digit",
    day: "2-digit",
  });
  return formatter.format(new Date()); // YYYY-MM-DD
}

/**
 * 1) Push-Benachrichtigung an alle Teilnehmer, sobald eine neue Tagesfrage erstellt wird.
 */
exports.notifyNewSchaetzQuestion = onDocumentCreated(
  {
    document: "schaetz_questions/{questionId}",
    region: "europe-west3",
  },
  async (event) => {
    const data = event.data?.data();
    if (!data) return;

    const isMc = data.type === "multiple_choice";
    await admin.messaging().send({
      topic: DAILY_TOPIC,
      notification: {
        title: "Neue Schätzfrage ist online!",
        body: isMc
          ? "Heute gibt es eine Multiple-Choice-Frage. Nach dem Öffnen hast du 5 Minuten Zeit!"
          : "Die heutige Schätzfrage wartet auf dich. Nach dem Öffnen hast du 5 Minuten Zeit!",
      },
      data: {
        questionId: event.params.questionId,
        type: "new_question",
      },
    });
  }
);

/**
 * 2) Tägliche Erinnerung um 21:00 Uhr (Europe/Berlin) an alle, die die heutige
 *    offene Frage noch nicht beantwortet haben.
 */
exports.remindUnansweredAt21 = onSchedule(
  {
    schedule: "0 21 * * *",
    timeZone: "Europe/Berlin",
    region: "europe-west3",
  },
  async () => {
    const db = admin.firestore();
    const todayKey = todayBerlinDateKey();
    const questionRef = db.collection("schaetz_questions").doc(todayKey);
    const questionSnap = await questionRef.get();

    if (!questionSnap.exists || questionSnap.data()?.isResolved === true) {
      return;
    }

    const [usersSnap, answersSnap] = await Promise.all([
      db.collection("schaetz_users").get(),
      questionRef.collection("answers").get(),
    ]);

    const answeredUids = new Set(answersSnap.docs.map((doc) => doc.id));
    const tokens = [];

    for (const userDoc of usersSnap.docs) {
      if (answeredUids.has(userDoc.id)) continue;
      const token = userDoc.data()?.fcmToken;
      if (typeof token === "string" && token.length > 0) {
        tokens.push(token);
      }
    }

    if (tokens.length === 0) return;

    await admin.messaging().sendEachForMulticast({
      tokens,
      notification: {
        title: "Noch nicht getippt!",
        body: "Es ist 21:00 Uhr — die heutige Schätzfrage wartet noch auf deine Antwort (5 Min. Zeit).",
      },
      data: {
        questionId: todayKey,
        type: "evening_reminder",
      },
    });
  }
);
