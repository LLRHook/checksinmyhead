import type { BillItem, ItemAssignment, PersonShare } from "./api";
import { roundCurrency } from "./currency";

export const GLOBAL_NAME_KEY = "billington_display_name";
export const SPLIT_PRESETS = [1, 2, 3, 4, 5, 6] as const;
export const MAX_SPLIT_WAYS = 50;

export function clampSplitWays(raw: number): number {
  if (!Number.isFinite(raw)) return 1;
  return Math.max(1, Math.min(MAX_SPLIT_WAYS, Math.trunc(raw)));
}

export function formatShortNames(assignments: ItemAssignment[]): string {
  const names = assignments
    .map((entry) => entry.person_name.trim())
    .filter(Boolean);
  if (names.length === 0) return "";
  if (names.length <= 2) return names.join(" & ");
  return `${names[0]} +${names.length - 1}`;
}

export function readSavedTapperName(storageKey: string): string {
  const raw =
    localStorage.getItem(storageKey) ?? localStorage.getItem(GLOBAL_NAME_KEY);
  if (!raw) return "";
  try {
    const parsed = JSON.parse(raw) as { display_name?: string } | string;
    const saved =
      typeof parsed === "string" ? parsed : (parsed.display_name ?? "");
    return saved.trim();
  } catch {
    return raw.trim().length <= 30 ? raw.trim() : "";
  }
}

export function writeSavedTapperName(storageKey: string, name: string): void {
  localStorage.setItem(storageKey, JSON.stringify({ display_name: name }));
  localStorage.setItem(GLOBAL_NAME_KEY, name);
}

export function clearSavedTapperName(storageKey: string): void {
  localStorage.removeItem(storageKey);
  localStorage.removeItem(GLOBAL_NAME_KEY);
}

type LazyBillBalance = {
  total: number;
  person_shares: Pick<PersonShare, "total" | "paid">[];
  exchange_rate?: number;
  display_total?: number;
  display_currency?: string;
  currency_code?: string;
};

function billDisplayRate(bill: LazyBillBalance): number {
  const exchangeRate = bill.exchange_rate;
  return typeof exchangeRate === "number" &&
    Number.isFinite(exchangeRate) &&
    exchangeRate > 0
    ? exchangeRate
    : bill.total > 0 && bill.display_total != null
      ? bill.display_total / bill.total
      : 1;
}

export interface ItemSlotSummary {
  effectiveSlots: number;
  claimedCount: number;
  openSlots: number;
  perSlotPrice: number;
  claimedPct: number;
  isFullyClaimed: boolean;
}

/**
 * Mirrors backend ToggleSlotClaim: effective slots = max(split_ways, claimers).
 */
export function itemSlotSummary(
  item: Pick<BillItem, "price" | "split_ways" | "assignments">,
  currency = "USD",
): ItemSlotSummary {
  const assignments = (item.assignments ?? []).filter((a) => a.percentage > 0);
  const claimedCount = assignments.length;
  const splitWays = Math.max(1, item.split_ways ?? 1);
  const effectiveSlots = Math.max(splitWays, claimedCount);
  const claimedPct = assignments.reduce((sum, a) => sum + a.percentage, 0);
  const openSlots = Math.max(0, effectiveSlots - claimedCount);
  return {
    effectiveSlots,
    claimedCount,
    openSlots,
    perSlotPrice: roundCurrency(item.price / effectiveSlots, currency),
    claimedPct,
    isFullyClaimed: claimedPct >= 99.99,
  };
}

export function formatSplitLabel(ways: number): string {
  return ways <= 1 ? "Just me" : `${ways} ways`;
}

export function formatSplitBadge(ways: number): string {
  return ways <= 1 ? "Just you" : `Split ${ways} ways`;
}

/**
 * Formats the per-item claim status line in plain English, handling items whose
 * unclaimed remainder was split evenly.
 */
export function formatItemClaimSubtitle(
  summary: ItemSlotSummary,
  namesLabel: string,
  perSlotFormatted: string,
  isPaid: boolean,
  emptyFallback: string,
): string {
  if (isPaid) {
    return `${namesLabel || "Someone"} · Paid`;
  }
  if (summary.claimedCount === 0) {
    return summary.effectiveSlots > 1
      ? `0 of ${summary.effectiveSlots} claimed · ${perSlotFormatted} each`
      : emptyFallback;
  }
  if (summary.isFullyClaimed && summary.claimedCount < summary.effectiveSlots) {
    return `Split evenly · ${namesLabel}`;
  }
  if (summary.effectiveSlots > 1) {
    return `${namesLabel} (${summary.claimedCount} of ${summary.effectiveSlots} · ${perSlotFormatted} each)`;
  }
  return `Claimed by ${namesLabel} · tap to split`;
}

export function lazyBillPaidTotal(bill: LazyBillBalance): number {
  const currency = lazyBillRemainingCurrency(bill);
  const paidTotal = bill.person_shares
    .filter((share) => share.paid)
    .reduce((sum, share) => sum + share.total, 0);
  return roundCurrency(paidTotal * billDisplayRate(bill), currency);
}

export function lazyBillRemainingTotal(bill: LazyBillBalance): number {
  const currency = lazyBillRemainingCurrency(bill);
  const paidTotal = bill.person_shares
    .filter((share) => share.paid)
    .reduce((sum, share) => sum + share.total, 0);
  const remaining = Math.max(0, bill.total - paidTotal);
  return roundCurrency(remaining * billDisplayRate(bill), currency);
}

export function lazyBillRemainingCurrency(bill: LazyBillBalance): string {
  return bill.display_currency ?? bill.currency_code ?? "USD";
}

export function isLazyItemPaid(
  assignments: ItemAssignment[] | undefined,
  shares: Pick<PersonShare, "person_name" | "paid">[],
): boolean {
  if (!assignments?.length) return false;
  const assignedPercentage = assignments.reduce(
    (sum, assignment) => sum + assignment.percentage,
    0,
  );
  if (assignedPercentage < 99.99) return false;
  const paidPeople = new Set(
    shares
      .filter((share) => share.paid)
      .map((share) => share.person_name.trim().toLowerCase()),
  );
  return assignments.every((assignment) =>
    paidPeople.has(assignment.person_name.trim().toLowerCase()),
  );
}
