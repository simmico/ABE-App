import { sanitiseSingleLine, sanitiseText } from '../security/sanitiser.js';

/**
 * Multi-channel appointment confirmation and reminder dispatcher
 * (FCM Push default for Phase 1 soft launch; WhatsApp / Email gated via flags)
 * in UK/South African English with zero em-dashes.
 *
 * Security invariant: The 4-digit booking PIN is sent ONLY to the client's
 * notification channels and is NEVER included in any technician notification.
 */

export class AppointmentNotificationDispatcher {
  constructor({ transport, enableWhatsApp = false, enableEmail = false } = {}) {
    this.transport = transport || new InMemoryNotificationTransport();
    this.enableWhatsApp = Boolean(enableWhatsApp);
    this.enableEmail = Boolean(enableEmail);
  }

  async sendBookingConfirmedNotifications({
    bookingId,
    clientId,
    clientName,
    clientEmail,
    clientPhone,
    techId,
    techName,
    venueName,
    venueAddress,
    city,
    scheduledAtIso,
    amountPaidZarCents,
    clientBookingPin,
  }) {
    const safeBookingId = sanitiseSingleLine(String(bookingId || ''), 128);
    const safeCity = sanitiseSingleLine(String(city || ''), 10);
    const safeScheduledAt = sanitiseSingleLine(String(scheduledAtIso || ''), 64);
    const safeClientName = sanitiseSingleLine(clientName || 'Client', 80);
    const safeTechName = sanitiseSingleLine(techName || 'your nail technician', 80);
    const safeVenueName = sanitiseSingleLine(venueName, 140);
    const safeAddress = sanitiseSingleLine(venueAddress, 240);
    const safeEmail = sanitiseSingleLine(String(clientEmail || clientId), 160);
    const safePhone = sanitiseSingleLine(String(clientPhone || clientId), 32);
    const safePin = sanitiseSingleLine(String(clientBookingPin || ''), 8);
    const amountZar = (Number(amountPaidZarCents || 0) / 100).toFixed(2);

    if (!/^\d{4}$/.test(safePin)) {
      throw new Error('A valid 4-digit client booking PIN is required for confirmation notifications.');
    }

    const clientReminderMessages = [
      {
        channel: 'push',
        recipientId: clientId,
        bookingId: safeBookingId,
        title: 'Booking Confirmed at ' + safeVenueName,
        body: sanitiseText(
          `Hi ${safeClientName}, your appointment with ${safeTechName} in ${safeCity} is confirmed ` +
            `(R${amountZar} paid). Your private 4-digit start PIN is ${safePin}.`,
          400
        ),
        metadata: {
          type: 'booking_confirmed',
          bookingId: safeBookingId,
          pinIncluded: true,
        },
      },
    ];

    if (this.enableWhatsApp) {
      clientReminderMessages.push({
        channel: 'whatsapp',
        recipientId: safePhone,
        bookingId: safeBookingId,
        templateName: 'glossit_booking_confirmed_client_za',
        body: sanitiseText(
          `Glossit: Confirmed with ${safeTechName} at ${safeVenueName} ` +
            `(${safeAddress}) on ${safeScheduledAt}. Private start PIN: ${safePin}. ` +
            'Share this PIN only when you are seated at the venue.',
          500
        ),
        metadata: {
          type: 'booking_confirmed',
          bookingId: safeBookingId,
          pinIncluded: true,
        },
      });
    }

    if (this.enableEmail) {
      clientReminderMessages.push({
        channel: 'email',
        recipientId: safeEmail,
        bookingId: safeBookingId,
        subject: sanitiseSingleLine(
          `Glossit Booking Confirmed (${safeCity}) - ${safeVenueName}`,
          180
        ),
        body:
          `Hi ${safeClientName},\n\n` +
          `Your Glossit nail booking (${safeBookingId}) with ${safeTechName} is confirmed.\n` +
          `Venue: ${safeVenueName}, ${safeAddress} (${safeCity})\n` +
          `When: ${safeScheduledAt}\n` +
          `Upfront Payment: R${amountZar}\n` +
          `Your Private 4-Digit Start PIN: ${safePin}\n\n` +
          'Important: Appointments take place strictly at verified commercial venues.',
        metadata: {
          type: 'booking_confirmed',
          bookingId: safeBookingId,
          pinIncluded: true,
        },
      });
    }

    // Tech receives confirmation WITHOUT the 4-digit PIN.
    const techNotification = {
      channel: 'push',
      recipientId: techId,
      bookingId: safeBookingId,
      title: 'New Confirmed Booking (' + safeCity + ')',
      body: sanitiseText(
        `${safeClientName} booked with you at ${safeVenueName} for ${safeScheduledAt}. ` +
          'Verify your biometrics and request the client PIN upon arrival.',
        400
      ),
      metadata: {
        type: 'tech_booking_confirmed',
        bookingId: safeBookingId,
        pinIncluded: false,
      },
    };

    const scheduledReminders = this.buildPreAppointmentReminders({
      bookingId: safeBookingId,
      clientId,
      clientName: safeClientName,
      clientPhone: safePhone,
      techName: safeTechName,
      venueName: safeVenueName,
      venueAddress: safeAddress,
      scheduledAtIso: safeScheduledAt,
    });

    const dispatched = [];
    for (const msg of [...clientReminderMessages, techNotification]) {
      dispatched.push(await this.transport.sendImmediate(msg));
    }
    const queuedReminders = [];
    for (const reminder of scheduledReminders) {
      queuedReminders.push(await this.transport.scheduleReminder(reminder));
    }

    return { dispatched, queuedReminders };
  }

