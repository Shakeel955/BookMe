# BookMe - Islamabad Student & Host Accommodation Platform

BookMe is a mobile application developed with Flutter and Dart, designed specifically for students, job seekers, and travelers seeking affordable, verified hostels, guest houses, and hotels near universities (NUST, FAST, COMSATS, NUTECH) and business centers in Islamabad, Pakistan.

---

## 🔑 Key Features

- 🏨 **Explore & Search Stays**: Dynamic filterable search by city, location area (F-7, G-11, Blue Area, E-11, H-12), stay type (Hostel, Hotel, Guest House), and max price budget slider.
- 🎓 **Student Discount & Verification**: Built-in `.edu.pk` student verification workflow offering exclusive 10% discounts for verified university students.
- 💳 **Flexible Booking & Split Payments**: Complete checkout pipeline supporting Pay at Arrival, Credit Card, Easypaisa, and a novel Split Payment feature for group stays.
- 🏠 **Host Management Dashboard**: Dedicated host view allowing property owners to track listings, manage room inventory, and add new properties via a multi-step listing wizard.
- 🌙 **Dark Theme & Localization**: Modern Material 3 UI design supporting Light and Dark modes.
- 🔐 **Authentication & Security**: Email/password login, account registration, phone OTP verification (`4821`), and password recovery workflows.

---

## 🛠️ Tech Stack & Architecture

- **Framework**: [Flutter](https://flutter.dev) (v3.x)
- **Language**: [Dart](https://dart.dev)
- **State Management**: `ChangeNotifier` & Provider pattern (`AuthService`, `DatabaseService`)
- **Backend / Services**: Firebase integration (`firebase_options.dart`), simulated REST API & database service layer
- **UI Design System**: Material 3 custom theme (`theme/app_theme.dart`)

---

## 📁 Project Structure

```
lib/
├── data/
│   └── dummy_data.dart            # Mock stay listings, reviews, and initial bookings
├── models/
│   ├── booking_model.dart         # Booking data model with dynamic total pricing
│   ├── stay_model.dart            # Stay & room data structures
│   └── user_model.dart            # User profile & student verification model
├── screens/
│   ├── auth/                      # Login, Signup, OTP, Forgot Password screens
│   ├── booking/                   # Booking confirm, Payment, Split payment, Success screens
│   ├── discover/                  # Home, Search results, Stay comparison, Notifications
│   ├── host/                      # Host Dashboard & Add Listing Wizard
│   ├── onboarding/                # Splash & Onboarding screens
│   ├── profile/                   # Profile, Saved stays, Student verification
│   ├── stay_details/              # Stay details, Room selector, Photo gallery
│   └── trips/                     # User trip history, Detail view, Write review
├── services/
│   ├── auth_service.dart          # Authentication service singleton
│   └── database_service.dart      # Database & CRUD operations service
├── theme/
│   └── app_theme.dart             # App color tokens, typography & M3 themes
├── firebase_options.dart          # Firebase configuration settings
└── main.dart                      # Application entry point
```

---

## 🚀 Getting Started & Execution Instructions

### Prerequisites
- Flutter SDK (v3.13.4 or higher)
- Android Studio / VS Code with Flutter extensions
- Android Emulator or connected physical device

### Steps to Run
1. Clone the repository:
   ```bash
   git clone https://github.com/your-username/bookme.git
   cd bookme
   ```
2. Install dependencies:
   ```bash
   flutter pub get
   ```
3. Run the app:
   ```bash
   flutter run
   ```
4. Run tests:
   ```bash
   flutter test
   ```

---

## 📋 SOP & Minimum Technical Requirements Compliance

This application satisfies all **Mobile Application Development Project SOP** requirements:
- **At least 4 screens**: Implements 20+ distinct screens across discovery, booking, host management, and auth workflows.
- **At least 2 input workflows**: Search & filter slider, multi-step booking checkout, host listing wizard, and student verification.
- **CRUD Data Operations**: Full Create, Read, Update, Delete capabilities implemented in `DatabaseService`.
- **Validation & Error Handling**: Email validation, password rules, CNIC checks, and OTP verification (`4821`).
- **Complex Computing Problem Characteristics (CCPCs)**: Addresses CCPC1 (Conflicting student affordability vs host monetization), CCPC3 (Depth of domain & architecture knowledge), and CCPC8 (Interdependence of checkout, verification, and host workflows).

---

## 📄 License & Acknowledgements

Developed as part of the **Mobile Application Development** Final Semester Project.
Unsplash images used under open educational license.
