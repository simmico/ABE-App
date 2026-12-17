import crypto from 'node:crypto';
import { sanitiseSingleLine } from '../security/sanitiser.js';

function makeError(message, statusCode = 400, code = 'invalid-argument') {
  const err = new Error(message);
  err.statusCode = statusCode;
  err.code = code;
  return err;
}

function extractBeneficiaryFromWallet(wallet) {
  const rawId = String(wallet.id || '');
  const strippedId = rawId.replace(/^(tech_|salon_)/, '');
  const beneficiaryId = wallet.techId || wallet.salonOwnerId || strippedId;
  const beneficiaryType =
    wallet.beneficiaryType === 'salon_partner' || rawId.startsWith('salon_')
      ? 'salon_partner'
      : 'tech';
  return { beneficiaryId, beneficiaryType };
}

const DEFAULT_PEACH_PAYOUT_BASE_URL = 'https://sandbox-payouts.peachpayments.com';
const DEFAULT_PEACH_OAUTH_URL = 'https://sandbox-dashboard.peachpayments.com/api/oauth/token';

const BRANCH_TO_PEACH_BANK = Object.freeze({
  '250655': 'FNB',
  '051001': 'STANDARD BANK',
  '632005': 'ABSA',
  '198765': 'NEDBANK',
  '470010': 'CAPITEC BANK',
  '450105': 'CAPITEC BUSINESS',
  '580105': 'INVESTEC BANK LIMITED',
  '678910': 'TYMEBANK',
  '679000': 'DISCOVERY BANK',
});

const BANK_NAME_ALIASES = Object.freeze({
  FNB: 'FNB',
  'FIRST NATIONAL BANK': 'FNB',
  'STANDARD BANK': 'STANDARD BANK',
  SBSA: 'STANDARD BANK',
  ABSA: 'ABSA',
  NEDBANK: 'NEDBANK',
  CAPITEC: 'CAPITEC BANK',
  'CAPITEC BANK': 'CAPITEC BANK',
  'CAPITEC BUSINESS': 'CAPITEC BUSINESS',
  INVESTEC: 'INVESTEC BANK LIMITED',
  'INVESTEC BANK': 'INVESTEC BANK LIMITED',
  'INVESTEC BANK LIMITED': 'INVESTEC BANK LIMITED',
  TYMEBANK: 'TYMEBANK',
  'DISCOVERY BANK': 'DISCOVERY BANK',
});

function isRealPayoutCredential(value) {
  const clean = String(value || '').trim();
  if (!clean) return false;
  return !/^(sandbox_peach_|emulator_test_|replace_with_)/i.test(clean);
}

export function normalizePeachBankName(bankName, branchCode) {
  const upper = sanitiseSingleLine(String(bankName || ''), 64).toUpperCase();
  if (BANK_NAME_ALIASES[upper]) {
    return BANK_NAME_ALIASES[upper];
  }
  if (BRANCH_TO_PEACH_BANK[branchCode]) {
    return BRANCH_TO_PEACH_BANK[branchCode];
  }
  return upper || 'STANDARD BANK';
}

export function normalizeSaBranchCode(rawBranchCode) {
  const digits = String(rawBranchCode || '').trim();
  if (!/^\d{5,6}$/.test(digits)) {
    throw makeError('Branch code must be 6 digits (universal SA branch code).', 400);
  }
  return digits.padStart(6, '0');
}

