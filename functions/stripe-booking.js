// Funciones de Stripe para emulador local / Cloud Functions (la versión en producción corre en stripe-backend/server.mjs).
const { createHash } = require('node:crypto');
const { FieldValue, getFirestore } = require('firebase-admin/firestore');
const { defineSecret } = require('firebase-functions/params');
const { HttpsError, onCall, onRequest } = require('firebase-functions/v2/https');
const Stripe = require('stripe');

const secretKey = defineSecret('STRIPE_BOOKING_TEST_KEY');
const signingSecret = defineSecret('STRIPE_BOOKING_WEBHOOK_SECRET');
const returnUrl = 'http://localhost:8080/';
const demoProject = 'demo-bookingapp-stripe';
const currency = 'mxn';
const bookingDateFormat = new Intl.DateTimeFormat('en-CA', {
  timeZone: 'America/Mexico_City', year: 'numeric', month: '2-digit', day: '2-digit',
});

function sandboxDatabase() {
  if (process.env.FUNCTIONS_EMULATOR !== 'true' ||
      !process.env.FIRESTORE_EMULATOR_HOST ||
      process.env.GCLOUD_PROJECT !== demoProject) {
    throw new HttpsError('failed-precondition', 'Este flujo solo está habilitado en el emulador de Stripe.');
  }
  return getFirestore();
}

function stripeClient() {
  const key = secretKey.value();
  if (!/^(sk|rk)_test_/.test(key)) {
    throw new HttpsError('failed-precondition', 'Configura una clave de prueba de Stripe.');
  }
  return new Stripe(key, { maxNetworkRetries: 2 });
}

function readBookingInput(data, now) {
  const { attemptId, hotelId, startDay, endDay, guests } = data ?? {};
  const date = Object.fromEntries(
    bookingDateFormat.formatToParts(now).map(({ type, value }) => [type, value]),
  );
  const today = Date.UTC(Number(date.year), Number(date.month) - 1, Number(date.day)) / 86400000;
  if (typeof attemptId !== 'string' || !/^[a-zA-Z0-9]{20}$/.test(attemptId) ||
      typeof hotelId !== 'string' || !/^[a-zA-Z0-9_-]{1,128}$/.test(hotelId) ||
      !Number.isSafeInteger(startDay) || !Number.isSafeInteger(endDay) ||
      startDay < today || endDay > today + 365 ||
      endDay <= startDay || endDay - startDay > 14 ||
      !Number.isSafeInteger(guests) || guests < 1 || guests > 30) {
    throw new HttpsError('invalid-argument', 'Revisa las fechas y los huéspedes de la reserva.');
  }
  return { attemptId, hotelId, startDay, endDay, guests };
}

function quoteStay(hotel, input) {
  if (!hotel?.stripeSandboxEnabled) {
    throw new HttpsError('failed-precondition', 'Este alojamiento no está habilitado para pruebas con Stripe.');
  }
  if (input.guests > (hotel.maxGuests ?? 2)) {
    throw new HttpsError('failed-precondition', 'El alojamiento no admite ese número de huéspedes.');
  }
  const nightlyRate = hotel.nightlyRate;
  const cleaningFee = hotel.cleaningFee ?? 0;
  if (!Number.isSafeInteger(nightlyRate) || nightlyRate < 1 ||
      !Number.isSafeInteger(cleaningFee) || cleaningFee < 0) {
    throw new HttpsError('failed-precondition', 'El precio del alojamiento no es válido.');
  }
  const subtotal = nightlyRate * (input.endDay - input.startDay);
  const serviceFee = Math.round(subtotal * 0.08);
  const amount = (subtotal + cleaningFee + serviceFee) * 100;
  if (!Number.isSafeInteger(amount) || amount < 1 || amount > 99999999) {
    throw new HttpsError('failed-precondition', 'El total no se puede cobrar con Stripe.');
  }
  return {
    nightlyRate, cleaningFee, serviceFee, amount, currency,
    hotelName: hotel.name,
    hotelLocation: hotel.location,
    ownerId: hotel.ownerId,
    propertyType: hotel.propertyType ?? 'hotel',
  };
}

