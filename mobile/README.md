# Urban AI mobile app

The Flutter app of Urban AI. It uses the same backend and accounts as the website.

It has the screens of all the roles: citizen, maintenance, admin and worker. The app opens the right ones after sign in. Workers sign in from the Admin tab, like on the website.

## Run it

Start the project with Docker first (see the main README), then:

```
flutter pub get
flutter run -d chrome
```

This opens the app in Chrome on http://localhost:5300. On an Android phone or emulator, use `flutter run`.

An Android emulator finds the server by itself. For any other server, pass its address:

```
flutter run --dart-define=API_URL=http://192.168.1.5:3000
```

## Use it on a phone

1. Set `WEB_ADDRESS=0.0.0.0` in `.env` and run `docker compose up -d`, so the phone can reach the server.
2. Build the app: `flutter build apk --release`. The file is `build/app/outputs/flutter-apk/app-release.apk`.
3. Install it on the phone. On the sign in page, open "Server address" and write the address of the computer, like `192.168.1.5:3000`. The phone and the computer have to be on the same Wi-Fi.

## Where things are

- `lib/core`: the API calls, the session, the language, the colors and the labels
- `lib/widgets`: parts used by more than one screen
- `lib/screens`: one file for each screen
