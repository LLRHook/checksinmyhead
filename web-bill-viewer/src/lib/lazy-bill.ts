import type { Bill, BillItem, ItemAssignment, PersonShare } from "./api";
import { roundCurrency } from "./currency";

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

export type LazyAssignmentDraft = {
  assignments: ItemAssignment[];
  expectedUpdatedAt?: string;
};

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

/**
 * Formats the per-item claim status line, correctly handling items whose
 * unclaimed remainder was split evenly (so a fully claimed 2-of-3 item no
 * longer shows a stale "2/3" label).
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
      ? `0/${summary.effectiveSlots} spots · ${perSlotFormatted} ea`
      : emptyFallback;
  }
  if (summary.isFullyClaimed && summary.claimedCount < summary.effectiveSlots) {
    return `Split evenly · ${namesLabel}`;
  }
  if (summary.effectiveSlots > 1) {
    return `${namesLabel} (${summary.claimedCount}/${summary.effectiveSlots} · ${perSlotFormatted} ea)`;
  }
  return `Claimed by ${namesLabel} · tap to split`;
}

export function updateLazyAssignmentDraft(
  drafts: Record<number, LazyAssignmentDraft> | null,
  itemId: number,
  assignments: ItemAssignment[],
  currentUpdatedAt?: string,
): Record<number, LazyAssignmentDraft> {
  return {
    ...drafts,
    [itemId]: {
      assignments,
      expectedUpdatedAt:
        drafts && itemId in drafts
          ? drafts[itemId].expectedUpdatedAt
          : currentUpdatedAt,
    },
  };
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

export function computeLazyPersonPreview(
  bill: Pick<
    Bill,
    | "items"
    | "person_shares"
    | "subtotal"
    | "tax"
    | "tax_included"
    | "service_charge"
    | "tip_amount"
    | "currency_code"
  >,
  personName: string,
  draftAssignments: Record<number, LazyAssignmentDraft> | null,
): Pick<
  PersonShare,
  | "id"
  | "person_name"
  | "subtotal"
  | "tax_share"
  | "tip_share"
  | "total"
  | "paid"
> | null {
  const trimmedName = personName.trim();
  if (!trimmedName) return null;
  const key = trimmedName.toLowerCase();
  const currency = bill.currency_code ?? "USD";

  const currentShare = bill.person_shares.find(
    (share) => share.person_name.trim().toLowerCase() === key,
  );
  const getAssignments = (item: Bill["items"][number]) =>
    draftAssignments?.[item.id]?.assignments ?? item.assignments ?? [];

  const selectionChanged = bill.items.some(
    (item) => !lazyAssignmentsEqual(getAssignments(item), item.assignments),
  );
  if (!selectionChanged && currentShare) {
    return currentShare;
  }

  const rawSubtotal = bill.items.reduce((sum, item) => {
    const mine = getAssignments(item).find(
      (entry) => entry.person_name.trim().toLowerCase() === key,
    );
    return sum + (mine ? (item.price * mine.percentage) / 100 : 0);
  }, 0);
  const subtotal = roundCurrency(rawSubtotal, currency);
  if (subtotal <= 0) {
    return {
      id: currentShare?.id ?? 0,
      person_name: trimmedName,
      subtotal: 0,
      tax_share: 0,
      tip_share: 0,
      total: 0,
      paid: currentShare?.paid ?? false,
    };
  }

  const itemsSum = bill.items.reduce((sum, item) => sum + item.price, 0);
  const proportionBase = bill.subtotal > 0 ? bill.subtotal : itemsSum;
  const proportion = proportionBase > 0 ? rawSubtotal / proportionBase : 0;
  const effectiveTaxAndFees =
    (bill.service_charge ?? 0) + (bill.tax_included ? 0 : bill.tax);
  const taxShare = roundCurrency(effectiveTaxAndFees * proportion, currency);
  const tipShare = roundCurrency(bill.tip_amount * proportion, currency);

  return {
    id: currentShare?.id ?? 0,
    person_name: trimmedName,
    subtotal,
    tax_share: taxShare,
    tip_share: tipShare,
    total: roundCurrency(subtotal + taxShare + tipShare, currency),
    paid: currentShare?.paid ?? false,
  };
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

export function isLazyItemSelectionLocked(
  itemPaid: boolean,
  currentSharePaid: boolean,
): boolean {
  return itemPaid || currentSharePaid;
}

export function lazyAssignmentsEqual(
  left: ItemAssignment[] | undefined,
  right: ItemAssignment[] | undefined,
): boolean {
  const a = [...(left ?? [])].sort((x, y) =>
    x.person_name.localeCompare(y.person_name, undefined, {
      sensitivity: "base",
    }),
  );
  const b = [...(right ?? [])].sort((x, y) =>
    x.person_name.localeCompare(y.person_name, undefined, {
      sensitivity: "base",
    }),
  );
  return (
    a.length === b.length &&
    a.every(
      (assignment, index) =>
        assignment.person_name.toLowerCase() ===
          b[index].person_name.toLowerCase() &&
        Math.abs(assignment.percentage - b[index].percentage) < 0.01,
    )
  );
}

export function remainingLazyPercentage(
  assignments: ItemAssignment[] | undefined,
  excludingPerson?: string,
): number {
  const assigned = (assignments ?? []).reduce(
    (sum, assignment) =>
      assignment.person_name.toLowerCase() === excludingPerson?.toLowerCase()
        ? sum
        : sum + assignment.percentage,
    0,
  );
  return Math.max(0, Math.min(100, 100 - assigned));
}

export function setLazyAssignmentPercentage(
  assignments: ItemAssignment[] | undefined,
  personName: string,
  percentage: number,
): ItemAssignment[] {
  const others = (assignments ?? []).filter(
    (assignment) =>
      assignment.person_name.toLowerCase() !== personName.toLowerCase(),
  );
  const available = remainingLazyPercentage(others);
  const share = Math.min(available, Math.max(1, Math.round(percentage)));
  if (share < 1) return others;
  return [...others, { person_name: personName, percentage: share }];
}

export function removeLazyAssignmentLeavingRemainder(
  assignments: ItemAssignment[],
  personName: string,
): ItemAssignment[] {
  return assignments.filter(
    (assignment) =>
      assignment.person_name.toLowerCase() !== personName.toLowerCase(),
  );
}