function nightReferences(hotelRef, { startDay, endDay }) {
  return Array.from({ length: endDay - startDay }, (_, index) =>
    hotelRef.collection('reservedNights').doc(String(startDay + index)));
}

function bookedUnits(snapshot) {
  return snapshot.exists ? snapshot.get('bookedUnits') ?? 1 : 0;
}

async function prepareCheckout(db, uid, guestName, input, now) {
  const { attemptId, ...booking } = input;
  const id = createHash('sha256').update(uid + '/' + attemptId).digest('hex');
  const checkoutRef = db.collection('stripeBookingCheckouts').doc(id);
  const hotelRef = db.collection('hotels').doc(booking.hotelId);
  const nights = nightReferences(hotelRef, booking);
  const checkout = await db.runTransaction(async (transaction) => {
    const existing = (await transaction.get(checkoutRef)).data();
    if (existing) {
      if (Object.entries(booking).some(([key, value]) => existing[key] !== value)) {
        throw new HttpsError('already-exists', 'Este intento pertenece a otra reserva.');
      }
      return existing;
    }

    const hotel = (await transaction.get(hotelRef)).data();
    const quote = quoteStay(hotel, booking);
    const capacity = Math.max(1, hotel.unitsAvailable ?? 1);
    const snapshots = await transaction.getAll(...nights);
    const counts = snapshots.map(bookedUnits);
    if (counts.some(count => count >= capacity)) {
      throw new HttpsError('failed-precondition', 'Hay noches sin disponibilidad.');
    }
    const record = {
      ...booking, ...quote, guestId: uid, guestName,
      status: 'pending_payment',
      expiresAt: Math.floor(now / 1000) + 3600,
    };
    transaction.create(checkoutRef, record);
    nights.forEach((night, index) => transaction.set(night, {
      day: booking.startDay + index,
      bookedUnits: counts[index] + 1,
    }, { merge: true }));
    return record;
  });
  return { checkoutRef, checkout };
}

async function settleCheckout(db, id, session, outcome) {
  const checkoutRef = db.collection('stripeBookingCheckouts').doc(id);
  await db.runTransaction(async (transaction) => {
    const checkout = (await transaction.get(checkoutRef)).data();
    if (!checkout || checkout.status !== 'pending_payment') return;
    if (session && (
      (checkout.sessionId && checkout.sessionId !== session.id) ||
      session.currency !== checkout.currency ||
      session.amount_total !== checkout.amount
    )) {
      throw new Error('Stripe session does not match the held booking');
    }

    const hotelRef = db.collection('hotels').doc(checkout.hotelId);
    if (outcome === 'confirmed') {
      const booking = {
        guestId: checkout.guestId,
        guestName: checkout.guestName,
        ownerId: checkout.ownerId,
        hotelId: checkout.hotelId,
        hotelName: checkout.hotelName,
        hotelLocation: checkout.hotelLocation,
        propertyType: checkout.propertyType,
        startDay: checkout.startDay,
        endDay: checkout.endDay,
        guestsCount: checkout.guests,
        nightlyRate: checkout.nightlyRate,
        cleaningFee: checkout.cleaningFee,
        serviceFee: checkout.serviceFee,
        paymentProvider: 'stripe',
        status: 'confirmed',
        createdAt: FieldValue.serverTimestamp(),
      };
      transaction.create(hotelRef.collection('bookings').doc(id), booking);
      transaction.create(db.collection('bookings').doc(id), booking);
      transaction.create(db.collection('profiles').doc(checkout.guestId)
        .collection('trips').doc(id), booking);
      transaction.update(checkoutRef, { status: outcome, sessionId: session.id });
      return;
    }

    const nights = nightReferences(hotelRef, checkout);
    const snapshots = await transaction.getAll(...nights);
    nights.forEach((night, index) => {
      const count = bookedUnits(snapshots[index]);
      if (count === 1) transaction.delete(night);
      if (count > 1) transaction.update(night, { bookedUnits: count - 1 });
    });
    transaction.update(checkoutRef, { status: outcome });
  });
}

