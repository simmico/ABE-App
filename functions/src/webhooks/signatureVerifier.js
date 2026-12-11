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

export function verifyGatewayWebhookSignature({
  provider,
  rawBody,
  signatureHeader,
  secret,
}) {
  if (provider !== 'peach_payments') {
    const err = new Error(
      `Unsupported payment webhook provider "${provider}". Glossit accepts peach_payments only.`
    );
    err.statusCode = 400;
    throw err;
  }
  return verifyPeachSignature(rawBody, signatureHeader, secret);
}
