# Booking App

A Flutter hotel booking app built as a learning project. It follows the early UI stages of [Shivam Gupta's tutorial](https://www.youtube.com/watch?v=04k2G18ozPw). This repository contains independently written code.

## Current milestone: authentication, hotel catalog, and reservations

- Home screen with a local image and a live Firestore hotel catalog.
- Hotel publishing and hotel details with the selected listing's data.
- Sign-up and sign-in with email and password through Firebase Authentication.
- Password reset email, form validation, and account error messages.
- The app opens at sign-in (or registration) when there is no active session.
- A valid Firebase session unlocks Home and hotel details; sign-out returns to sign-in.
- Home responds to the current user and offers sign-out.
- Guests can reserve a stay of one to seven nights and receive a confirmation reference.
- Users choose guest or owner mode on first sign-in and can switch from Home.
- Owners can publish hotels and view reservations for hotels they own.
- Each listing has one bookable unit per night. Firestore saves the reservation
  and its nightly availability records together to prevent overlapping stays.

This app initializes the `bookingapp-ff02b` Firebase project on Android, web, and Windows. Account creation and login use Firebase Authentication.

## Run

Install the Flutter SDK, then run:

```sh
flutter pub get
flutter run
```

The local image is stored in `images/` and declared in `pubspec.yaml`.

In the [Firebase console](https://console.firebase.google.com/project/bookingapp-ff02b/authentication/providers), enable **Authentication → Sign-in method → Email/Password** before trying the forms. The **Users** page alone does not enable this provider.

## Enable the hotel catalog

To enable hotel publishing, create the default Cloud Firestore database in the
same Firebase project in production mode, then deploy the checked-in rules with
`firebase deploy --only firestore:rules --project bookingapp-ff02b`.
Sign in as a **Propietario** to use **Agregar hotel** and **Ver reservas** from
**Mis hoteles**. Existing accounts choose a role at their next sign-in, and
previously published hotels stay linked to the account that created them.

## Travel assistant

Run `flutter run -d chrome`, sign in as a guest, and open **Asistente de viajes**
from Home. The assistant searches the Firestore catalog by destination and
nightly rate. A reservation proposal opens the existing confirmation and
payment screen with the suggested dates.

The project uses Firebase AI Logic with the Gemini Developer API and enforces
Firebase App Check. For local web development, send the first chat message to
generate a debug token in the Chrome console. Register it for the web app
under **App Check → Apps → Manage debug tokens** in Firebase, then restart the
app. Keep the token private. Production web builds use the registered reCAPTCHA
Enterprise site key via `--dart-define=APP_CHECK_WEB_SITE_KEY=...`.

See the [Firebase web debug provider guide](https://firebase.google.com/docs/app-check/web/debug-provider).

## Next implementation stage

1. Add wallet, destination discovery, and search.
2. Add email verification and any additional sign-in providers you need.
3. Run `flutterfire configure` again when adding iOS, macOS, or another Firebase service.

The generated Firebase app configuration contains public identifiers. Do not commit service-account keys or private credentials.
