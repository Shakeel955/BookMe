# BookMe

BookMe is a Flutter accommodation booking prototype for students, travellers,
hosts, and the BookMe operations team. The current repository contains a modern
guest/host demo, optional Firebase integration, and a Vercel-ready Flutter web
build.

## Current status

- Guest discovery, stay details, booking, payment UI, trips, saved stays,
  profile, student verification, host dashboard, and listing wizard.
- Optional Firebase Auth, Firestore, and Storage integration.
- Explicit demo mode when Firebase configuration is absent.
- No real JazzCash, Easypaisa, card, SMS, maps, QR, or payment-provider
  integration.
- The 140-screen SRS remains a phased delivery target; this repository is not
  yet the complete admin/mobile production system.

See `BOOKME_AUDIT_AND_DELIVERY_PLAN.md` for the full audit and delivery phases.

## Run locally

```powershell
flutter pub get
flutter run
```

The app runs in demo mode without Firebase configuration. Demo sign-in accepts
a valid email and a password of at least 8 characters.

## Enable Firebase

Pass the Firebase web configuration at build/run time. Do not commit real
credentials into source:

```powershell
flutter run `
  --dart-define=FIREBASE_API_KEY=... `
  --dart-define=FIREBASE_APP_ID=... `
  --dart-define=FIREBASE_MESSAGING_SENDER_ID=... `
  --dart-define=FIREBASE_PROJECT_ID=... `
  --dart-define=FIREBASE_AUTH_DOMAIN=... `
  --dart-define=FIREBASE_STORAGE_BUCKET=... `
  --dart-define=FIREBASE_MEASUREMENT_ID=...
```

The repository includes `firestore.rules` and `storage.rules`. Deploy these
rules to the configured Firebase project before using real data.

## Validate

```powershell
flutter analyze
flutter test
flutter build web --release
```

## Deploy to Vercel

```powershell
flutter build web --release
npx vercel --prod
```

`vercel.json` serves `build/web` and rewrites app routes to `index.html`.

## Design system

- Primary: electric indigo `#4338FF`
- Highlight: lime `#C8F32B`
- Background: soft grey-blue `#F5F7FB`
- Typeface: Plus Jakarta Sans
- Rounded cards, pill actions, and accessible 44 dp controls
