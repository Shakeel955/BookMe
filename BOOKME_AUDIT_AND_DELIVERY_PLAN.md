# BookMe Audit and Delivery Plan

## Audit result

The repository is a Flutter prototype, not a production implementation of the
140-screen SRS.

### What currently exists

- Flutter guest flow with splash, onboarding, login/sign-up, discovery, stay
  details, booking, payment UI, trips, saved stays, profile, student
  verification, host dashboard, and a listing wizard.
- Local `shared_preferences` persistence and in-memory sample data.
- A simulated REST service that points to a hard-coded Supabase REST URL.
- A placeholder `firebase_options.dart` with clearly non-real Firebase values.
- A Vercel configuration that rewrites to `build/web`, but does not configure a
  valid static output directory or SPA fallback.

### Critical findings

1. Firebase is not actually initialized or used. The project has no Firebase
   packages and the Firebase configuration is placeholder data.
2. Authentication is simulated. Login/sign-up always succeed, the OTP accepts
   any four-digit value, and a fake token is created locally.
3. The REST API key is embedded in source and the API calls are not tied to the
   UI's success/failure behavior.
4. Database operations silently fall back to dummy data and ignore API failures.
5. Payment and booking are demo flows. No real payment gateway, idempotency,
   inventory locking, refund, or booking-status transaction exists.
6. The current theme uses lime as the primary color and Roboto, while the SRS
   design system specifies indigo, lime highlights, and Plus Jakarta Sans.
7. The PWA metadata and app icons are still Flutter defaults.
8. Booking nights are not capped at 14, and payment/card inputs contain demo
   values.
9. The SRS's admin mobile/web tools, real host approval, notifications,
   real-time support, map, camera, QR, and production security are not
   implemented.
10. `flutter analyze` currently reports 29 deprecation/style diagnostics, and
    the existing widget test is only a smoke test.

## Delivery approach

The repository will be delivered in phases. This pass will make the current
prototype production-safe for a public web deployment, while clearly separating
real Firebase configuration from demo fallback behavior.

### Phase 1: production-safe foundation

- Replace placeholder Firebase configuration with build-time configuration.
- Add Firebase Core/Auth/Firestore/Storage dependencies.
- Initialize Firebase only when valid configuration is supplied.
- Keep an explicit demo mode when Firebase configuration is absent.
- Remove hard-coded Supabase credentials and simulated success behavior.
- Make auth, database, and booking failures visible to the UI.
- Add a central, testable pricing calculator and enforce the 1-14 night rule.
- Add the SRS design tokens: indigo primary, lime highlight, Plus Jakarta Sans,
  modern cards, and accessible controls.
- Replace Flutter-default PWA metadata and generate BookMe app icons.
- Correct Vercel static output and SPA routing.

### Phase 2: real guest MVP

- Persist onboarding and session state.
- Use Firebase Auth for email/password and password reset.
- Store listings, rooms, availability, saved stays, bookings, reviews, and
  notifications in Firestore.
- Implement secure Firebase rules and required indexes.
- Add real search, filters, sorting, map, saved stays, and offline states.
- Add real payment-provider test mode and idempotent booking transactions.

### Phase 3: host and admin

- Implement host identity verification and payout profile.
- Implement the listing approval workflow and host operations.
- Implement admin web/mobile roles, approvals, users, payouts, reports,
  support, audit logs, and settings.

### Phase 4: launch hardening

- Complete payment provider, SMS, email, push, maps, QR, camera, analytics,
  crash reporting, legal text, privacy controls, backup/restore, load testing,
  accessibility checks, and store submission.

## Release gate

The current deployment will be a modern, public demo only until real Firebase
configuration and payment credentials are supplied. It must not be presented
as a live booking system.