exports.createStripeBookingCheckout = onCall({ secrets: [secretKey] }, async (request) => {
  const db = sandboxDatabase();
  if (!request.auth) throw new HttpsError('unauthenticated', 'Inicia sesión para pagar.');
  const stripe = stripeClient();
  const now = Date.now();
  const input = readBookingInput(request.data, now);
  const guestName = request.auth.token.name ?? request.auth.token.email ?? 'Viajero';
  const { checkoutRef, checkout } = await prepareCheckout(db, request.auth.uid, guestName, input, now);
  if (checkout.status !== 'pending_payment') {
    return { checkoutId: checkoutRef.id, status: checkout.status };
  }
  if (!checkout.sessionId && checkout.expiresAt - Math.floor(now / 1000) < 1800) {
    // A previous request might have succeeded before recording its session ID.
    return { checkoutId: checkoutRef.id, status: checkout.status, amount: checkout.amount };
  }

  let session;
  try {
    session = checkout.sessionId
      ? await stripe.checkout.sessions.retrieve(checkout.sessionId)
      : await stripe.checkout.sessions.create({
        mode: 'payment',
        ui_mode: 'hosted_page',
        integration_identifier: 'hosted_web_0001',
        expires_at: checkout.expiresAt,
        success_url: returnUrl,
        cancel_url: returnUrl,
        metadata: { booking_checkout_id: checkoutRef.id },
        line_items: [{
          quantity: 1,
          price_data: {
            currency,
            unit_amount: checkout.amount,
            product_data: { name: `Reserva · ${checkout.hotelName}` },
          },
        }],
      }, { idempotencyKey: `booking-checkout-${checkoutRef.id}` });
  } catch (error) {
    if (!checkout.sessionId && ['StripeInvalidRequestError', 'StripeAuthenticationError',
      'StripePermissionError'].includes(error.type)) {
      // Stripe rejected the request before creating a Checkout Session.
      await settleCheckout(db, checkoutRef.id, null, 'failed');
      return { checkoutId: checkoutRef.id, status: 'failed' };
    }
    throw new HttpsError('unavailable', 'No pudimos abrir Stripe. Reintenta el mismo pago.');
  }
  if (!checkout.sessionId) await checkoutRef.update({ sessionId: session.id });
  return {
    checkoutId: checkoutRef.id,
    status: checkout.status,
    checkoutUrl: session.status === 'open' ? session.url : null,
    amount: checkout.amount,
  };
});

exports.stripeBookingWebhook = onRequest({ secrets: [secretKey, signingSecret] }, async (req, res) => {
  if (req.method !== 'POST') return res.sendStatus(405);
  let db;
  try { db = sandboxDatabase(); } catch { return res.sendStatus(404); }
  let event;
  try {
    event = stripeClient().webhooks.constructEvent(
      req.rawBody, req.get('stripe-signature'), signingSecret.value(),
    );
  } catch {
    return res.sendStatus(400);
  }
  const session = event.data.object;
  const id = session.metadata?.booking_checkout_id;
  if (event.livemode || session.object !== 'checkout.session' ||
      !/^[a-f0-9]{64}$/.test(id ?? '')) return res.sendStatus(200);

  try {
    if (['checkout.session.completed', 'checkout.session.async_payment_succeeded'].includes(event.type) &&
        session.payment_status === 'paid') {
      await settleCheckout(db, id, session, 'confirmed');
    } else if (event.type === 'checkout.session.expired' && session.status === 'expired') {
      await settleCheckout(db, id, session, 'expired');
    } else if (event.type === 'checkout.session.async_payment_failed') {
      await settleCheckout(db, id, session, 'failed');
    }
    return res.sendStatus(200);
  } catch (error) {
    console.error('Could not process booking payment event', event.id, error.code);
    return res.sendStatus(500);
  }
});
