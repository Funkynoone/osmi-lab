# Osmi Lab guest app

A Flutter tablet app (landscape, Android) that each guest uses during the workshop. It walks them through smelling and rating the 20 materials, an accord quiz, colour associations and building a formula on a shared base, while the host follows along live.

## The guest journey

1. **Splash and welcome**: the guest types their name, which creates a session in Firestore.
2. **Materials**: a grid of the 20 workshop materials. For each one the guest picks scent categories (citrus, floral, woody and so on) and gives a one to three star rating.
3. **Results**: how their answers compare with the reference answers.
4. **Accords**: a short quiz matching four accords (for example wild strawberry, pineapple) to images.
5. **Colour association**: the guest picks a colour for each of four materials with a colour wheel and a brightness slider.
6. **Formula builder**: the guest sees the base formula. The host adds and removes materials from another device and the guest's screen updates live.
7. **Naming and summary**: the guest names the perfume, sees the final formula with dilutions and percentages, and asks for it by email.

## How it works

- State lives in `provider`; all sharing between devices goes through Cloud Firestore (`sessions` collection, one document per guest).
- Writes go through a small queue (`lib/utils/reliable_writer.dart`) that tracks pending writes per field, and the screens show save indicators.
- The app does not send email. It writes a request onto the session and the Apps Script in [`../apps-script`](../apps-script) sends it.
- The host side exists in the app as a hidden screen set (`lib/screens/master/`), but in practice the host uses [`../web/osmi_master.html`](../web/osmi_master.html).

## Folder layout

| Path | What |
|---|---|
| `lib/models/session_data.dart` | The 20 materials, categories, accords, dilutions and the base formula |
| `lib/screens/` | One file per screen |
| `lib/utils/session_manager.dart` | All Firestore reads and writes |
| `lib/theme/app_theme.dart` | Colours, text styles, page transitions |
| `test/` | Dart tests, including parity checks with the email script |

## Running it

You need the Flutter SDK and your own Firebase project.

1. Create a Firebase project with Cloud Firestore.
2. Register an Android app in it and download `google-services.json` into `android/app/`. This file is ignored by Git on purpose.
3. Then:

```bash
flutter pub get
flutter run            # on a connected tablet or emulator
flutter build apk --release
```

## Known loose ends

- `pubspec.yaml` still lists the `mailer` package from the time when the app sent email itself. It is no longer used and can be removed.
- Firestore security rules are not part of this repository. Set them so that only your devices can read and write sessions.
- The Dart tests were not run as part of preparing this repository; the Node tests were.
