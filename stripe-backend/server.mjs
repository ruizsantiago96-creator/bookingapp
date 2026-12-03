import http from 'node:http';
import { createHash } from 'node:crypto';
import { initializeApp, cert, getApps } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';
import { FieldValue, getFirestore } from 'firebase-admin/firestore';
import Stripe from 'stripe';

const CURRENCY = 'mxn';
const BOOKING_DATE_FORMAT = new Intl.DateTimeFormat('en-CA', {
  timeZone: 'America/Mexico_City',
  year: 'numeric',
  month: '2-digit',
  day: '2-digit',
});

// 1. Inicialización de Firebase Admin y cliente de Stripe
function ensureFirebase() {
  if (getApps().length > 0) return;
  const rawJson = (process.env.FIREBASE_SERVICE_ACCOUNT_JSON || '').trim();
  if (!rawJson.startsWith('{')) {
    const err = new Error('Configura FIREBASE_SERVICE_ACCOUNT_JSON en Vercel.');
    err.statusCode = 500;
    throw err;
  }
  let parsed;
  try {
    parsed = JSON.parse(rawJson);
  } catch {
    const err = new Error('FIREBASE_SERVICE_ACCOUNT_JSON no es un JSON válido.');
    err.statusCode = 500;
    throw err;
  }
  if (typeof parsed.private_key === 'string') {
    parsed.private_key = parsed.private_key.replace(/\\n/g, '\n');
  }
  initializeApp({ credential: cert(parsed) });
}

function getStripe() {
  const key = (
    process.env.STRIPE_SECRET_KEY ||
    process.env.STRIPE_BOOKING_TEST_KEY ||
    ''
  ).trim();
  if (!/^(sk|rk)_(test|live)_/.test(key)) {
    const err = new Error('Configura STRIPE_SECRET_KEY en el servidor.');
    err.statusCode = 500;
    throw err;
  }
  return new Stripe(key, { maxNetworkRetries: 2 });
}

function getWebhookSecret() {
  const secret = (
    process.env.STRIPE_WEBHOOK_SECRET ||
    process.env.STRIPE_BOOKING_WEBHOOK_SECRET ||
    ''
  ).trim();
  if (!secret.startsWith('whsec_')) {
    const err = new Error('Configura STRIPE_WEBHOOK_SECRET en el servidor.');
    err.statusCode = 500;
    throw err;
  }
  return secret;
}

// 2. Validación de token Firebase, cotización y reserva temporal de noches
async function verifyGuestToken(authHeader) {
  ensureFirebase();
  const match = /^Bearer\s+(.+)$/i.exec(authHeader || '');
  if (!match) {
    const err = new Error('Inicia sesión para continuar con el pago.');
    err.statusCode = 401;
    throw err;
  }
  try {
    const decoded = await getAuth().verifyIdToken(match[1]);
    return {
      uid: decoded.uid,
      guestName: decoded.name || decoded.email || 'Viajero',
    };
  } catch (verifyError) {
    console.error(
      'verifyIdToken error:',
      verifyError && verifyError.code,
      verifyError && verifyError.message,
    );
    const err = new Error('Tu sesión expiró. Inicia sesión de nuevo.');
    err.statusCode = 401;
    throw err;
  }
}

function readBookingInput(data, now) {
  const { attemptId, hotelId, startDay, endDay, guests } = data ?? {};
  const parts = Object.fromEntries(
    BOOKING_DATE_FORMAT.formatToParts(now).map(({ type, value }) => [type, value]),
  );
  const today =
    Date.UTC(Number(parts.year), Number(parts.month) - 1, Number(parts.day)) /
    86400000;

  if (
    typeof attemptId !== 'string' ||
    !/^[a-zA-Z0-9_-]{12,64}$/.test(attemptId) ||
    typeof hotelId !== 'string' ||
    !/^[a-zA-Z0-9_-]{1,128}$/.test(hotelId) ||
    !Number.isSafeInteger(startDay) ||
    !Number.isSafeInteger(endDay) ||
    startDay < today ||
    endDay > today + 365 ||
    endDay <= startDay ||
    endDay - startDay > 14 ||
    !Number.isSafeInteger(guests) ||
    guests < 1 ||
    guests > 30
  ) {
    const err = new Error('Revisa las fechas y los huéspedes de la reserva.');
    err.statusCode = 400;
    throw err;
  }
  return { attemptId, hotelId, startDay, endDay, guests };
}

