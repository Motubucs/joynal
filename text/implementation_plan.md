# Firebase and Authentication Setup for JOYNAL

The goal is to set up a robust Authentication Module for JOYNAL, integrating Firebase for secure user login, registration, and Google Sign-In.

## User Review Required

> [!WARNING]  
> Because you created the Firebase project using your personal Google account, I cannot link the Flutter project to Firebase automatically. You will need to run a small setup command locally to generate the Firebase configuration files. After you approve this plan, I will guide you through this step.

> [!IMPORTANT]
> The Google Sign-in functionality on Android and iOS requires some metadata to be registered in your Firebase project (e.g. SHA-1 for Android if releasing). I will implement the code structure, but we might need to do minor configurations on the Firebase console later.

## Proposed Changes

We will introduce a complete Flutter MVC architecture for your authentication needs.

### Dependencies
- Add `firebase_core` for initializing Firebase.
- Add `firebase_auth` for Email/Password authentication.
- Add `google_sign_in` for the "Sign in with Google" feature.

---

### Core / Model Layer

#### [MODIFY] [pubspec.yaml](file:///c:/Users/Public/Public%20Desktop/JOYNAL/source/Joynal/joynal_part_1/pubspec.yaml)
- Add the necessary Firebase and Google Sign-In packages.

#### [NEW] [lib/services/auth_service.dart](file:///c:/Users/Public/Public%20Desktop/JOYNAL/source/Joynal/joynal_part_1/lib/services/auth_service.dart)
- Provides the business logic to sign in with email/password, sign in with Google, register, log out, and listen to the user’s authentication state.

---

### Controller / App Entry

#### [MODIFY] [lib/main.dart](file:///c:/Users/Public/Public%20Desktop/JOYNAL/source/Joynal/joynal_part_1/lib/main.dart)
- Initializes Firebase before launching the app (`Firebase.initializeApp()`).
- Sets the entry point to an Auth Wrapper.

#### [NEW] [lib/controllers/auth_wrapper.dart](file:///c:/Users/Public/Public%20Desktop/JOYNAL/source/Joynal/joynal_part_1/lib/controllers/auth_wrapper.dart)
- Listens to authentication state. If user is logged in, navigates to `DashboardPage`. Otherwise, navigates to `LoginPage`.

---

### View / UI Layer

#### [NEW] [lib/views/auth/login_page.dart](file:///c:/Users/Public/Public%20Desktop/JOYNAL/source/Joynal/joynal_part_1/lib/views/auth/login_page.dart)
- UI for users to login via email/password or use the "Sign in with Google" button.

#### [NEW] [lib/views/auth/register_page.dart](file:///c:/Users/Public/Public%20Desktop/JOYNAL/source/Joynal/joynal_part_1/lib/views/auth/register_page.dart)
- UI for new users to register a fresh account.

#### [NEW] [lib/views/dashboard/dashboard_page.dart](file:///c:/Users/Public/Public%20Desktop/JOYNAL/source/Joynal/joynal_part_1/lib/views/dashboard/dashboard_page.dart)
- A placeholder for your initial app landing screen which includes a logout button.

## Open Questions

1. **Firebase Configuration**: Have you installed `firebase-tools` and the `flutterfire` CLI on your machine? If not, do you want me to write the commands for you to run them?
2. **App Theme**: The JOYNAL thesis mentions creative freedom and customizable features. Does the login page need a specific aesthetic to start with (e.g. glassmorphism or a specific color scheme), or should we use standard modern UI to start with?
3. **State Management**: Would you like to use standard Flutter tools like `Provider`, `Riverpod` or `GetX` for your app's state management going forward? (The `auth_wrapper` can be done simply with `StreamBuilder` for now, but good to know for scaling).

## Verification Plan

### Automated/Build Tests
- Run `flutter pub get` and verify that dependencies resolve correctly.
- Add code to compile and ensure no syntax errors.

### Manual Verification
- We will need to launch the app on your emulator or device, confirm that the login page displays properly, and test an email registration and Google Sign-in interaction.
