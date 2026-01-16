# Session Prep

Flutter session preparation app that collects a user name, stores it in Firebase Realtime
Database, and serves a random set of multiple-choice questions from a local
JSON asset.

## Features
- Name entry with server-side persistence
- Recent users list (last 20)
- Random batch of 30 questions per session
- Answer checking and score tracking

## Tech Stack
- Flutter + Material 3
- Dart
- HTTP (REST) calls to Firebase Realtime Database
- Local JSON asset for questions

## Project Structure
- lib/main.dart - UI and quiz logic
- lib/firebase_config.dart - Local Firebase configuration (gitignored)
- assets/PM06_questions_with_answers.json - Question bank
- android/, ios/, web/, macos/, windows/, linux/ - Flutter platform folders

## Setup
1. Install Flutter (SDK >= 3.11.0-270.0.dev).
2. Run `flutter pub get`.
3. Create `lib/firebase_config.dart`:

```dart
class FirebaseConfig {
  static const String dataBaseUrl =
      'https://YOUR_PROJECT_ID-default-rtdb.asia-southeast1.firebasedatabase.app';
}
```

Notes:
- Use the base database URL without a trailing slash.
- `lib/firebase_config.dart` is listed in `.gitignore` so it stays local.

## Firebase Data Shape
User registration writes to `users`:

```
users
  <autoId>:
    name: "Alice"
    timestamp: 1700000000000
```

Recent users are fetched with `orderBy=timestamp` and `limitToLast=20`.

## Questions Asset Format
The quiz loads `assets/PM06_questions_with_answers.json` with this structure:

```
{
  "questions": [
    {
      "id": 1,
      "section": "X.Y",
      "question": "Question text",
      "options": { "A": "...", "B": "...", "C": "...", "D": "..." },
      "answer": "A",
      "answer_text": "Full answer text"
    }
  ]
}
```

Only questions with non-empty options are used. A random set of 30 questions is
selected each run.

## Run
- `flutter run`
- `flutter run -d chrome` (web)

## Build
- `flutter build apk`
- `flutter build web`

## Troubleshooting
- "Failed to load users" usually means network or Firebase rules block access.
- "Failed to save your name" means the write failed.
- Ensure Firebase rules allow read/write to `/users` and consider adding an
  index on `timestamp` for large datasets.