function quoteStay(hotel, input) {
  if (!hotel) {
    const err = new Error('El alojamiento ya no está disponible.');
    err.statusCode = 404;
    throw err;
  }
  if (input.guests > (hotel.maxGuests ?? 2)) {
    const err = new Error('El alojamiento no admite ese número de huéspedes.');
    err.statusCode = 400;
    throw err;
  }
  const nightlyRate = hotel.nightlyRate;
  const cleaningFee = hotel.cleaningFee ?? 0;
  if (
    !Number.isSafeInteger(nightlyRate) ||
    nightlyRate < 1 ||
    !Number.isSafeInteger(cleaningFee) ||
    cleaningFee < 0
  ) {
    const err = new Error('El precio del alojamiento no es válido.');
    err.statusCode = 400;
    throw err;
  }
  const subtotal = nightlyRate * (input.endDay - input.startDay);
  const serviceFee = Math.round(subtotal * 0.08);
  const amount = (subtotal + cleaningFee + serviceFee) * 100;
  if (!Number.isSafeInteger(amount) || amount < 1 || amount > 99999999) {
    const err = new Error('El total no se puede cobrar con Stripe.');
    err.statusCode = 400;
    throw err;
  }
  return {
    nightlyRate,
    cleaningFee,
    serviceFee,
    amount,
    currency: CURRENCY,
    hotelName: hotel.name,
    hotelLocation: hotel.location,
    ownerId: hotel.ownerId ?? null,
    propertyType: hotel.propertyType ?? 'hotel',
    imageUrl:
      Array.isArray(hotel.imageUrls) && hotel.imageUrls.length > 0
        ? hotel.imageUrls[0]
        : null,
  };
}

function nightReferences(hotelRef, { startDay, endDay }) {
  return Array.from({ length: endDay - startDay }, (_, index) =>
    hotelRef.collection('reservedNights').doc(String(startDay + index)),
  );
}

function bookedUnits(snapshot) {
  return snapshot.exists ? snapshot.get('bookedUnits') ?? 1 : 0;
}

async function prepareCheckout(db, uid, guestName, input, now) {
  const { attemptId, ...booking } = input;
  const id = createHash('sha256').update(`${uid}/${attemptId}`).digest('hex');
  const checkoutRef = db.collection('stripeBookingCheckouts').doc(id);
  const hotelRef = db.collection('hotels').doc(booking.hotelId);
  const nights = nightReferences(hotelRef, booking);

  const checkout = await db.runTransaction(async (transaction) => {
    const existing = (await transaction.get(checkoutRef)).data();
    if (existing) {
      if (Object.entries(booking).some(([k, v]) => existing[k] !== v)) {
        const err = new Error('Este intento pertenece a otra reserva.');
        err.statusCode = 409;
        throw err;
      }
      return existing;
    }

    const hotel = (await transaction.get(hotelRef)).data();
    const quote = quoteStay(hotel, booking);
    const capacity = Math.max(1, hotel.unitsAvailable ?? 1);
    const snapshots = await transaction.getAll(...nights);
    const counts = snapshots.map(bookedUnits);
    if (counts.some((count) => count >= capacity)) {
      const err = new Error('Hay noches sin disponibilidad.');
      err.statusCode = 409;
      throw err;
    }

    const record = {
      ...booking,
      ...quote,
      guestId: uid,
      guestName,
      status: 'pending_payment',
      expiresAt: Math.floor(now / 1000) + 3600,
    };
    transaction.create(checkoutRef, record);
    nights.forEach((night, index) =>
      transaction.set(
        night,
        { day: booking.startDay + index, bookedUnits: counts[index] + 1 },
        { merge: true },
      ),
    );
    return record;
  });

  return { checkoutRef, checkout };
}

