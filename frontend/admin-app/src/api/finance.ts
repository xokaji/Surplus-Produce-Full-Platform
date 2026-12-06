import { apiClient } from './client'
import type {
  AdminFinanceLedgerEntry,
  AdminFinanceSummary,
  AdminPayoutRequest,
  AdminRefundRequest,
  PayoutRequestStatus,
  ProcessFinanceActionRequest,
  RefundRequestStatus,
  WalletRole,
} from './types'

type AnyRecord = Record<string, unknown>

function pick(obj: AnyRecord, camel: string, pascal: string): unknown {
  return obj[camel] !== undefined ? obj[camel] : obj[pascal]
}

function num(v: unknown, fallback = 0): number {
  const n = Number(v)
  return Number.isFinite(n) ? n : fallback
}

function str(v: unknown, fallback = ''): string {
  return v == null ? fallback : String(v)
}

function nullableStr(v: unknown): string | null {
  if (v == null) return null
  const s = String(v).trim()
  return s.length > 0 ? s : null
}

function normalizeSummary(raw: unknown): AdminFinanceSummary {
  const r = (raw && typeof raw === 'object' ? raw : {}) as AnyRecord
  return {
    totalPayHereCollectedLkr: num(pick(r, 'totalPayHereCollectedLkr', 'TotalPayHereCollectedLkr')),
    totalCodSettledOnSiteLkr: num(pick(r, 'totalCodSettledOnSiteLkr', 'TotalCodSettledOnSiteLkr')),
    pendingPayoutsAmountLkr: num(pick(r, 'pendingPayoutsAmountLkr', 'PendingPayoutsAmountLkr')),
    pendingPayoutsCount: num(pick(r, 'pendingPayoutsCount', 'PendingPayoutsCount')),
    completedPayoutsAmountLkr: num(pick(r, 'completedPayoutsAmountLkr', 'CompletedPayoutsAmountLkr')),
    pendingRefundsAmountLkr: num(pick(r, 'pendingRefundsAmountLkr', 'PendingRefundsAmountLkr')),
    pendingRefundsCount: num(pick(r, 'pendingRefundsCount', 'PendingRefundsCount')),
    completedRefundsAmountLkr: num(pick(r, 'completedRefundsAmountLkr', 'CompletedRefundsAmountLkr')),
    activeWalletLiabilityLkr: num(pick(r, 'activeWalletLiabilityLkr', 'ActiveWalletLiabilityLkr')),
    codDeliveryMaxSubtotalLkr: num(pick(r, 'codDeliveryMaxSubtotalLkr', 'CodDeliveryMaxSubtotalLkr'), 5000),
    minimumPayoutAmountLkr: num(pick(r, 'minimumPayoutAmountLkr', 'MinimumPayoutAmountLkr'), 500),
  }
}

function normalizePayout(raw: unknown): AdminPayoutRequest {
  const r = (raw && typeof raw === 'object' ? raw : {}) as AnyRecord
  return {
    id: str(pick(r, 'id', 'Id')),
    walletAccountId: str(pick(r, 'walletAccountId', 'WalletAccountId')),
    userId: str(pick(r, 'userId', 'UserId')),
    recipientName: str(pick(r, 'recipientName', 'RecipientName'), 'Recipient'),
    recipientEmail: str(pick(r, 'recipientEmail', 'RecipientEmail')),
    recipientPhone: nullableStr(pick(r, 'recipientPhone', 'RecipientPhone')),
    role: (str(pick(r, 'role', 'Role'), 'Seller') === 'Driver' ? 'Driver' : 'Seller') as WalletRole,
    amount: num(pick(r, 'amount', 'Amount')),
    bankName: str(pick(r, 'bankName', 'BankName')),
    bankBranch: str(pick(r, 'bankBranch', 'BankBranch')),
    accountHolderName: str(pick(r, 'accountHolderName', 'AccountHolderName')),
    accountNumber: str(pick(r, 'accountNumber', 'AccountNumber')),
    status: str(pick(r, 'status', 'Status'), 'Pending') as PayoutRequestStatus,
    adminReferenceNumber: nullableStr(pick(r, 'adminReferenceNumber', 'AdminReferenceNumber')),
    adminNote: nullableStr(pick(r, 'adminNote', 'AdminNote')),
    requestedAt: str(pick(r, 'requestedAt', 'RequestedAt')),
    processedAt: nullableStr(pick(r, 'processedAt', 'ProcessedAt')),
  }
}

