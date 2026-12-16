# Firebase Local Emulator Suite (Auth only) — DEBUG TESTING

Project id `demo-scaim-test` starts with `demo-`, so the emulator never touches
any real Firebase project. Fake accounts only.

    cd firebase_emulator
    npx firebase-tools emulators:start --only auth --project demo-scaim-test

Android emulator reaches it at http://10.0.2.2:9099. The app uses it only when
built in debug with `--dart-define=AUTH_EMULATOR=true` (see lib/main.dart);
release builds can never use it.
