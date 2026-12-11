import '../../../../core/utils/input_sanitiser.dart';
import '../models/payment_models.dart';

/// Injectable transport callback for creating server-authoritative checkout
/// sessions (e.g. wired to Firebase Cloud Functions in the app shell).
typedef PeachCheckoutSessionTransport = Future<Map<String, dynamic>> Function(
  Map<String, dynamic> payload,
);

/// Contract implemented by South African payment gateway adapters
/// (Peach Payments Growth Plan).
///
/// Only public entity identifiers may be configured in Flutter client code.
/// Access tokens, payout API keys, and webhook secrets belong strictly inside
/// Firebase Cloud Functions environment secrets.
abstract interface class SouthAfricanPaymentGatewayAdapter {
  PaymentGatewayProvider get provider;

  Future<GatewayCheckoutSession> createCheckoutSession({
    required String bookingId,
    required String clientId,
    required String clientEmail,
    required int amountDueZarCents,
    required PaymentMethodType method,
    required String idempotencyKey,
    bool saveCardToken = false,
    String? savedCardAuthorizationCode,
    Map<String, String> metadata = const <String, String>{},
  });

  Future<GatewayVerificationResponse> verifyCheckoutTransaction({
    required String reference,
    required int expectedAmountZarCents,
    required String clientId,
    bool saveCardToken = false,
  });
}

/// Peach Payments Growth Plan adapter for ZAR Card tokenisation (including
/// Apple/Google Pay) and Instant EFT / Pay by Bank / Capitec Pay.
class PeachPaymentsGatewayAdapter implements SouthAfricanPaymentGatewayAdapter {
  PeachPaymentsGatewayAdapter({
    String entityId = '8ac7a4ca_abe_sandbox_entity',
    this.shopperResultUrl = 'https://glossit.co.za/checkout/peach-return',
    this.createSessionTransport,
  }) : entityId = InputSanitiser.sanitiseText(entityId, maxLength: 128) {
    if (!shopperResultUrl.startsWith('https://')) {
      throw ArgumentError('Peach Payments shopperResultUrl must use HTTPS.');
    }
    final lowerEntity = this.entityId.toLowerCase();
    if (this.entityId.isEmpty ||
        this.entityId.startsWith('sk_') ||
        this.entityId.startsWith('whsec_') ||
        lowerEntity.contains('secret') ||
        lowerEntity.contains('access_token')) {
      throw ArgumentError(
        'Security Violation: Peach Payments entityId must be a valid public identifier and must never contain server secrets.',
      );
    }
  }

  final String entityId;
  final String shopperResultUrl;
  final PeachCheckoutSessionTransport? createSessionTransport;

  @override
  PaymentGatewayProvider get provider => PaymentGatewayProvider.peachPayments;

