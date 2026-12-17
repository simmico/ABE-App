import crypto from 'node:crypto';

/**
 * Timing-safe cryptographic webhook signature verification for South African
 * payment gateway:
 * - Peach Payments (Growth Plan): `x-peach-signature` (HMAC-SHA256 hex)
 */

function timingSafeHexEquals(expectedHex, providedHex) {
  if (typeof providedHex !== 'string' || typeof expectedHex !== 'string') {
    return false;
  }
  const cleanProvided = providedHex.trim().toLowerCase().replace(/^sha256=|^sha512=/, '');
  const cleanExpected = expectedHex.trim().toLowerCase();

  if (
    cleanProvided.length === 0 ||
    cleanProvided.length !== cleanExpected.length ||
    !/^[0-9a-f]+$/.test(cleanProvided)
  ) {
    return false;
  }

  const expectedBuf = Buffer.from(cleanExpected, 'hex');
  const providedBuf = Buffer.from(cleanProvided, 'hex');
  if (expectedBuf.length !== providedBuf.length) {
    return false;
  }
  return crypto.timingSafeEqual(expectedBuf, providedBuf);
}

export function computeHmacSignature(algorithm, rawBody, secret) {
  if (!secret || typeof secret !== 'string') {
    throw new Error('Webhook signing secret is not configured.');
  }
  const bodyBuffer = Buffer.isBuffer(rawBody)
    ? rawBody
    : Buffer.from(typeof rawBody === 'string' ? rawBody : JSON.stringify(rawBody), 'utf8');
  return crypto.createHmac(algorithm, secret).update(bodyBuffer).digest('hex');
}

export function verifyPeachSignature(rawBody, signatureHeader, secret) {
  if (!signatureHeader) return false;
  const expected = computeHmacSignature('sha256', rawBody, secret);
  return timingSafeHexEquals(expected, signatureHeader);
}

/**
 * Peach Payments Checkout / Payment Links HMAC-SHA256 webhook signature:
 * message = `${x-webhook-timestamp}.${x-webhook-id}.${webhookUrl}.${rawBody}`
 */
export function verifyPeachCheckoutWebhookSignature({
  rawBody,
  headers = {},
  secret,
  webhookUrl,
}) {
  const sig = headers['x-webhook-signature'] || headers['X-Webhook-Signature'];
  const timestamp = headers['x-webhook-timestamp'] || headers['X-Webhook-Timestamp'];
  const webhookId = headers['x-webhook-id'] || headers['X-Webhook-Id'];
  if (!sig || !timestamp || !webhookId || !webhookUrl) {
    return false;
  }
  const rawText = Buffer.isBuffer(rawBody) ? rawBody.toString('utf8') : String(rawBody || '');
  const message = `${timestamp}.${webhookId}.${webhookUrl}.${rawText}`;
  const expected = computeHmacSignature('sha256', message, secret);
  return timingSafeHexEquals(expected, sig);
}

/**
 * Peach Payments OPPWA AES-256-GCM encrypted webhook decryption:
 * uses X-Initialization-Vector, X-Authentication-Tag, and 64-char hex secret.
 */
export function decryptPeachEncryptedWebhook({ rawBody, ivHex, authTagHex, secretHex }) {
  if (!ivHex || !authTagHex || !secretHex) {
    throw new Error('Missing AES-256-GCM webhook decryption headers or secret.');
  }
  const cleanSecret = String(secretHex).trim();
  if (!/^[0-9a-fA-F]{64}$/.test(cleanSecret)) {
    throw new Error('Encrypted Peach webhook secret must be a 64-character hex key.');
  }
  const rawText = Buffer.isBuffer(rawBody) ? rawBody.toString('utf8').trim() : String(rawBody || '').trim();
  let cipherHex = rawText;
  if (rawText.startsWith('{')) {
    const wrapper = JSON.parse(rawText);
    cipherHex = String(wrapper.encryptedBody || '');
  }
  if (!cipherHex || !/^[0-9a-fA-F]+$/.test(cipherHex)) {
    throw new Error('Invalid encrypted webhook body.');
  }
  const decipher = crypto.createDecipheriv(
    'aes-256-gcm',
    Buffer.from(cleanSecret, 'hex'),
    Buffer.from(String(ivHex).trim(), 'hex')
  );
  decipher.setAuthTag(Buffer.from(String(authTagHex).trim(), 'hex'));
  const decrypted = Buffer.concat([
    decipher.update(Buffer.from(cipherHex, 'hex')),
    decipher.final(),
  ]);
  return decrypted.toString('utf8');
}

export function verifyGatewayWebhookSignature({
  provider,
  rawBody,
  signatureHeader,
  headers = null,
  webhookUrl = '',
  secret,
}) {
  if (provider !== 'peach_payments') {
    const err = new Error(
      `Unsupported payment webhook provider "${provider}". Glossit accepts peach_payments only.`
    );
    err.statusCode = 400;
    throw err;
  }
  if (signatureHeader) {
    return verifyPeachSignature(rawBody, signatureHeader, secret);
  }
  if (headers && (headers['x-webhook-signature'] || headers['X-Webhook-Signature'])) {
    return verifyPeachCheckoutWebhookSignature({ rawBody, headers, secret, webhookUrl });
  }
  return false;
}
