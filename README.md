# BookMe

BookMe is a Flutter accommodation marketplace for customers, property hosts and
BookMe administrators. It runs entirely on the free Firebase Spark plan:
Firebase Authentication and Firestore. There are no Cloud Functions and no
billing account. Every booking, cancellation and approval is a Firestore
transaction, and `firestore.rules` rejects every invalid write (prices, dates,
availability, roles). A build without Firebase configuration displays an
unavailable screen.

## Start locally

Use Flutter 3.47.5, Node.js 22, Java 21 or later and the Firebase CLI.

```powershell
firebase emulators:start --project demo-bookme --only auth,firestore
```

In a second terminal, connect the web app to the local emulators:

```powershell
flutter pub get
flutter run -d chrome --dart-define=FIREBASE_EMULATOR_HOST=127.0.0.1
```

For an Android emulator, use `10.0.2.2` in place of `127.0.0.1`. The Emulator UI
shows documents and authentication messages. Data created in the emulators is
local only.

## Provision an administrator

An account is an administrator when a document `admins/{uid}` exists. The app
and the rules never create it, so add it by hand in the Firebase console:

1. Have the staff member create an account and verify their email. Copy their
   UID from Authentication.
2. In Firestore, create the document `admins/UID` with any field, for example
   `active: true`.
3. Have the staff member sign out and use **Admin sign in**. Delete the document
   to remove access.

## Look and feel

The theme lives in `lib/theme/` (colours, spacing, radii, type scale, shadows)
and supports light and dark mode. Users choose Light, Dark or System under
**Profile -> Appearance**; the choice is stored on the device. The Plus Jakarta
Sans font is bundled in `assets/fonts/` (SIL Open Font License, see
`OFL.txt`), so nothing is fetched at run time. Shared widgets (buttons, status
chips, empty and error states, skeleton loaders) are in `lib/widgets/`.
The native splash screen is generated with
`dart run flutter_native_splash:create` from the settings in `pubspec.yaml`.

## Firestore indexes

Queries that combine a filter with an order need composite indexes, listed in
`firestore.indexes.json`. The emulator does not need them; the live project
does. Deploy them together with the rules (Phase 10):

```powershell
firebase deploy --only firestore:rules,firestore:indexes
```

## Read budget

The free plan allows 50,000 document reads a day, so every list is bounded:
the catalogue loads 30 stays at a time (**Show more stays**), trips, admin
lists and notifications are paged or capped (30, 50 or 100), and listing photos
stored in Firestore are cached on the device after the first view. A typical
session reads the profile (2), one page of stays (up to 30), saved stays, the
notification window (up to 50) and the photos on screen. Check the numbers in
the Emulator UI (Firestore, Requests) after a normal session; the target is
under 200 reads.

## Notifications and announcements

BookMe has no notification server (that would need Cloud Functions and the
Blaze plan), so notifications work like this:

- **In the app:** every booking, listing and request change writes a document
  to `users/{uid}/notifications`. The bell on the home screen shows the unread
  count and the list opens the related trip or listing.
- **On the phone:** while the signed-in user's app is open or in the background,
  it listens to that collection and shows a phone notification for each new
  unread one (Android 13+ asks for the notification permission). Tapping it
  opens the trip, listing or request. If the app was closed (swiped away), the
  notification appears the next time it is opened, in the in-app list only.
- **Announcements from you:** every signed-in phone is subscribed to the FCM
  topic `all`, and hosts also to `hosts`. In the Firebase console open
  **Engage → Messaging → Create your first campaign → Firebase Notification
  messages**, then under **Target** choose **Topic** and enter `all` (everyone)
  or `hosts` (hosts only). This is free. Announcements are not sent per booking.
- Web builds show the in-app list and badge only.

## Reservations and payments

A reservation holds room inventory for every selected night. The security rules recalculate
the total from the stored room price and verified student status. Eligible
reservations can be cancelled or rescheduled before the check-in date.

Guests pay at the property. Hosts or authorized staff can check in a guest,
record payment they received and complete the stay on or after checkout. Completed
trips can be reviewed. In-app notifications record reservation and approval
updates. Online payments require a merchant integration.

## Verify changes

```powershell
dart format .
flutter analyze
flutter test
npm --prefix tests/rules ci
firebase emulators:exec --project demo-bookme-rules --only firestore "npm --prefix tests/rules test"
flutter build web --release
```

The rules tests cover every write the app makes with an allowed and a rejected
case. GitHub Actions (`.github/workflows/ci.yml`) runs the same checks on every
push and pull request.

### Optional automatic deploy

The CI file has a deploy job that publishes the web build to Firebase Hosting
after the checks pass on `main`. It is off by default. To turn it on, the owner
creates a service account for the Firebase project, then in the GitHub
repository adds the secret `FIREBASE_SERVICE_ACCOUNT` (its JSON key) and the
variables `FIREBASE_PROJECT_ID` and `DEPLOY_HOSTING=true`. Never commit the key.
Deploying by hand with `firebase deploy --only hosting` works just as well.

See [the audit and delivery plan](BOOKME_AUDIT_AND_DELIVERY_PLAN.md) for the
remaining live launch steps.