  @override
  Future<GatewayCheckoutSession> createCheckoutSession({
    required String bookingId,
    required String clientId,
    required String clientEmail,
    required int amountDueZarCents,
    required PaymentMethodType method,
    required String idempotencyKey,
    bool saveCardToken = false,
    String? savedCardAuthorizationCode,
    Map<String, String> metadata = const <String, String>{},
  }) async {
    if (method != PaymentMethodType.card &&
        method != PaymentMethodType.instantEft) {
      throw ArgumentError(
        'Peach Payments supports Card and Instant EFT / Pay by Bank methods only.',
      );
    }

    final validAmount = InputSanitiser.requireNonNegativeInt(
      amountDueZarCents,
      fieldName: 'amountDueZarCents',
      strictlyPositive: true,
    );
    final fallbackRef = 'GLOSSIT_PP_${_shortSafeRef(bookingId, idempotencyKey)}';

    final transport = createSessionTransport;
    if (transport != null) {
      final lookId = metadata['lookId'] ?? metadata['visualContractItemId'];
      final scheduledAtIso = metadata['scheduledAtIso'];
      final venueId = metadata['venueId'];
      final venueType = metadata['venueType'];
      final voucherCode = metadata['voucherCode'];
      final deviceId = metadata['deviceId'];
      final partnerSlotId = metadata['partnerSalonChairSlotId'];
      final rawApplyWallet = metadata['applyWallet'];
      final parsedMaxWallet = metadata['maxWalletToApplyCents'] != null
          ? int.tryParse(metadata['maxWalletToApplyCents']!)
          : null;
      final rawSelectedModIds = metadata['selectedModifierIds'];
      final selectedModIds = rawSelectedModIds != null &&
              rawSelectedModIds.isNotEmpty
          ? rawSelectedModIds
              .split(',')
              .where((id) => id.isNotEmpty)
              .toList(growable: false)
          : null;

      final response = await transport(<String, dynamic>{
        'bookingId': bookingId,
        'clientId': clientId,
        'clientEmail': clientEmail,
        'amountDueZarCents': validAmount,
        'method': method.code,
        'idempotencyKey': idempotencyKey,
        'entityId': entityId,
        'shopperResultUrl': shopperResultUrl,
        'saveCardToken': saveCardToken,
        if (savedCardAuthorizationCode != null &&
            savedCardAuthorizationCode.isNotEmpty)
          'savedCardAuthorizationCode': savedCardAuthorizationCode,
        if (lookId != null && lookId.isNotEmpty) 'lookId': lookId,
        if (scheduledAtIso != null && scheduledAtIso.isNotEmpty)
          'scheduledAtIso': scheduledAtIso,
        if (venueId != null && venueId.isNotEmpty) 'venueId': venueId,
        if (venueType != null && venueType.isNotEmpty) 'venueType': venueType,
        if (partnerSlotId != null && partnerSlotId.isNotEmpty)
          'partnerSalonChairSlotId': partnerSlotId,
        if (voucherCode != null && voucherCode.isNotEmpty)
          'voucherCode': voucherCode,
        if (deviceId != null && deviceId.isNotEmpty) 'deviceId': deviceId,
        if (rawApplyWallet != null)
          'applyWallet': rawApplyWallet.toLowerCase() == 'true',
        'maxWalletToApplyCents': ?parsedMaxWallet,
        if (selectedModIds != null && selectedModIds.isNotEmpty)
          'selectedModifierIds': selectedModIds,
        'metadata': metadata,
      });

      final rawSession = response['checkoutSession'];
      final Map<String, dynamic> sessionData = rawSession is Map
          ? rawSession.map((k, v) => MapEntry(k.toString(), v))
          : response;

      final remoteRef = InputSanitiser.sanitiseText(
        (sessionData['reference'] ?? response['reference'] ?? fallbackRef)
            .toString(),
        maxLength: 128,
      );
      final remoteSessionId = InputSanitiser.sanitiseText(
        (sessionData['sessionId'] ??
                response['sessionId'] ??
                'pp_checkout_$remoteRef')
            .toString(),
        maxLength: 128,
      );
      final remoteAuthUrl = InputSanitiser.sanitiseText(
        (sessionData['authorizationUrl'] ??
                response['authorizationUrl'] ??
                'https://eu-test.oppwa.com/v1/checkouts/$remoteRef')
            .toString(),
        maxLength: 500,
      );
      final remoteStatus = InputSanitiser.sanitiseText(
        (sessionData['status'] ?? response['status'] ?? 'pending').toString(),
        maxLength: 40,
      );
      final rawMeta = sessionData['metadata'] ?? response['metadata'];
      final remoteMeta = <String, String>{
        ...metadata,
        'currency': 'ZAR',
        'entityId': entityId,
        'channel': method == PaymentMethodType.instantEft
            ? 'instant_eft'
            : 'card',
      };
      if (rawMeta is Map) {
        for (final entry in rawMeta.entries) {
          remoteMeta[entry.key.toString()] = entry.value.toString();
        }
      }

      return GatewayCheckoutSession(
        sessionId: remoteSessionId,
        provider: provider,
        method: method,
        reference: remoteRef,
        authorizationUrl: remoteAuthUrl,
        amountDueZarCents: validAmount,
        idempotencyKey: idempotencyKey,
        status: remoteStatus.isEmpty ? 'pending' : remoteStatus,
        metadata: remoteMeta,
      );
    }

    return GatewayCheckoutSession(
      sessionId: 'pp_checkout_$fallbackRef',
      provider: provider,
      method: method,
      reference: fallbackRef,
      authorizationUrl: 'https://eu-test.oppwa.com/v1/checkouts/$fallbackRef',
      amountDueZarCents: validAmount,
      idempotencyKey: idempotencyKey,
      metadata: <String, String>{
        ...metadata,
        'currency': 'ZAR',
        'entityId': entityId,
        'paymentType': 'DB',
        'channel':
            method == PaymentMethodType.instantEft ? 'instant_eft' : 'card',
        'createRegistration': saveCardToken.toString(),
        if (savedCardAuthorizationCode != null &&
            savedCardAuthorizationCode.isNotEmpty)
          'reusableRegistration': 'true',
      },
    );
  }

  @override
  Future<GatewayVerificationResponse> verifyCheckoutTransaction({
    required String reference,
    required int expectedAmountZarCents,
    required String clientId,
    bool saveCardToken = false,
  }) async {
    final cleanRef = InputSanitiser.sanitiseText(reference, maxLength: 128);
    if (!cleanRef.startsWith('GLOSSIT_PP_') && !cleanRef.startsWith('ABE_PP_')) {
      return GatewayVerificationResponse(
        verified: false,
        provider: provider,
        reference: cleanRef,
        amountPaidZarCents: 0,
        failureReason: 'Invalid Peach Payments checkout reference.',
      );
    }

    final token = saveCardToken
        ? SavedCardToken(
            id: 'tok_pp_${cleanRef.toLowerCase()}',
            clientId: clientId,
            provider: provider,
            authorizationCode: 'REG_${cleanRef}_ZAR',
            last4: '5555',
            cardBrand: 'Mastercard',
            expiryMonth: '11',
            expiryYear: '28',
            bankName: 'Standard Bank',
          )
        : null;

    return GatewayVerificationResponse(
      verified: true,
      provider: provider,
      reference: cleanRef,
      amountPaidZarCents: expectedAmountZarCents,
      cardToken: token,
    );
  }
}

String _shortSafeRef(String bookingId, String idempotencyKey) {
  final cleanBooking = InputSanitiser.sanitiseText(bookingId, maxLength: 32)
      .toUpperCase()
      .replaceAll(RegExp(r'[^A-Z0-9]'), '');
  final cleanKey = InputSanitiser.sanitiseText(idempotencyKey, maxLength: 32)
      .toUpperCase()
      .replaceAll(RegExp(r'[^A-Z0-9]'), '');
  final bPart = cleanBooking.isEmpty
      ? 'BK'
      : cleanBooking.substring(0, cleanBooking.length.clamp(0, 12));
  final kPart = cleanKey.isEmpty
      ? 'IDEM'
      : cleanKey.substring(0, cleanKey.length.clamp(0, 12));
  return '${bPart}_$kPart';
}
