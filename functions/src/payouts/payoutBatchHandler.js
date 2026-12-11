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

export class SandboxPeachPayoutAdapter {
  async submitBatchPayout({ batchId, items }) {
    return {
      batchReference: `PEACH_BATCH_${batchId.replace(/[^A-Za-z0-9]/g, '').toUpperCase().slice(0, 16)}`,
      acceptedIds: items.map((i) => i.beneficiaryId),
      rejected: [],
    };
  }
}

export class PayoutBatchService {
  constructor({ store, peachPayoutAdapter, nowFn = () => new Date() } = {}) {
    this.store = store || new InMemoryPayoutBatchStore();
    this.peachPayoutAdapter = peachPayoutAdapter || new SandboxPeachPayoutAdapter();
    this.nowFn = nowFn;
  }

  async runWeeklyPayoutBatch({ actorUid = null, requireAdminAuth = false } = {}) {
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

      eligibleItems.push({
        walletId: wallet.id,
        beneficiaryId,
        beneficiaryType,
        name: displayName,
        amountCents: availableCents,
        accountNumber: acctNum,
        branchCode: String(bankInfo.branchCode || ''),
      });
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
