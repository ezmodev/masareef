# مصاريف

تطبيق ويب عربي لمتابعة مصاريف الشهر، بيتثبت على الموبايل وبيشتغل من غير نت.

- الدخل والمصاريف، والبنود اللي بتتكرر كل شهر
- ميزانية لكل بند
- الأقساط، والسلف فلوس أو دهب
- الادخار فلوس أو دهب
- تنبيهات بالمواعيد القريبة والبنود اللي عدّت الميزانية

البيانات محفوظة على جهاز المستخدم بس، ومفيش سيرفر. من الإعدادات تقدر تاخد نسخة احتياطية وترجّعها.

## Development

```
npm install
npm run dev            # local server
npm test               # calculations
npm run build          # the app, in dist/
npm run build:preview  # one HTML file with sample data, in dist-preview/
```

- `src/domain.ts`: data model and every calculation, tested in `src/domain.test.ts`
- `src/store.ts`: saving on the device, undo, damaged-data handling
- `src/screens.tsx`, `src/Entry.tsx`, `src/forms.tsx`, `src/Panels.tsx`: the interface
- `src/art.tsx`: bead strings, collar, scale and gold drawings
- `.github/workflows/deploy.yml`: tests every pull request and publishes `main`

## Flutter app (`flutter/`)

The same app for Android and the web, with sync through the user's own Google Drive and reminders while it is closed. The first web app stays published because it may hold data; its backup file opens in the Flutter app.

```
cd flutter
flutter test
flutter run -d chrome
```

- `lib/domain.dart`: the calculations, checked against the web app's own answers in `test/parity.json`
- `lib/sync.dart`: merges two copies record by record; the newer change wins and deletions are remembered
- `lib/drive.dart`: one file in Drive's hidden app folder (`drive.appdata`), the only part of Drive the app can see
- `lib/reminders.dart`: notifications scheduled on the phone

`main` publishes the web version at `/app/` and a signed `masareef.apk` as a release. Signing needs two repository secrets, `ANDROID_KEYSTORE_BASE64` (PKCS12, alias `masareef`) and `ANDROID_KEYSTORE_PASSWORD`. Google sign-in needs an Android OAuth client for `com.ezmodev.masareef` with that key's SHA-1, and for the web a client ID in `lib/config.dart`.