async function settleCheckout(db, id, session, outcome) {
  const checkoutRef = db.collection('stripeBookingCheckouts').doc(id);
  await db.runTransaction(async (transaction) => {
    const checkout = (await transaction.get(checkoutRef)).data();
    if (!checkout || checkout.status !== 'pending_payment') return;
    if (
      session &&
      ((checkout.sessionId && checkout.sessionId !== session.id) ||
        session.currency !== checkout.currency ||
        session.amount_total !== checkout.amount)
    ) {
      throw new Error('Stripe session does not match the held booking');
    }

    const hotelRef = db.collection('hotels').doc(checkout.hotelId);
    if (outcome === 'confirmed') {
      const booking = {
        guestId: checkout.guestId,
        guestName: checkout.guestName,
        ...(checkout.ownerId ? { ownerId: checkout.ownerId } : {}),
        hotelId: checkout.hotelId,
        hotelName: checkout.hotelName,
        hotelLocation: checkout.hotelLocation,
        ...(checkout.imageUrl ? { imageUrl: checkout.imageUrl } : {}),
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
      transaction.create(
        db.collection('profiles').doc(checkout.guestId).collection('trips').doc(id),
        booking,
      );
      transaction.update(checkoutRef, {
        status: outcome,
        sessionId: session.id,
      });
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

// 3. Creación de sesión en Stripe Checkout y sincronización de estado
async function createCheckoutForGuest({ uid, guestName, body, baseUrl }) {
  ensureFirebase();
  const db = getFirestore();
  const stripe = getStripe();
  const now = Date.now();
  const input = readBookingInput(body, now);
  const { checkoutRef, checkout } = await prepareCheckout(
    db,
    uid,
    guestName,
    input,
    now,
  );

  if (checkout.status !== 'pending_payment') {
    return { checkoutId: checkoutRef.id, status: checkout.status };
  }

  const returnBase = `${baseUrl}/api/checkout-return`;
  let session;
  try {
    session = checkout.sessionId
      ? await stripe.checkout.sessions.retrieve(checkout.sessionId)
      : await stripe.checkout.sessions.create(
          {
            mode: 'payment',
            ui_mode: 'hosted_page',
            expires_at: checkout.expiresAt,
            success_url: `${returnBase}?status=success&checkout_id=${checkoutRef.id}&session_id={CHECKOUT_SESSION_ID}`,
            cancel_url: `${returnBase}?status=cancel`,
            metadata: { booking_checkout_id: checkoutRef.id },
            line_items: [
              {
                quantity: 1,
                price_data: {
                  currency: CURRENCY,
                  unit_amount: checkout.amount,
                  product_data: { name: `Reserva · ${checkout.hotelName}` },
                },
              },
            ],
          },
          { idempotencyKey: `booking-checkout-${checkoutRef.id}` },
        );
  } catch (error) {
    if (
      !checkout.sessionId &&
      ['StripeInvalidRequestError', 'StripeAuthenticationError', 'StripePermissionError'].includes(
        error.type,
      )
    ) {
      await settleCheckout(db, checkoutRef.id, null, 'failed');
      return { checkoutId: checkoutRef.id, status: 'failed' };
    }
    const err = new Error('No pudimos abrir Stripe. Reintenta el mismo pago.');
    err.statusCode = 502;
    throw err;
  }

  if (!checkout.sessionId) {
    await checkoutRef.update({ sessionId: session.id });
  }
  return {
    checkoutId: checkoutRef.id,
    status: checkout.status,
    checkoutUrl: session.status === 'open' ? session.url : null,
    amount: checkout.amount,
  };
}

async function syncCheckoutStatus(checkoutId, uid) {
  ensureFirebase();
  const db = getFirestore();
  const checkoutRef = db.collection('stripeBookingCheckouts').doc(checkoutId);
  const snapshot = await checkoutRef.get();
  const checkout = snapshot.data();
  if (!checkout) {
    const err = new Error('No encontramos esa reserva.');
    err.statusCode = 404;
    throw err;
  }
  if (uid && checkout.guestId !== uid) {
    const err = new Error('No tienes permiso para consultar esta reserva.');
    err.statusCode = 403;
    throw err;
  }
  if (checkout.status === 'pending_payment' && checkout.sessionId) {
    const stripe = getStripe();
    const session = await stripe.checkout.sessions.retrieve(checkout.sessionId);
    if (session.payment_status === 'paid') {
      await settleCheckout(db, checkoutId, session, 'confirmed');
      return 'confirmed';
    }
    if (session.status === 'expired') {
      await settleCheckout(db, checkoutId, null, 'expired');
      return 'expired';
    }
  }
  return checkout.status;
}

// 4. Procesamiento de webhooks firmados por Stripe
async function handleWebhook({ rawBody, signature }) {
  ensureFirebase();
  const db = getFirestore();
  const stripe = getStripe();
  const event = stripe.webhooks.constructEvent(
    rawBody,
    signature,
    getWebhookSecret(),
  );

  const session = event.data.object;
  const id = session?.metadata?.booking_checkout_id;
  if (session?.object !== 'checkout.session' || !/^[a-f0-9]{64}$/.test(id ?? '')) {
    return { ignored: true };
  }

  if (
    ['checkout.session.completed', 'checkout.session.async_payment_succeeded'].includes(
      event.type,
    ) &&
    session.payment_status === 'paid'
  ) {
    await settleCheckout(db, id, session, 'confirmed');
  } else if (
    event.type === 'checkout.session.expired' &&
    session.status === 'expired'
  ) {
    await settleCheckout(db, id, session, 'expired');
  } else if (event.type === 'checkout.session.async_payment_failed') {
    await settleCheckout(db, id, session, 'failed');
  }
  return { received: true };
}

function setCors(req, res) {
  const origin = req.headers.origin || '*';
  res.setHeader('Access-Control-Allow-Origin', origin);
  res.setHeader('Vary', 'Origin');
  res.setHeader('Access-Control-Allow-Methods', 'GET, POST, OPTIONS');
  res.setHeader('Access-Control-Allow-Headers', 'Content-Type, Authorization');
  res.setHeader('Access-Control-Max-Age', '86400');
}

function resolveBaseUrl(req) {
  const proto = req.headers['x-forwarded-proto'] || 'https';
  const host = req.headers['x-forwarded-host'] || req.headers.host;
  return `${proto}://${host}`;
}

async function readRawBody(req) {
  if (Buffer.isBuffer(req.body)) return req.body;
  if (typeof req.body === 'string') return Buffer.from(req.body, 'utf8');
  const chunks = [];
  for await (const chunk of req) {
    chunks.push(typeof chunk === 'string' ? Buffer.from(chunk) : chunk);
  }
  return Buffer.concat(chunks);
}

async function handleCreateCheckout(req, res) {
  setCors(req, res);
  if (req.method === 'OPTIONS') {
    return res.status(200).end();
  }
  if (req.method !== 'POST') {
    return res.status(405).json({ error: 'Method not allowed' });
  }

  try {
    const guest = await verifyGuestToken(req.headers.authorization);
    const rawBody = await readRawBody(req);
    const body = JSON.parse(rawBody.toString('utf8') || '{}');
    const result = await createCheckoutForGuest({
      uid: guest.uid,
      guestName: guest.guestName,
      body,
      baseUrl: resolveBaseUrl(req),
    });
    return res.status(200).json(result);
  } catch (error) {
    console.error('create-checkout error:', error && error.stack ? error.stack : error);
    const status = error.statusCode || 500;
    return res.status(status).json({
      error: error.message || 'No se pudo preparar el pago con Stripe.',
    });
  }
}

async function handleWebhookRequest(req, res) {
  if (req.method !== 'POST') return res.status(405).send('Method Not Allowed');

  let rawBody;
  try {
    rawBody = await readRawBody(req);
  } catch {
    return res.status(400).send('Invalid body');
  }

  try {
    await handleWebhook({
      rawBody,
      signature: req.headers['stripe-signature'],
    });
    return res.status(200).json({ received: true });
  } catch (error) {
    const status = error.type === 'StripeSignatureVerificationError' ? 400 : 500;
    return res.status(status).send(error.message || 'Webhook error');
  }
}

async function handleCheckoutStatus(req, res) {
  setCors(req, res);
  if (req.method === 'OPTIONS') {
    return res.status(200).end();
  }
  if (req.method !== 'GET') {
    return res.status(405).json({ error: 'Method not allowed' });
  }
  try {
    const guest = await verifyGuestToken(req.headers.authorization);
    const checkoutId = String(req.query?.checkoutId || '').trim();
    if (!/^[a-f0-9]{64}$/.test(checkoutId)) {
      return res.status(400).json({ error: 'Identificador de pago inválido.' });
    }
    const status = await syncCheckoutStatus(checkoutId, guest.uid);
    return res.status(200).json({ checkoutId, status });
  } catch (error) {
    console.error('checkout-status error:', error && error.stack ? error.stack : error);
    const status = error.statusCode || 500;
    return res.status(status).json({
      error: error.message || 'No se pudo verificar el estado del pago.',
    });
  }
}

async function handleCheckoutReturn(req, res) {
  const status = (req.query && req.query.status) || 'success';
  const checkoutId = String((req.query && req.query.checkout_id) || '').trim();
  const sessionId = String((req.query && req.query.session_id) || '').trim();
  const isSuccess = status === 'success';

  if (isSuccess && /^[a-f0-9]{64}$/.test(checkoutId) && sessionId.startsWith('cs_')) {
    try {
      await syncCheckoutStatus(checkoutId, null);
    } catch (error) {
      console.error('checkout-return sync error:', error && error.message ? error.message : error);
    }
  }

  const title = isSuccess ? '¡Pago recibido!' : 'Pago cancelado';
  const subtitle = isSuccess
    ? 'Tu reserva quedó confirmada. Ya puedes cerrar esta pestaña y regresar a Estancias & Hoteles.'
    : 'No se realizó ningún cargo. Ya puedes cerrar esta pestaña y volver a intentarlo desde la app.';
  const accent = isSuccess ? '#15803D' : '#501318';

  res.setHeader('Content-Type', 'text/html; charset=utf-8');
  return res.status(200).send(`<!doctype html>
<html lang="es">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1" />
  <title>${title} · Estancias &amp; Hoteles</title>
  <style>
    body {
      margin: 0; font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif;
      background: #FAF7F8; color: #252327; display: flex; min-height: 100vh;
      align-items: center; justify-content: center; padding: 24px;
    }
    .card {
      max-width: 420px; width: 100%; background: #fff; border-radius: 24px;
      padding: 32px 24px; text-align: center; box-shadow: 0 14px 34px rgba(0,0,0,0.08);
    }
    .badge {
      width: 58px; height: 58px; border-radius: 50%; margin: 0 auto 16px;
      background: ${accent}; color: #fff; display: flex; align-items: center;
      justify-content: center; font-size: 28px; font-weight: 800;
    }
    h1 { margin: 0 0 10px; font-size: 22px; }
    p { margin: 0 0 20px; font-size: 15px; line-height: 1.5; color: #615B63; }
    button {
      border: 0; border-radius: 14px; padding: 12px 20px; font-size: 15px;
      font-weight: 700; background: #501318; color: #fff; cursor: pointer;
    }
  </style>
</head>
<body>
  <div class="card">
    <div class="badge">${isSuccess ? '✓' : '✕'}</div>
    <h1>${title}</h1>
    <p>${subtitle}</p>
    <button onclick="window.close()">Cerrar esta pestaña</button>
  </div>
</body>
</html>`);
}

// 5. Documentación OpenAPI / Swagger UI y servidor HTTP principal
function buildOpenApiSpec(baseUrl) {
  return {
    openapi: '3.0.3',
    info: {
      title: 'Estancias & Hoteles · Stripe Backend API',
      version: '1.0.0',
      description:
        'Backend en Vercel para pagos de prueba con Stripe Checkout y sincronización con Firebase.',
    },
    servers: [{ url: baseUrl }],
    components: {
      securitySchemes: {
        FirebaseBearer: {
          type: 'http',
          scheme: 'bearer',
          bearerFormat: 'JWT',
          description: 'Firebase ID Token del usuario autenticado.',
        },
      },
    },
    paths: {
      '/health': {
        get: {
          summary: 'Estado del servidor',
          responses: {
            200: {
              description: 'Servidor activo',
              content: {
                'application/json': {
                  example: { ok: true },
                },
              },
            },
          },
        },
      },
      '/api/create-checkout': {
        post: {
          summary: 'Crear sesión de Stripe Checkout',
          security: [{ FirebaseBearer: [] }],
          requestBody: {
            required: true,
            content: {
              'application/json': {
                schema: {
                  type: 'object',
                  required: ['attemptId', 'hotelId', 'startDay', 'endDay', 'guests'],
                  properties: {
                    attemptId: { type: 'string', example: 'abc123attemptId456' },
                    hotelId: { type: 'string', example: 'hotel_demo_1' },
                    startDay: { type: 'integer', example: 20790 },
                    endDay: { type: 'integer', example: 20793 },
                    guests: { type: 'integer', example: 2 },
                  },
                },
              },
            },
          },
          responses: {
            200: { description: 'Sesión creada o recuperada' },
            401: { description: 'Token de Firebase inválido o ausente' },
            409: { description: 'Sin disponibilidad o conflicto de intento' },
          },
        },
      },
      '/api/checkout-status': {
        get: {
          summary: 'Consultar y sincronizar estado del pago',
          security: [{ FirebaseBearer: [] }],
          parameters: [
            {
              name: 'checkoutId',
              in: 'query',
              required: true,
              schema: { type: 'string', pattern: '^[a-f0-9]{64}$' },
            },
          ],
          responses: {
            200: { description: 'Estado actual de la reserva' },
            401: { description: 'No autorizado' },
            404: { description: 'Reserva no encontrada' },
          },
        },
      },
      '/api/checkout-return': {
        get: {
          summary: 'Página HTML de retorno desde Stripe Checkout',
          parameters: [
            {
              name: 'status',
              in: 'query',
              schema: { type: 'string', enum: ['success', 'cancel'] },
            },
            { name: 'checkout_id', in: 'query', schema: { type: 'string' } },
            { name: 'session_id', in: 'query', schema: { type: 'string' } },
          ],
          responses: {
            200: { description: 'Página HTML de confirmación o cancelación' },
          },
        },
      },
      '/api/webhook': {
        post: {
          summary: 'Webhook firmado de Stripe',
          parameters: [
            {
              name: 'stripe-signature',
              in: 'header',
              required: true,
              schema: { type: 'string' },
            },
          ],
          responses: {
            200: { description: 'Evento procesado' },
            400: { description: 'Firma de Stripe inválida' },
          },
        },
      },
    },
  };
}

function handleOpenApiJson(req, res) {
  setCors(req, res);
  return res.status(200).json(buildOpenApiSpec(resolveBaseUrl(req)));
}

function handleSwaggerDocs(req, res) {
  res.setHeader('Content-Type', 'text/html; charset=utf-8');
  return res.status(200).send(`<!doctype html>
<html lang="es">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1" />
  <title>API Docs · Estancias &amp; Hoteles</title>
  <link rel="stylesheet" href="https://unpkg.com/swagger-ui-dist@5/swagger-ui.css" />
</head>
<body>
  <div id="swagger-ui"></div>
  <script src="https://unpkg.com/swagger-ui-dist@5/swagger-ui-bundle.js"></script>
  <script>
    window.ui = SwaggerUIBundle({
      url: '/openapi.json',
      dom_id: '#swagger-ui',
      deepLinking: true
    });
  </script>
</body>
</html>`);
}

function enhanceResponse(res) {
  res.status = (code) => {
    res.statusCode = code;
    return res;
  };
  res.json = (data) => {
    res.setHeader('Content-Type', 'application/json; charset=utf-8');
    res.end(JSON.stringify(data));
  };
  res.send = (data) => {
    res.end(data);
  };
  return res;
}

const server = http.createServer(async (req, res) => {
  enhanceResponse(res);
  const url = new URL(req.url || '/', `http://${req.headers.host || 'localhost'}`);
  req.query = Object.fromEntries(url.searchParams.entries());

  if (url.pathname === '/health') {
    return res.status(200).json({ ok: true });
  }
  if (url.pathname === '/openapi.json') {
    return handleOpenApiJson(req, res);
  }
  if (url.pathname === '/docs' || url.pathname === '/') {
    return handleSwaggerDocs(req, res);
  }
  if (url.pathname === '/api/create-checkout') {
    return handleCreateCheckout(req, res);
  }
  if (url.pathname === '/api/webhook') {
    return handleWebhookRequest(req, res);
  }
  if (url.pathname === '/api/checkout-status') {
    return handleCheckoutStatus(req, res);
  }
  if (url.pathname === '/api/checkout-return') {
    return handleCheckoutReturn(req, res);
  }
  return res.status(404).json({ error: 'Not found' });
});

const port = Number(process.env.PORT || 3000);
server.listen(port, () => {
  console.log(`Stripe backend listening on port ${port}`);
});
