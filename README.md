# Schätzfrage App (Flutter + Firebase)

Simple One-Page-Challenge-App für iOS & Android mit dem Firebase-Projekt **Competition Tracker** (`competition-tracker-7260c`).

## Features
- **Login & Multi-User** via Firebase Auth (`schaetz_users` in Firestore — sauber getrennt von `abnehm_challenge`). Der allererste registrierte Account wird automatisch Admin (`isAdmin: true`).
- **One-Page UI**:
  - **Swipebarer Pager** zwischen **Punkteverlauf-Graph** (`fl_chart`) und **Ranglisten-Tabelle**
  - **Heutige Frage (verdeckt)**: Beim Aufdecken startet ein manipulierungsgeschützter **5-Minuten-Timer** (`schaetz_questions/{date}/attempts/{uid}`). Unterstützt **Zahlenschätzung mit Einheit** und **Multiple Choice**.
  - **Lösung von gestern** (letzte aufgelöste Frage) inkl. eigener Punktzahl und Übersicht aller Tipps.
  - **Admin-Bottom-Sheet** (Icon oben rechts, nur für Admins): Tagesfrage erstellen & abends auflösen.
- **Punktesystem**:
  - **Zahlenschätzung (rangbasiert)**: 1. Platz **10 Pkt.**, 2. **7 Pkt.**, 3. **5 Pkt.**, 4. **3 Pkt.**, Rest **1 Pkt.** · Volltreffer **+3 Bonus** · Gleichstand bekommt dieselbe Punktzahl.
  - **Multiple Choice**: 2 Optionen **4 Pkt.**, 3 Optionen **6 Pkt.**, 4+ Optionen **8 Pkt.** (Falsch = 0 Pkt.).
- **Benachrichtigungen**:
  - Push bei neuer Tagesfrage (Cloud Function + FCM Topic `schaetz_daily_question`).
  - Erinnerung um **21:00 Uhr** wenn noch nicht beantwortet (lokal geplant + automatisch storniert nach Antwort, plus Server-Backup-Cloud-Function).

## Einrichtung (einmalig)

1. **FlutterFire konfigurieren** (erzeugt `lib/firebase_options.dart`, `google-services.json`, `GoogleService-Info.plist`):
   ```bash
   dart pub global activate flutterfire_cli
   flutterfire configure --project=competition-tracker-7260c
   ```
2. **Cloud Functions für Push-Benachrichtigungen deployen** (optional, für automatische Pushes):
   ```bash
   cd functions
   npm install
   cd ..
   firebase deploy --only functions:schaetzfrage
   ```
3. **Firestore-Regeln übernehmen**:
   Die Regeln in `firestore.rules` für `schaetz_users` und `schaetz_questions` in deine bestehenden Regeln des Projekts `competition-tracker-7260c` übernehmen (damit `abnehm_challenge`-Regeln erhalten bleiben).
4. **App starten**:
   ```bash
   flutter run
   ```