export function buildPeachRealtimeEftPayoutItem({
  payoutId,
  reference,
  merchantReference,
  amountCents,
  accountNumber,
  branchCode,
  bankName,
  accountHolder,
}) {
  const resolvedPayoutId = String(payoutId || crypto.randomUUID()).toLowerCase();
  if (!/^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/.test(resolvedPayoutId)) {
    throw makeError('Peach payoutId must be a valid lowercase UUID v4.', 400);
  }
  if (!Number.isInteger(amountCents) || amountCents <= 0) {
    throw makeError('Peach payout amount must be a positive integer in cents.', 400);
  }
  const normalizedBranch = normalizeSaBranchCode(branchCode);
  const cleanHolder = sanitiseSingleLine(String(accountHolder || ''), 50);
  if (cleanHolder.length < 2) {
    throw makeError('Peach payout accountHolder must be at least 2 characters.', 400);
  }
  const cleanAccount = sanitiseSingleLine(String(accountNumber || ''), 50).replace(/\s+/g, '');
  if (!/^\d{6,20}$/.test(cleanAccount)) {
    throw makeError('Peach payout accountNumber must contain 6..20 digits.', 400);
  }

  return {
    payoutId: resolvedPayoutId,
    payoutMethod: 'realtime-eft',
    reference: sanitiseSingleLine(String(reference || 'Glossit payout'), 30),
    merchantReference: sanitiseSingleLine(String(merchantReference || resolvedPayoutId), 50),
    currency: 'ZAR',
    amount: amountCents,
    accountNumber: cleanAccount,
    branchCode: normalizedBranch,
    bankName: normalizePeachBankName(bankName, normalizedBranch),
    accountHolder: cleanHolder,
  };
}

export class PeachPayoutAdapter {
  constructor({
    apiKey = '',
    merchantId = '',
    baseUrl = process.env.PEACH_PAYOUT_BASE_URL || DEFAULT_PEACH_PAYOUT_BASE_URL,
    oauthTokenUrl = process.env.PEACH_OAUTH_TOKEN_URL || DEFAULT_PEACH_OAUTH_URL,
    fetchFn = null,
  } = {}) {
    this.apiKey = String(apiKey || '').trim();
    this.merchantId = String(merchantId || '').trim();
    this.baseUrl = String(baseUrl || DEFAULT_PEACH_PAYOUT_BASE_URL).replace(/\/+$/, '');
    this.oauthTokenUrl = oauthTokenUrl;
    this.fetchFn = fetchFn;
  }

  buildBatchPayload({ batchId, items }) {
    const dateStamp = new Date().toISOString().slice(0, 10).replace(/-/g, '');
    const payouts = items.map((item) =>
      buildPeachRealtimeEftPayoutItem({
        payoutId: item.payoutUuid || crypto.randomUUID(),
        reference: `Glossit ${batchId.slice(-8)}`,
        merchantReference: item.merchantReference || `po_${dateStamp}_${item.beneficiaryId}`.slice(0, 50),
        amountCents: item.amountCents,
        accountNumber: item.accountNumber,
        branchCode: item.branchCode,
        bankName: item.bankName,
        accountHolder: item.name,
      })
    );
    return { payouts };
  }