  buildPreAppointmentReminders({
    bookingId,
    clientId,
    clientName,
    clientPhone,
    techName,
    venueName,
    venueAddress,
    scheduledAtIso,
  }) {
    const startMs = Date.parse(scheduledAtIso);
    if (Number.isNaN(startMs)) {
      return [];
    }

    const channels24h = this.enableWhatsApp ? ['push', 'whatsapp'] : ['push'];

    return [
      {
        id: `rem_24h_${bookingId}`,
        bookingId,
        clientId,
        channels: channels24h,
        recipientPhone: clientPhone || null,
        sendAtIso: new Date(startMs - 24 * 60 * 60 * 1000).toISOString(),
        message: sanitiseSingleLine(
          `Reminder for ${clientName}: Your Glossit nail appointment with ${techName} is tomorrow at ` +
            `${venueName} (${venueAddress}). Check your app for your 4-digit start PIN.`,
          400
        ),
        status: 'scheduled',
      },
      {
        id: `rem_2h_${bookingId}`,
        bookingId,
        clientId,
        channels: ['push'],
        recipientPhone: clientPhone || null,
        sendAtIso: new Date(startMs - 2 * 60 * 60 * 1000).toISOString(),
        message: sanitiseSingleLine(
          `See you in 2 hours at ${venueName} (${venueAddress}). Have your 4-digit Glossit start PIN ready.`,
          400
        ),
        status: 'scheduled',
      },
    ];
  }
}

const NON_SENDABLE_BOOKING_STATUSES = new Set([
  'cancelled_by_client',
  'cancelled_by_tech',
  'no_show_review',
  'completed',
]);

export class ScheduledReminderJob {
  constructor({ store, messaging, nowFn = () => new Date() } = {}) {
    this.store = store;
    this.messaging = messaging;
    this.nowFn = nowFn;
  }

  async run() {
    const nowIso = this.nowFn().toISOString();
    const dueReminders = await this.store.listDueScheduledReminders(nowIso);
    let sentCount = 0;
    let skippedCount = 0;

    for (const reminder of dueReminders) {
      if (typeof this.store.getBooking === 'function' && reminder.bookingId) {
        const booking = await this.store.getBooking(reminder.bookingId);
        if (!booking || NON_SENDABLE_BOOKING_STATUSES.has(booking.status)) {
          await this.store.markReminderStatus(reminder.id, {
            status: 'cancelled',
            processedAtIso: nowIso,
          });
          skippedCount++;
          continue;
        }
      }

      const user = await this.store.getUser(reminder.clientId);
      const token = user?.fcmToken ? String(user.fcmToken).trim() : '';
      const remindersOptIn = user?.bookingRemindersEnabled !== false;
      if (!token || !remindersOptIn) {
        await this.store.markReminderStatus(reminder.id, {
          status: 'skipped_no_token',
          processedAtIso: nowIso,
        });
        skippedCount++;
        continue;
      }

      await this.messaging.send({
        token,
        notification: {
          title: 'Glossit Appointment Reminder',
          body: reminder.message,
        },
        data: {
          bookingId: String(reminder.bookingId || ''),
          reminderId: String(reminder.id || ''),
          type: 'booking_reminder',
        },
      });
      await this.store.markReminderStatus(reminder.id, {
        status: 'sent',
        sentAtIso: nowIso,
      });
      sentCount++;
    }

    return {
      processedCount: dueReminders.length,
      sentCount,
      skippedCount,
      nowIso,
    };
  }
}

export class InMemoryNotificationTransport {
  constructor() {
    this.sentMessages = [];
    this.scheduledReminders = [];
  }

  async sendImmediate(message) {
    const record = { ...message, sentAtIso: new Date().toISOString() };
    this.sentMessages.push(record);
    return record;
  }

  async scheduleReminder(reminder) {
    const idx = this.scheduledReminders.findIndex((r) => r.id === reminder.id);
    if (idx >= 0) {
      this.scheduledReminders[idx] = reminder;
    } else {
      this.scheduledReminders.push(reminder);
    }
    return reminder;
  }
}
