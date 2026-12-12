# BookMe Firebase Backend Implementation Plan

This document outlines the architecture and step-by-step integration plan for connecting **BookMe** to a production-ready **Firebase backend** (Cloud Firestore, Firebase Authentication, and Firebase Storage).

---

## 1. Architecture Overview

```mermaid
graph TD
    A[Flutter App UI] --> B[Riverpod Providers]
    B --> C[Firebase Auth Service]
    B --> D[Firestore Stay Repository]
    B --> E[Firestore Booking Repository]
    C --> F[(Firebase Authentication)]
    D --> G[(Cloud Firestore: stays, users)]
    E --> H[(Cloud Firestore: bookings, reviews)]
```

---

## 2. Step 1: Add Firebase Dependencies

Add the following packages to `pubspec.yaml`:
```yaml
dependencies:
  firebase_core: ^3.6.0
  firebase_auth: ^5.3.1
  cloud_firestore: ^5.4.4
  firebase_storage: ^12.3.4
  google_sign_in: ^6.2.2
```

---

## 3. Step 2: Initialize Firebase in `main.dart`

```dart
void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  runApp(const BookMeApp());
}
```

---

## 4. Step 3: Firestore Collections Schema

### `stays` Collection
- `id` (String)
- `name` (String)
- `type` (String: hostel, hotel, guestHouse)
- `area` (String)
- `city` (String)
- `address` (String)
- `pricePerNight` (Number)
- `rating` (Number)
- `reviewCount` (Number)
- `images` (Array of Strings)
- `perks` (Array of Strings)
- `badge` (String, nullable)

### `bookings` Collection
- `id` (String)
- `userId` (String)
- `stayId` (String)
- `checkIn` (Timestamp)
- `checkOut` (Timestamp)
- `guests` (Number)
- `total` (Number)
- `status` (String: Confirmed, Pending, Completed, Cancelled)

---

## 5. Step 4: Repository Migration (`StayRepository`)

Refactor `StayRepository` to stream/fetch directly from Firestore instead of `mockStays`:
```dart
final stayRepositoryProvider = Provider<StayRepository>((ref) {
  return FirestoreStayRepository(FirebaseFirestore.instance);
});
```