  async _resolveAuth() {
    let bearer = this.apiKey;
    let merchantId = this.merchantId;
    if (this.apiKey.startsWith('{')) {
      const creds = JSON.parse(this.apiKey);
      merchantId = merchantId || String(creds.merchantId || '').trim();
      const doFetch = this.fetchFn || fetch;
      const res = await doFetch(this.oauthTokenUrl, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json', Accept: 'application/json' },
        body: JSON.stringify({
          clientId: creds.clientId,
          clientSecret: creds.clientSecret,
          merchantId,
        }),
      });
      const data = await res.json();
      if (!res.ok || !data?.access_token) {
        throw makeError('Peach Payouts OAuth token exchange failed.', 502, 'aborted');
      }
      bearer = data.access_token;
    }
    return { bearer, merchantId };
  }

  async submitBatchPayout({ batchId, items }) {
    const payload = this.buildBatchPayload({ batchId, items });
    const shouldCallPeach =
      typeof this.fetchFn === 'function' ||
      (process.env.FUNCTIONS_EMULATOR !== 'true' &&
        isRealPayoutCredential(this.apiKey) &&
        Boolean(this.merchantId || this.apiKey.startsWith('{')));

    if (!shouldCallPeach) {
      return {
        batchReference: `PEACH_BATCH_${batchId.replace(/[^A-Za-z0-9]/g, '').toUpperCase().slice(0, 16)}`,
        acceptedIds: items.map((i) => i.beneficiaryId),
        rejected: [],
        payload,
        mode: 'sandbox_offline',
      };
    }

    const { bearer, merchantId } = await this._resolveAuth();
    if (!merchantId) {
      throw makeError('PEACH_MERCHANT_ID is required for live Peach Payouts API calls.', 500, 'failed-precondition');
    }

    const doFetch = this.fetchFn || fetch;
    const url = `${this.baseUrl}/api/merchants/${encodeURIComponent(merchantId)}/payouts`;
    const res = await doFetch(url, {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${bearer}`,
        'Content-Type': 'application/json',
        Accept: 'application/json',
      },
      body: JSON.stringify(payload),
    });
    const data = await res.json();
    if (!res.ok) {
      const msg = data?.message || data?.error || `HTTP ${res.status}`;
      throw makeError(`Peach Payouts batch failed: ${msg}`, 502, 'aborted');
    }

    const rejected = Array.isArray(data?.rejected) ? data.rejected : [];
    const rejectedIds = new Set(rejected.map((r) => r.beneficiaryId || r.payoutId));
    return {
      batchReference:
        data?.batchId ||
        data?.batchReference ||
        `PEACH_BATCH_${batchId.replace(/[^A-Za-z0-9]/g, '').toUpperCase().slice(0, 16)}`,
      acceptedIds: items
        .filter((i) => !rejectedIds.has(i.beneficiaryId) && !rejectedIds.has(i.payoutUuid))
        .map((i) => i.beneficiaryId),
      rejected,
      payload,
      mode: 'peach_http',
    };
  }
}

export class SandboxPeachPayoutAdapter extends PeachPayoutAdapter {
  constructor(opts = {}) {
    super(opts);
  }
}

export class PayoutBatchService {
  constructor({ store, peachPayoutAdapter, nowFn = () => new Date() } = {}) {
    this.store = store || new InMemoryPayoutBatchStore();
    this.peachPayoutAdapter = peachPayoutAdapter || new SandboxPeachPayoutAdapter();
    this.nowFn = nowFn;
  }

  async runWeeklyPayoutBatch({ actorUid = null, requireAdminAuth = false, dryRun = false } = {}) {
    if (requireAdminAuth) {
      if (!actorUid) {
        throw makeError('Authentication required.', 401, 'unauthenticated');
      }
      const actor = await this.store.getStaffActor(actorUid);
      if (!actor || actor.isActive !== true) {
        throw makeError('Access revoked: inactive or missing staff actor.', 403, 'permission-denied');
      }
      const perms = new Set(actor.permissions || []);
      if (actor.uacGroupId !== 'super_admin' && !perms.has('ledger.export')) {
        throw makeError('UAC Permission denied: ledger.export is required.', 403, 'permission-denied');
      }
    }

    const nowIso = this.nowFn().toISOString();
    const dateStamp = nowIso.slice(0, 10).replace(/-/g, '');
    const batchId = `batch_${dateStamp}_${crypto.randomUUID().slice(0, 8)}`;

    const unpaidWallets = await this.store.listUnpaidEarningsWallets();
    const eligibleItems = [];
    const failedBeneficiaries = [];

    for (const wallet of unpaidWallets) {
      const { beneficiaryId, beneficiaryType } = extractBeneficiaryFromWallet(wallet);
      const availableCents = Math.max(
        0,
        Math.round(Number(wallet.unpaidNetEarningsCents || 0)) -
          Math.round(Number(wallet.openStoreOrdersCents || 0))
      );
      if (availableCents <= 0) continue;

      const bankInfo = await this.store.getBeneficiaryBankDetails(beneficiaryId, wallet);
      const displayName = sanitiseSingleLine(
        String(bankInfo?.beneficiaryName || wallet.beneficiaryName || beneficiaryId),
        120
      );

      if (!bankInfo || bankInfo.bankDetailsVerified !== true || !bankInfo.accountNumber) {
        failedBeneficiaries.push({
          beneficiaryId,
          name: displayName,
          reason: 'Bank details not verified.',
        });
        continue;
      }

      const acctNum = String(bankInfo.accountNumber).trim();
      if (acctNum.startsWith('53')) {
        failedBeneficiaries.push({
          beneficiaryId,
          name: displayName,
          reason: 'Rejected 53-prefixed Capitec Live Better / GoTyme SME account (BANV incompatible).',
        });
        continue;
      }

      let normalizedBranch;
      try {
        normalizedBranch = normalizeSaBranchCode(bankInfo.branchCode);
      } catch {
        failedBeneficiaries.push({
          beneficiaryId,
          name: displayName,
          reason: 'Invalid or missing 6-digit universal branch code.',
        });
        continue;
      }

      const payoutUuid = crypto.randomUUID();
      eligibleItems.push({
        walletId: wallet.id,
        beneficiaryId,
        beneficiaryType,
        name: displayName,
        amountCents: availableCents,
        accountNumber: acctNum,
        branchCode: normalizedBranch,
        bankName: normalizePeachBankName(bankInfo.bankName, normalizedBranch),
        payoutUuid,
        merchantReference: `po_${dateStamp}_${beneficiaryId}`.slice(0, 50),
      });
    }

    if (dryRun) {
      const payloadPreview =
        eligibleItems.length > 0 && typeof this.peachPayoutAdapter.buildBatchPayload === 'function'
          ? this.peachPayoutAdapter.buildBatchPayload({ batchId, items: eligibleItems })
          : {
              payouts: eligibleItems.map((item) =>
                buildPeachRealtimeEftPayoutItem({
                  payoutId: item.payoutUuid,
                  reference: `Glossit ${batchId.slice(-8)}`,
                  merchantReference: item.merchantReference,
                  amountCents: item.amountCents,
                  accountNumber: item.accountNumber,
                  branchCode: item.branchCode,
                  bankName: item.bankName,
                  accountHolder: item.name,
                })
              ),
            };
      const dryTechCount = eligibleItems.filter((i) => i.beneficiaryType !== 'salon_partner').length;
      const drySalonCount = eligibleItems.filter((i) => i.beneficiaryType === 'salon_partner').length;
      const dryTotalCents = eligibleItems.reduce((sum, i) => sum + i.amountCents, 0);
      return {
        dryRun: true,
        id: batchId,
        scheduledDateIso: nowIso,
        status: failedBeneficiaries.length > 0 ? 'partial_failure' : 'settled',
        peachBatchReference: 'DRY_RUN_PREVIEW',
        techCount: dryTechCount,
        salonCount: drySalonCount,
        eligibleCount: eligibleItems.length,
        totalAmountCents: dryTotalCents,
        failedBeneficiaries,
        payloadPreview,
        createdAtIso: nowIso,
      };
    }

    let peachBatchReference = `PEACH_BATCH_EMPTY_${dateStamp}`;
    let techCount = 0;
    let salonCount = 0;
    let totalAmountCents = 0;

    if (eligibleItems.length > 0) {
      const peachRes = await this.peachPayoutAdapter.submitBatchPayout({
        batchId,
        items: eligibleItems,
      });
      peachBatchReference = peachRes.batchReference;

      const rejectedSet = new Set((peachRes.rejected || []).map((r) => r.beneficiaryId));
      for (const r of peachRes.rejected || []) {
        failedBeneficiaries.push({
          beneficiaryId: r.beneficiaryId,
          name: r.name || r.beneficiaryId,
          reason: r.reason || 'Gateway realtime-eft rejection',
        });
      }

      const acceptedItems = eligibleItems.filter((item) => !rejectedSet.has(item.beneficiaryId));
      for (const item of acceptedItems) {
        const payoutId = `po_${dateStamp}_${crypto.randomUUID().slice(0, 8)}`;
        const idempotencyKey = `weekly_batch:${batchId}:${item.beneficiaryId}`;

        await this.store.commitSinglePayout({
          batchId,
          payout: {
            id: payoutId,
            idempotencyKey,
            batchId,
            techId: item.beneficiaryId,
            beneficiaryType: item.beneficiaryType,
            amountZarCents: item.amountCents,
            grossRequestedCents: item.amountCents,
            convenienceFeeCents: 0,
            netPayoutCents: item.amountCents,
            isInstantCashOut: false,
            status: 'paid',
            peachBatchReference,
            createdAtIso: nowIso,
          },
          ledgerEntry: {
            id: `led_po_${payoutId}`,
            idempotencyKey,
            userId: item.beneficiaryId,
            entryType: 'tech_scheduled_payout',
            amountZarCents: item.amountCents,
            amountZar: item.amountCents / 100,
            direction: 'debit',
            description: `Thursday Peach realtime-eft batch payout (${batchId})`,
            createdAtIso: nowIso,
          },
          walletId: item.walletId,
          debitCents: item.amountCents,
          nowIso,
        });

        if (item.beneficiaryType === 'salon_partner') {
          salonCount++;
        } else {
          techCount++;
        }
        totalAmountCents += item.amountCents;
      }
    }

    const batchStatus = failedBeneficiaries.length > 0 ? 'partial_failure' : 'settled';
    const summary = {
      id: batchId,
      scheduledDateIso: nowIso,
      status: batchStatus,
      peachBatchReference,
      techCount,
      salonCount,
      totalAmountCents,
      failedBeneficiaries,
      createdAtIso: nowIso,
    };
    await this.store.savePayoutBatch(summary);
    return summary;
  }
}

export class InMemoryPayoutBatchStore {
  constructor({ staff = [], wallets = [], bankAccounts = [] } = {}) {
    this.staff = new Map(staff.map((s) => [s.uid || s.id, { ...s }]));
    this.wallets = new Map(
      wallets.map((w) => {
        const key =
          w.id ||
          (w.beneficiaryType === 'salon_partner' && (w.salonOwnerId || w.techId)
            ? `salon_${w.salonOwnerId || w.techId}`
            : w.techId
              ? `tech_${w.techId}`
              : w.clientId);
        return [key, { ...w, id: key }];
      })
    );
    this.bankAccounts = new Map(bankAccounts.map((b) => [b.beneficiaryId || b.id, { ...b }]));
    this.payoutBatches = new Map();
    this.payouts = [];
    this.ledgerEntries = [];
  }

  async getStaffActor(uid) {
    return this.staff.get(uid) || null;
  }

  async listUnpaidEarningsWallets() {
    const res = [];
    for (const w of this.wallets.values()) {
      if (Number(w.unpaidNetEarningsCents || 0) > 0) {
        res.push({ ...w });
      }
    }
    return res;
  }

  async getBeneficiaryBankDetails(beneficiaryId, wallet) {
    return (
      this.bankAccounts.get(beneficiaryId) ||
      (wallet.accountNumber
        ? {
            beneficiaryId,
            beneficiaryName: wallet.beneficiaryName || beneficiaryId,
            bankDetailsVerified: Boolean(wallet.bankDetailsVerified),
            accountNumber: wallet.accountNumber,
            branchCode: wallet.branchCode || '',
          }
        : null)
    );
  }

  async commitSinglePayout({ payout, ledgerEntry, walletId, debitCents, nowIso }) {
    const w = this.wallets.get(walletId);
    if (w) {
      w.unpaidNetEarningsCents = Math.max(0, Number(w.unpaidNetEarningsCents || 0) - debitCents);
      w.paidOutTotalCents = Number(w.paidOutTotalCents || 0) + debitCents;
      w.updatedAtIso = nowIso;
    }
    this.payouts.push(payout);
    this.ledgerEntries.push(ledgerEntry);
  }

  async savePayoutBatch(summary) {
    this.payoutBatches.set(summary.id, summary);
  }
}
