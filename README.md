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

## Google sign-in and reCAPTCHA

**Continuar con Google** is available on the sign-in and registration screens
on Android and web. In Firebase Authentication → Sign-in method, enable
**Google** and select the project's support email. In Authentication →
Settings → Authorized domains, add the app's web origin hostname, including
`localhost` for local development. For Android, register the signing
certificate's SHA-1 in Firebase project settings, download the updated
`google-services.json`, and replace `android/app/google-services.json`.

Email/password authentication is compatible with Identity Platform's
reCAPTCHA Enterprise bot protection. The supported Firebase SDKs load that
configuration automatically on Android and web. The project needs Cloud
Billing for the reCAPTCHA Enterprise integration. Upgrade Authentication to
Identity Platform, enable the reCAPTCHA Enterprise API, and configure
email/password protection in **Audit** mode first. Switch
to **Enforce** after testing sign-in, registration, and password resets on all
deployed clients. Review compatibility before enforcing on a project used by
Windows clients. The protection runs in the background.
[Identity Platform reCAPTCHA setup](https://docs.cloud.google.com/identity-platform/docs/recaptcha-enterprise).

## Enable the hotel catalog

To enable hotel publishing, create the default Cloud Firestore database in the
same Firebase project in production mode, then deploy the checked-in rules with
`firebase deploy --only firestore:rules --project bookingapp-ff02b`.
Sign in as a **Propietario** to use **Agregar hotel** and **Ver reservas** from
**Mis hoteles**. Existing accounts choose a role at their next sign-in, and
previously published hotels stay linked to the account that created them.

## Travel assistant

For local web development, run:

```sh
flutter run -d web-server --web-hostname localhost --web-port 8080
```

Open `http://localhost:8080` in your regular Chrome profile. Sign in as a guest
and open **Asistente de viajes** from Home. The assistant searches the Firestore
catalog and can open the booking screen with suggested dates.

The project uses Firebase AI Logic with the Gemini Developer API and enforces
Firebase App Check. Send a chat message and register the debug token shown in
the Chrome DevTools console under **App Check → Apps → Manage debug tokens** for
the web app in Firebase. Reload the page after registering it. Keep using the
same browser profile and `http://localhost:8080` to reuse the token between
runs. A temporary Chrome profile, private browsing, or clearing site data can
generate a different token. Keep the token private.

Production web builds use the registered reCAPTCHA Enterprise site key via
`--dart-define=APP_CHECK_WEB_SITE_KEY=...`.

See the [Firebase web debug provider guide](https://firebase.google.com/docs/app-check/web/debug-provider).

## Push notifications

Android and web users can enable **Perfil → Notificaciones push** on each device
or browser. After a booking is confirmed or cancelled, a Firestore-triggered
Cloud Function sends a notification to registered devices for the traveler and
the host. Notifications use fixed text and exclude reservation and payment
details. The system shows them in the background, and the app shows them in a
message bar while open.

For web, get the public Web Push certificate key in Firebase project settings
under **Cloud Messaging** and supply it when running or building Flutter:

```sh
flutter run -d web-server --web-hostname localhost --web-port 8080 --dart-define=FCM_WEB_VAPID_KEY=YOUR_PUBLIC_KEY
```

Serve web releases over HTTPS and include the same define when building.
To activate delivery, the Firebase project needs the Blaze plan, the updated
Firestore rules, and the `sendBookingPush` function:

```sh
npm ci --prefix functions
firebase deploy --only firestore:rules,functions:sendBookingPush --project bookingapp-ff02b
```

## Stripe Checkout sandbox

The first payment flow uses hosted Checkout for one-time stays in MXN. A
Firebase function reads the price and room capacity, holds the nights in a
transaction, and creates the Stripe Checkout Session. A signed webhook
confirms paid stays and releases nights when Stripe reports an expired checkout
or a failed asynchronous payment. An unresolved Stripe request keeps its hold
until Stripe reports its outcome. Test bookings live in the emulator project.

1. Copy `functions/.secret.local.example` to `functions/.secret.local`. Set
   `STRIPE_BOOKING_TEST_KEY` to a Stripe sandbox restricted API key with
   Checkout Sessions write access. Complete Stripe CLI browser login for the
   same account and start the webhook forwarder:

   ```powershell
   stripe listen --events checkout.session.completed,checkout.session.expired,checkout.session.async_payment_succeeded,checkout.session.async_payment_failed --forward-to http://localhost:5001/demo-bookingapp-stripe/us-central1/stripeBookingWebhook
   ```

   Set `STRIPE_BOOKING_WEBHOOK_SECRET` to the signing secret printed by
   `stripe listen`. The local secret file is ignored by Git.

2. Start the Firebase emulators and Flutter web app in separate terminals:

   ```powershell
   npm ci --prefix functions
   firebase emulators:start --only auth,firestore,functions --project demo-bookingapp-stripe
   flutter run -d web-server --web-hostname localhost --web-port 8080 --dart-define=STRIPE_BOOKING_SANDBOX=true
   ```

3. Create a test user and publish a test listing. In the local Firebase
   Emulator UI at `http://localhost:4000`, set `stripeSandboxEnabled` to
   boolean `true` on that listing's document in `hotels`. On its booking
   screen, select dates and choose **Preparar pago de prueba**, followed by
   **Abrir Stripe Checkout**. Pay with a
   [Stripe test card](https://docs.stripe.com/testing#cards) and wait for the
   booking to appear in **Viajes**.

This sandbox does not implement Stripe refunds, connected-account payouts, or
subscriptions. To ship a live flow, decide the Connect funds routing and
refund policy, deploy the authorized backend, and store live secrets in Cloud
Secret Manager.

## Next implementation stage

1. Add wallet, destination discovery, and search.
2. Add email verification and any additional sign-in providers you need.
3. Run `flutterfire configure` again when adding iOS, macOS, or another Firebase service.

The generated Firebase app configuration contains public identifiers. Do not commit service-account keys or private credentials.
