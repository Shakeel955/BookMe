# BookMe

BookMe is a Flutter accommodation marketplace for customers, property hosts and
BookMe administrators. BookMe uses Firebase Authentication, Firestore and a
regional Cloud Function. A build without Firebase configuration displays an
unavailable screen.

## Start locally

Use Flutter 3.47.5, Node.js 22, Java 21 or later and the Firebase CLI.

```powershell
npm --prefix functions ci
firebase emulators:start --project demo-bookme --only auth,firestore,functions
```

In a second terminal, connect the web app to the local emulators:

```powershell
flutter pub get
flutter run -d chrome --dart-define=FIREBASE_EMULATOR_HOST=127.0.0.1
```

For an Android emulator, use `10.0.2.2` in place of `127.0.0.1`. Android's
local emulator HTTP exception is enabled for debug builds. The Emulator UI allows
you to inspect database documents and authentication messages. Test accounts and
listings created in the emulators belong to the local environment.

## Set up a live project

1. Create a project in the [Firebase console](https://console.firebase.google.com/).
   Enable Email/Password in Authentication and create a Firestore database.
   Deploying Cloud Functions requires the
   [Blaze plan](https://firebase.google.com/docs/functions/get-started).
2. Register the Android app with package ID `com.example.book_me`. For a web
   build, register a separate Web app and add its deployment hostname to
   Authentication's authorized domains.
3. Copy `firebase.config.example.json` to `firebase.config.json` and fill its
   fields using the client configuration for the target platform. Use the Android
   App ID for APK builds and the Web App ID for web builds.
4. Deploy the checked-in rules and reservation function from an authorized CLI:

   ```powershell
   firebase login
   npm --prefix functions ci
   firebase deploy --project YOUR_PROJECT_ID --only firestore:rules,functions
   ```

5. Build the configured client:

   ```powershell
   flutter build apk --release --dart-define-from-file=firebase.config.json
   flutter build web --release --dart-define-from-file=firebase.config.json
   ```

For public Android distribution, set up your own release signing configuration.
For web deployment, upload the freshly built `build/web` output. Publish approved
listings from real hosts before opening registration to customers.

## Provision an administrator

Staff accounts use the same Firebase Authentication system. The separate
**Admin sign in** entry requires a server-issued administrator claim on a
verified email account. Customers cannot assign roles from the app.

1. Have the authorized staff member create their own account, then use the link
   available under **Your profile** to verify their email. Confirm their identity
   and record their UID from Firebase Authentication.
2. On an authorized operator machine, configure Google Application Default
   Credentials with permission to manage Firebase Authentication in the intended
   project. Grant the claim to that exact UID:

   ```powershell
   npm --prefix functions run grant-admin -- YOUR_PROJECT_ID VERIFIED_STAFF_UID
   ```

3. Have the staff member sign out and use **Admin sign in**. To remove access,
   rerun the command with `revoke` after the UID.

The backend enforces the admin claim and verified email in callable operations
and Firestore rules. [Firebase custom claims documentation](https://firebase.google.com/docs/auth/admin/custom-claims)

## Reservations and payments

A reservation holds room inventory for every selected night. Firebase recalculates
the total from the stored room price and verified student status. Eligible
reservations can be cancelled or rescheduled before the check-in date.

Guests pay at the property. Hosts or authorized staff can check in a guest,
record payment they received and complete the stay on or after checkout. Completed
trips can be reviewed. In-app notifications record reservation and approval
updates. Online payments require a merchant integration.

## Verify changes

```powershell
flutter analyze
flutter test
npm --prefix functions test
firebase emulators:exec --project demo-bookme --only auth,firestore,functions "node functions/scripts/check-emulators.js"
```

See [the audit and delivery plan](BOOKME_AUDIT_AND_DELIVERY_PLAN.md) for the
remaining live launch steps.