function normalizeRefund(raw: unknown): AdminRefundRequest {
  const r = (raw && typeof raw === 'object' ? raw : {}) as AnyRecord
  return {
    id: str(pick(r, 'id', 'Id')),
    orderId: str(pick(r, 'orderId', 'OrderId')),
    buyerUserId: str(pick(r, 'buyerUserId', 'BuyerUserId')),
    buyerName: str(pick(r, 'buyerName', 'BuyerName'), 'Buyer'),
    buyerEmail: str(pick(r, 'buyerEmail', 'BuyerEmail')),
    buyerPhone: nullableStr(pick(r, 'buyerPhone', 'BuyerPhone')),
    amount: num(pick(r, 'amount', 'Amount')),
    reason: str(pick(r, 'reason', 'Reason')),
    payHerePaymentId: nullableStr(pick(r, 'payHerePaymentId', 'PayHerePaymentId')),
    status: str(pick(r, 'status', 'Status'), 'Pending') as RefundRequestStatus,
    adminReferenceNumber: nullableStr(pick(r, 'adminReferenceNumber', 'AdminReferenceNumber')),
    adminNote: nullableStr(pick(r, 'adminNote', 'AdminNote')),
    createdAt: str(pick(r, 'createdAt', 'CreatedAt')),
    processedAt: nullableStr(pick(r, 'processedAt', 'ProcessedAt')),
  }
}

function normalizeLedger(raw: unknown): AdminFinanceLedgerEntry {
  const r = (raw && typeof raw === 'object' ? raw : {}) as AnyRecord
  return {
    id: str(pick(r, 'id', 'Id')),
    walletAccountId: str(pick(r, 'walletAccountId', 'WalletAccountId')),
    ownerName: str(pick(r, 'ownerName', 'OwnerName'), 'User'),
    role: (str(pick(r, 'role', 'Role'), 'Seller') === 'Driver' ? 'Driver' : 'Seller') as WalletRole,
    orderId: nullableStr(pick(r, 'orderId', 'OrderId')),
    payoutRequestId: nullableStr(pick(r, 'payoutRequestId', 'PayoutRequestId')),
    type: str(pick(r, 'type', 'Type')),
    amount: num(pick(r, 'amount', 'Amount')),
    balanceAfter: num(pick(r, 'balanceAfter', 'BalanceAfter')),
    description: str(pick(r, 'description', 'Description')),
    createdAt: str(pick(r, 'createdAt', 'CreatedAt')),
  }
}

export async function getFinanceSummary(idToken: string): Promise<AdminFinanceSummary> {
  const res = await apiClient(idToken).get<unknown>('/admin/finance/summary')
  return normalizeSummary(res.data)
}

export async function getAdminPayouts(
  idToken: string,
  status?: PayoutRequestStatus,
  role?: WalletRole,
): Promise<AdminPayoutRequest[]> {
  const res = await apiClient(idToken).get<unknown[]>('/admin/finance/payouts', {
    params: { status, role },
  })
  return (Array.isArray(res.data) ? res.data : []).map(normalizePayout)
}

export async function markPayoutPaid(
  idToken: string,
  id: string,
  payload: ProcessFinanceActionRequest,
): Promise<AdminPayoutRequest> {
  const res = await apiClient(idToken).put<unknown>(`/admin/finance/payouts/${id}/mark-paid`, payload)
  return normalizePayout(res.data)
}

export async function rejectPayoutRequest(
  idToken: string,
  id: string,
  payload: ProcessFinanceActionRequest,
): Promise<AdminPayoutRequest> {
  const res = await apiClient(idToken).put<unknown>(`/admin/finance/payouts/${id}/reject`, payload)
  return normalizePayout(res.data)
}

export async function getAdminRefunds(
  idToken: string,
  status?: RefundRequestStatus,
): Promise<AdminRefundRequest[]> {
  const res = await apiClient(idToken).get<unknown[]>('/admin/finance/refunds', {
    params: { status },
  })
  return (Array.isArray(res.data) ? res.data : []).map(normalizeRefund)
}

export async function markRefundCompleted(
  idToken: string,
  id: string,
  payload: ProcessFinanceActionRequest,
): Promise<AdminRefundRequest> {
  const res = await apiClient(idToken).put<unknown>(`/admin/finance/refunds/${id}/mark-refunded`, payload)
  return normalizeRefund(res.data)
}

export async function getAdminFinanceLedger(
  idToken: string,
  limit = 150,
): Promise<AdminFinanceLedgerEntry[]> {
  const res = await apiClient(idToken).get<unknown[]>('/admin/finance/ledger', {
    params: { limit },
  })
  return (Array.isArray(res.data) ? res.data : []).map(normalizeLedger)
}
