// Cloud Functions de respaldo (para plan Blaze o emulador local): notificaciones push al crear/cancelar reservas.
const { initializeApp } = require('firebase-admin/app');
const { FieldValue, getFirestore } = require('firebase-admin/firestore');
const { getMessaging } = require('firebase-admin/messaging');
const { logger } = require('firebase-functions');
const { onDocumentWritten } = require('firebase-functions/v2/firestore');

initializeApp();

Object.assign(exports, require('./stripe-booking'));

exports.sendBookingPush = onDocumentWritten(
  'hotels/{hotelId}/bookings/{bookingId}',
  async (event) => {
    if (process.env.GCLOUD_PROJECT === 'demo-bookingapp-stripe') return;
    const before = event.data?.before;
    const after = event.data?.after;
    if (!after?.exists) return;

    const booking = after.data();
    const previous = before?.data();
    const status = booking.status ?? 'confirmed';
    const created = !previous && status === 'confirmed';
    const cancelled =
      previous &&
      (previous.status ?? 'confirmed') === 'confirmed' &&
      status === 'cancelled' &&
      previous.guestId === booking.guestId;
    if ((!created && !cancelled) || typeof booking.guestId !== 'string' ||
        !booking.guestId || booking.guestId.includes('/')) return;

    const db = getFirestore();
    const hotelRef = after.ref.parent.parent;
    const tripRef = db.collection('profiles').doc(booking.guestId)
      .collection('trips').doc(event.params.bookingId);
    const [hotel, trip, currentBooking] = await db.getAll(hotelRef, tripRef, after.ref);
    const tripData = trip.data();
    if (!hotel.exists || !currentBooking.exists ||
        (currentBooking.get('status') ?? 'confirmed') !== status ||
        currentBooking.get('guestId') !== booking.guestId ||
        tripData?.guestId !== booking.guestId ||
        tripData.hotelId !== event.params.hotelId ||
        tripData.startDay !== booking.startDay || tripData.endDay !== booking.endDay ||
        tripData.status !== status) return;

    const ownerId = hotel.get('ownerId');
    const recipients = new Map([
      [booking.guestId, created ? 'Tu reserva se confirmó' : 'Tu reserva se canceló'],
    ]);
    if (typeof ownerId === 'string' && ownerId && !recipients.has(ownerId)) {
      recipients.set(ownerId, created ? 'Tienes una nueva reserva' : 'Se canceló una reserva');
    }

    // Firestore may deliver the same write more than once.
    // Reserve each status once before attempting delivery.
    try {
      await after.ref.collection('pushDelivery').doc(status).create({
        createdAt: FieldValue.serverTimestamp(),
      });
    } catch (error) {
      if (error.code === 6) return; // Firestore ALREADY_EXISTS
      throw error;
    }

    await Promise.all([...recipients].map(async ([uid, title]) => {
      const devices = await db.collection('bookingPushDevices')
        .where('uid', '==', uid).get();
      await Promise.all(devices.docs.map(async (device) => {
        try {
          await getMessaging().send({
            fid: device.id,
            notification: {
              title,
              body: 'Abre la app para consultar los detalles.',
            },
          });
        } catch (error) {
          if (error.code === 'messaging/installation-id-not-registered' ||
              error.code === 'messaging/registration-token-not-registered') {
            await device.ref.delete({ lastUpdateTime: device.updateTime })
              .catch((deleteError) => {
                if (deleteError.code !== 9) throw deleteError;
              });
            return;
          }
          logger.warn('Could not send a booking notification', {
            bookingId: event.params.bookingId,
            errorCode: error.code,
          });
        }
      }));
    }));
  },
);
