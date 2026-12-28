"use client";

import { useRouter } from "next/navigation";
import { useEffect, useState } from "react";
import {
  FaArrowRight,
  FaCheck,
  FaChevronLeft,
  FaCopy,
  FaPeopleGroup,
} from "react-icons/fa6";
import {
  type Bill,
  getTab,
  type ItemAssignment,
  joinTab,
  updateLazyBillItemAssignmentsBatch,
  updatePersonSharePaid,
  updateTabBillItemAssignmentsBatch,
  updateTabPersonSharePaid,
} from "@/lib/api";
import { formatMoney } from "@/lib/currency";
import {
  computeLazyPersonPreview,
  isLazyItemPaid,
  isLazyItemSelectionLocked,
  type LazyAssignmentDraft,
  lazyAssignmentsEqual,
  lazyBillPaidTotal,
  lazyBillRemainingCurrency,
  lazyBillRemainingTotal,
  remainingLazyPercentage,
  removeLazyAssignmentLeavingRemainder,
  setLazyAssignmentPercentage,
  updateLazyAssignmentDraft,
} from "@/lib/lazy-bill";
import { buildVenmoPayUrl, buildVenmoWebPayUrl } from "@/lib/venmo";

interface LazyBillBoardProps {
  bill: Bill;
  token: string;
  tabId?: string;
  refreshBill?: (updatedBill?: Bill) => Promise<void>;
}

type StoredMember = { display_name: string; member_token?: string };
type Stage = "receipt" | "picker" | "pay";

function formatShortNames(assignments: ItemAssignment[]): string {
  const names = assignments
    .map((entry) => entry.person_name.trim())
    .filter(Boolean);
  if (names.length === 0) return "";
  if (names.length <= 2) return names.join(" & ");
  return `${names[0]} +${names.length - 1}`;
}

export default function LazyBillBoard({
  bill: initialBill,
  token,
  tabId,
  refreshBill,
}: LazyBillBoardProps) {
  const router = useRouter();
  const [billOverride, setBillOverride] = useState<{
    source: Bill;
    bill: Bill;
  } | null>(null);
  const bill =
    billOverride?.source === initialBill ? billOverride.bill : initialBill;
  const [stage, setStage] = useState<Stage>("receipt");
  const [member, setMember] = useState<StoredMember | null>(null);
  const [nameInput, setNameInput] = useState("");
  const [showJoin, setShowJoin] = useState(false);
  const [splitItemId, setSplitItemId] = useState<number | null>(null);
  const [splitPercentage, setSplitPercentage] = useState(50);
  const [splitMaximum, setSplitMaximum] = useState(100);
  const [splitUnclaimedCapacity, setSplitUnclaimedCapacity] = useState(100);
  const [draftAssignments, setDraftAssignments] = useState<Record<
    number,
    LazyAssignmentDraft
  > | null>(null);
  const [isSavingSelection, setIsSavingSelection] = useState(false);
  const [isPaying, setIsPaying] = useState(false);
  const [copiedMethodKey, setCopiedMethodKey] = useState<string | null>(null);
  const [isMobileDevice, setIsMobileDevice] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const currency = bill.currency_code ?? "USD";
  const remainingCurrency = lazyBillRemainingCurrency(bill);
  const paidTotal = lazyBillPaidTotal(bill);
  const remainingTotal = lazyBillRemainingTotal(bill);
  const storageKey = tabId
    ? `billington_member_${tabId}`
    : `billington_lazy_bill_${bill.id}`;

  useEffect(() => {
    setIsMobileDevice(/iPhone|iPad|iPod|Android/i.test(navigator.userAgent));
  }, []);

  useEffect(() => {
    const stored = localStorage.getItem(storageKey);
    if (!stored) return;
    try {
      const parsed = JSON.parse(stored) as StoredMember | string;
      setMember(typeof parsed === "string" ? { display_name: parsed } : parsed);
    } catch {
      localStorage.removeItem(storageKey);
    }
  }, [storageKey]);

  useEffect(() => {
    if (!tabId) return;
    const refresh = () => {
      if (document.visibilityState === "visible") router.refresh();
    };
    const interval = window.setInterval(refresh, 10_000);
    window.addEventListener("focus", refresh);
    document.addEventListener("visibilitychange", refresh);
    return () => {
      window.clearInterval(interval);
      window.removeEventListener("focus", refresh);
      document.removeEventListener("visibilitychange", refresh);
    };
  }, [router, tabId]);

  const name = member?.display_name?.trim() ?? "";
  const currentShare = bill.person_shares.find(
    (share) => share.person_name.toLowerCase() === name.toLowerCase(),
  );
  const getAssignments = (item: Bill["items"][number]) =>
    draftAssignments?.[item.id]?.assignments ?? item.assignments ?? [];
  const assignedItemIds = new Set(
    bill.items
      .filter((item) =>
        getAssignments(item).some(
          (assignment) =>
            assignment.person_name.toLowerCase() === name.toLowerCase(),
        ),
      )
      .map((item) => item.id),
  );
  const selectionChanged = bill.items.some(
    (item) => !lazyAssignmentsEqual(getAssignments(item), item.assignments),
  );
  const totals = computeLazyPersonPreview(bill, name, draftAssignments);

  const updateDraftAssignments = (
    item: Bill["items"][number],
    assignments: ItemAssignment[],
  ) => {
    setDraftAssignments((draft) =>
      updateLazyAssignmentDraft(draft, item.id, assignments, item.updated_at),
    );
  };

  const toggleItem = (item: Bill["items"][number]) => {
    const assignments = getAssignments(item);
    const mine = assignments.some(
      (assignment) =>
        assignment.person_name.toLowerCase() === name.toLowerCase(),
    );
    if (mine) {
      updateDraftAssignments(
        item,
        removeLazyAssignmentLeavingRemainder(assignments, name),
      );
    } else {
      const available = remainingLazyPercentage(assignments);
      if (available > 0) {
        updateDraftAssignments(
          item,
          setLazyAssignmentPercentage(assignments, name, available),
        );
      }
    }
    setError(null);
  };

  const refreshViewerBill = async (updatedBill?: Bill) => {
    if (refreshBill) {
      await refreshBill(updatedBill);
      return;
    }
    if (updatedBill) {
      setBillOverride({ source: initialBill, bill: updatedBill });
      return;
    }
    if (tabId) {
      try {
        const tab = await getTab(tabId, token);
        const refreshedBill = tab.bills.find((entry) => entry.id === bill.id);
        if (refreshedBill) {
          setBillOverride({ source: initialBill, bill: refreshedBill });
          return;
        }
      } catch {
        // Fall back to the route refresh if the tab read fails.
      }
    }
    router.refresh();
  };

  const openNamePrompt = (prefill = "") => {
    setNameInput(prefill);
    setError(null);
    setShowJoin(true);
  };

  const beginPicking = () => {
    setError(null);
    if (!name) openNamePrompt();
    else setStage("picker");
  };

  const claimIdentityAndOpen = (displayName: string) => {
    const nextMember = { display_name: displayName };
    if (!tabId) {
      localStorage.setItem(storageKey, JSON.stringify(nextMember));
      setMember(nextMember);
      setDraftAssignments(null);
      setError(null);
      setStage("picker");
      return;
    }
    openNamePrompt(displayName);
  };

  const reviewSelection = async () => {
    if (isSavingSelection || currentShare?.paid) return;
    if (!selectionChanged) {
      setStage("pay");
      return;
    }
    const updates = bill.items.flatMap((item) => {
      const assignments = getAssignments(item);
      if (lazyAssignmentsEqual(assignments, item.assignments)) return [];
      return [
        {
          itemId: item.id,
          expectedUpdatedAt: draftAssignments?.[item.id]?.expectedUpdatedAt,
          assignments,
        },
      ];
    });
    if (updates.some((update) => !update.expectedUpdatedAt)) {
      setError("Could not verify the receipt version. Refresh and try again.");
      await refreshViewerBill();
      setDraftAssignments(null);
      return;
    }
    setIsSavingSelection(true);
    setError(null);
    try {
      let updatedBill: Bill | undefined;
      if (tabId) {
        if (updates.length) {
          await updateTabBillItemAssignmentsBatch(
            tabId,
            bill.id,
            updates.map(({ itemId, expectedUpdatedAt, assignments }) => ({
              item_id: itemId,
              expected_updated_at: expectedUpdatedAt,
              assignments,
            })),
            token,
            member?.member_token,
          );
        }
      } else if (updates.length) {
        updatedBill = await updateLazyBillItemAssignmentsBatch(
          bill.id,
          updates.map(({ itemId, expectedUpdatedAt, assignments }) => ({
            item_id: itemId,
            expected_updated_at: expectedUpdatedAt,
            assignments,
          })),
          token,
        );
      }
      await refreshViewerBill(updatedBill);
      setDraftAssignments(null);
      setStage("pay");
    } catch (caught) {
      setError(
        caught instanceof Error && caught.message.includes("item changed")
          ? "Someone updated an item. The receipt has been refreshed."
          : "Could not save your choices. Try again.",
      );
      await refreshViewerBill();
      setDraftAssignments(null);
    } finally {
      setIsSavingSelection(false);
    }
  };

  const saveName = async () => {
    const displayName = nameInput.trim();
    if (!displayName || displayName.length > 30) {
      setError("Use a name between 1 and 30 characters.");
      return;
    }
    setError(null);
    try {
      if (tabId) {
        const result = await joinTab(tabId, token, displayName);
        if (!result) throw new Error("join failed");
        localStorage.setItem(storageKey, JSON.stringify(result));
        setMember(result);
      } else {
        localStorage.setItem(
          storageKey,
          JSON.stringify({ display_name: displayName }),
        );
        setMember({ display_name: displayName });
      }
      setDraftAssignments(null);
      setShowJoin(false);
      setStage("picker");
    } catch {
      setError("Could not save your name. Try again.");
    }
  };

  const openSplit = (item: Bill["items"][number]) => {
    const assignments = getAssignments(item);
    setSplitItemId(item.id);
    const available = remainingLazyPercentage(assignments, name);
    const maximum = Math.max(1, Math.floor(available));
    setSplitMaximum(maximum);
    setSplitUnclaimedCapacity(available);
    const mine = assignments.find(
      (entry) => entry.person_name.toLowerCase() === name.toLowerCase(),
    );
    setSplitPercentage(
      Math.min(maximum, Math.max(1, Math.round(mine?.percentage ?? available))),
    );
  };

  const setSplit = () => {
    const item = bill.items.find((entry) => entry.id === splitItemId);
    if (!item) return;
    updateDraftAssignments(
      item,
      setLazyAssignmentPercentage(getAssignments(item), name, splitPercentage),
    );
    setSplitItemId(null);
    setError(null);
  };

  const markPaid = async () => {
    if (!currentShare?.id) return;
    setIsPaying(true);
    setError(null);
    try {
      if (tabId) {
        await updateTabPersonSharePaid(
          tabId,
          bill.id,
          currentShare.id,
          true,
          token,
          member?.member_token,
        );
      } else {
        await updatePersonSharePaid(bill.id, currentShare.id, true, token);
      }
      setStage("receipt");
      await refreshViewerBill();
    } catch {
      setError("We could not save that payment yet.");
    } finally {
      setIsPaying(false);
    }
  };

  const copyMethodIdentifier = async (key: string, value: string) => {
    try {
      await navigator.clipboard.writeText(value);
      setCopiedMethodKey(key);
      window.setTimeout(() => {
        setCopiedMethodKey((current) => (current === key ? null : current));
      }, 1800);
    } catch {
      // Clipboard API may be unavailable in insecure contexts.
    }
  };

  const configuredMethods = (bill.payment_methods ?? []).filter(
    (method) => method.identifier?.trim().length > 0,
  );
  const venmo = configuredMethods.find((method) =>
    method.name.toLowerCase().includes("venmo"),
  );
  const tipLabel =
    bill.tip_percentage > 0
      ? `Tip (${Math.round(bill.tip_percentage)}%)`
      : "Tip";

  const sortedShares = [...bill.person_shares].sort((a, b) =>
    a.person_name.localeCompare(b.person_name, undefined, {
      sensitivity: "base",
    }),
  );

  const paidItemCount = bill.items.filter((item) =>
    isLazyItemPaid(item.assignments, bill.person_shares),
  ).length;

  return (
    <div className="space-y-5">
      {stage === "receipt" && (
        <>
          <div className="rounded-3xl bg-[var(--card-bg-light)] p-5 shadow-sm dark:bg-[var(--card-bg-dark)] dark:border dark:border-[var(--border-dark)] sm:p-7">
            <div className="flex items-center justify-between gap-2">
              <p className="text-xs font-semibold uppercase tracking-[0.18em] text-[var(--text-secondary)]">
                Receipt
              </p>
              <p className="text-xs text-[var(--text-secondary)]">
                {bill.items.length} item{bill.items.length === 1 ? "" : "s"}
                {paidItemCount > 0 ? ` · ${paidItemCount} paid` : ""}
              </p>
            </div>

            <div className="mt-4 divide-y divide-[var(--border-light)] dark:divide-[var(--border-dark)]">
              {bill.items.map((item) => {
                const assignments = item.assignments ?? [];
                const paid = isLazyItemPaid(assignments, bill.person_shares);
                const claimedPct = assignments.reduce(
                  (sum, entry) => sum + entry.percentage,
                  0,
                );
                const namesLabel = formatShortNames(assignments);
                const isPartial = claimedPct > 0 && claimedPct < 99.99;

                return (
                  <div
                    className="flex items-center justify-between gap-3 py-3 text-sm text-[var(--accent)] dark:text-white"
                    key={item.id}
                  >
                    <div className="min-w-0">
                      <span
                        className={paid ? "line-through opacity-60" : undefined}
                      >
                        {item.name}
                      </span>
                      {!paid && assignments.length > 0 && (
                        <p className="mt-0.5 text-xs text-[var(--text-secondary)]">
                          {isPartial
                            ? `${Math.round(claimedPct)}% claimed by ${namesLabel} · ${Math.max(0, Math.round(100 - claimedPct))}% open`
                            : `Claimed by ${namesLabel}`}
                        </p>
                      )}
                    </div>
                    <span className="flex shrink-0 items-center gap-2">
                      {paid && (
                        <span className="rounded-full bg-emerald-100 px-2 py-0.5 text-xs font-medium text-emerald-700 dark:bg-emerald-900/40 dark:text-emerald-300">
                          {namesLabel ? `${namesLabel} · Paid` : "Paid"}
                        </span>
                      )}
                      <span className={`font-mono ${paid ? "opacity-60" : ""}`}>
                        {formatMoney(item.price, currency)}
                      </span>
                    </span>
                  </div>
                );
              })}
            </div>

            <div className="mt-3 space-y-2 border-t border-[var(--border-light)] pt-4 text-sm dark:border-[var(--border-dark)]">
              <div className="flex justify-between text-[var(--text-secondary)]">
                <span>Subtotal</span>
                <span className="font-mono">
                  {formatMoney(bill.subtotal, currency)}
                </span>
              </div>
              <div className="flex justify-between text-[var(--text-secondary)]">
                <span>Tax</span>
                <span className="font-mono">
                  {formatMoney(bill.tax, currency)}
                </span>
              </div>
              {bill.tip_amount > 0 && (
                <div className="flex justify-between text-[var(--text-secondary)]">
                  <span>{tipLabel}</span>
                  <span className="font-mono">
                    {formatMoney(bill.tip_amount, currency)}
                  </span>
                </div>
              )}
              <div className="flex justify-between border-t border-[var(--border-light)] pt-2 font-semibold text-[var(--accent)] dark:border-[var(--border-dark)] dark:text-white">
                <span>Total</span>
                <span className="font-mono">
                  {formatMoney(bill.total, currency)}
                </span>
              </div>
              {paidTotal > 0 && (
                <div className="flex justify-between text-emerald-700 dark:text-emerald-400">
                  <span>Paid so far</span>
                  <span className="font-mono">
                    −{formatMoney(paidTotal, remainingCurrency)}
                  </span>
                </div>
              )}
              <div className="flex justify-between border-t border-[var(--border-light)] pt-2.5 text-base font-bold text-[var(--accent)] dark:border-[var(--border-dark)] dark:text-white">
                <span>Remaining balance</span>
                <span className="font-mono">
                  {formatMoney(remainingTotal, remainingCurrency)}
                </span>
              </div>
            </div>
          </div>

          {sortedShares.length > 0 && (
            <div className="rounded-3xl bg-[var(--card-bg-light)] p-5 shadow-sm dark:bg-[var(--card-bg-dark)] dark:border dark:border-[var(--border-dark)] sm:p-6">
              <p className="text-xs font-semibold uppercase tracking-[0.18em] text-[var(--text-secondary)]">
                Who&apos;s in so far
              </p>
              <div className="mt-3 divide-y divide-[var(--border-light)] dark:divide-[var(--border-dark)]">
                {sortedShares.map((share) => {
                  const isMe =
                    name.length > 0 &&
                    share.person_name.toLowerCase() === name.toLowerCase();
                  return (
                    <div
                      key={share.id}
                      className="flex items-center justify-between gap-3 py-2.5 text-sm"
                    >
                      <div className="flex items-center gap-2 min-w-0">
                        <span className="font-semibold text-[var(--accent)] truncate dark:text-white">
                          {share.person_name}
                        </span>
                        <span
                          className={`rounded-full px-2 py-0.5 text-[11px] font-medium ${
                            share.paid
                              ? "bg-emerald-100 text-emerald-700 dark:bg-emerald-900/40 dark:text-emerald-300"
                              : "bg-amber-100 text-amber-800 dark:bg-amber-900/40 dark:text-amber-300"
                          }`}
                        >
                          {share.paid ? "Paid" : "Unpaid"}
                        </span>
                      </div>
                      <div className="flex items-center gap-3 shrink-0">
                        {!share.paid && (
                          <button
                            type="button"
                            onClick={() =>
                              claimIdentityAndOpen(share.person_name)
                            }
                            className="text-xs font-semibold text-[var(--primary-dark)] hover:underline dark:text-[var(--primary-light)] cursor-pointer"
                          >
                            {isMe ? "Edit" : "This is me"}
                          </button>
                        )}
                        <span className="font-mono font-semibold text-[var(--accent)] dark:text-white">
                          {formatMoney(share.total, currency)}
                        </span>
                      </div>
                    </div>
                  );
                })}
              </div>
            </div>
          )}

          <div className="rounded-3xl bg-[var(--primary)] p-5 text-white shadow-lg sm:p-7">
            <p className="text-sm text-white/85">
              Choose what you had. We&apos;ll calculate your tax and tip
              automatically.
            </p>
            <button
              type="button"
              onClick={beginPicking}
              className="mt-4 inline-flex w-full items-center justify-center gap-3 rounded-2xl bg-white px-5 py-4 text-base font-bold text-[var(--primary-dark)] cursor-pointer hover:bg-white/95 transition-colors"
            >
              {name ? `Pick items as ${name}` : "Choose my items"}
              <FaArrowRight size={14} />
            </button>
          </div>
        </>
      )}

      {stage === "picker" && (
        <>
          <button
            type="button"
            onClick={() => setStage("receipt")}
            className="inline-flex items-center gap-2 text-sm font-semibold text-[var(--text-secondary)] cursor-pointer"
          >
            <FaChevronLeft size={12} /> Receipt
          </button>
          <div className="flex items-end justify-between gap-3">
            <div>
              <p className="text-xs font-semibold uppercase tracking-[0.18em] text-[var(--text-secondary)]">
                Picking as {name}
              </p>
              <h2 className="mt-1 text-2xl font-bold text-[var(--accent)] dark:text-white">
                What did you have?
              </h2>
            </div>
            <button
              type="button"
              onClick={() => openNamePrompt(name)}
              className="shrink-0 text-xs font-semibold text-[var(--primary-dark)] hover:underline dark:text-[var(--primary-light)] cursor-pointer"
            >
              Change name
            </button>
          </div>
          <div className="overflow-hidden rounded-3xl bg-[var(--card-bg-light)] shadow-sm dark:bg-[var(--card-bg-dark)] dark:border dark:border-[var(--border-dark)]">
            {bill.items.map((item) => {
              const assignments = getAssignments(item);
              const paid = isLazyItemPaid(assignments, bill.person_shares);
              const mine = assignedItemIds.has(item.id);
              const available = remainingLazyPercentage(assignments, name);
              const myAssignment = assignments.find(
                (entry) =>
                  entry.person_name.toLowerCase() === name.toLowerCase(),
              );
              const locked = isLazyItemSelectionLocked(
                paid,
                Boolean(currentShare?.paid),
              );
              const unavailable = !mine && available < 1;
              return (
                <div
                  key={item.id}
                  className={`flex items-center gap-3 border-b border-[var(--border-light)] px-4 py-4 last:border-0 dark:border-[var(--border-dark)] ${locked ? "opacity-50" : ""}`}
                >
                  <button
                    type="button"
                    aria-label={`${mine ? "Unselect" : "Select"} ${item.name}`}
                    disabled={unavailable || locked || isSavingSelection}
                    onClick={() => toggleItem(item)}
                    className={`flex h-7 w-7 shrink-0 items-center justify-center rounded-lg border-2 cursor-pointer disabled:cursor-not-allowed ${mine ? "border-[var(--primary)] bg-[var(--primary)] text-white" : "border-[var(--border-light)] dark:border-[var(--border-dark)]"}`}
                  >
                    {mine && <FaCheck size={12} />}
                  </button>
                  <div
                    className={`min-w-0 flex-1 ${locked ? "line-through" : ""}`}
                  >
                    <p className="font-medium text-[var(--accent)] dark:text-white">
                      {item.name}
                    </p>
                    <p className="text-xs text-[var(--text-secondary)] font-mono">
                      {locked
                        ? paid
                          ? "Paid"
                          : currentShare?.paid
                            ? "Your share paid"
                            : "Part of this item paid"
                        : unavailable
                          ? `Taken by ${formatShortNames(assignments) || "someone"}`
                          : mine &&
                              myAssignment &&
                              myAssignment.percentage < 100
                            ? `${Math.round(myAssignment.percentage)}% · ${formatMoney((item.price * myAssignment.percentage) / 100, currency)} of ${formatMoney(item.price, currency)}`
                            : available < 100
                              ? `${Math.floor(available)}% unclaimed · ${formatMoney((item.price * available) / 100, currency)}`
                              : formatMoney(item.price, currency)}
                    </p>
                  </div>
                  <button
                    type="button"
                    disabled={unavailable || locked || isSavingSelection}
                    onClick={() => openSplit(item)}
                    aria-label={`Edit split for ${item.name}`}
                    className="rounded-xl p-3 text-[var(--text-secondary)] hover:bg-[var(--secondary)] dark:hover:bg-white/10 disabled:opacity-30 cursor-pointer disabled:cursor-not-allowed"
                  >
                    <FaPeopleGroup size={15} />
                  </button>
                </div>
              );
            })}
          </div>

          {totals && (totals.total > 0 || selectionChanged) && (
            <div className="space-y-3 rounded-2xl bg-[var(--card-bg-light)] p-4 shadow-sm dark:bg-[var(--card-bg-dark)] dark:border dark:border-[var(--border-dark)]">
              <div className="flex items-center justify-between text-xs text-[var(--text-secondary)]">
                <span>
                  Selected:{" "}
                  <span className="font-mono">
                    {formatMoney(totals.subtotal, currency)}
                  </span>
                  {" + "}
                  <span className="font-mono">
                    {formatMoney(totals.tax_share + totals.tip_share, currency)}
                  </span>{" "}
                  tax/tip
                </span>
                <span className="font-mono text-sm font-bold text-[var(--accent)] dark:text-white">
                  {formatMoney(totals.total, currency)}
                </span>
              </div>
              <button
                type="button"
                disabled={isSavingSelection}
                onClick={() => void reviewSelection()}
                className="flex w-full items-center justify-center gap-3 rounded-2xl bg-[var(--primary)] px-5 py-4 font-bold text-white shadow-md disabled:opacity-70 cursor-pointer"
              >
                {isSavingSelection ? "Saving choices…" : "Review & pay"}
                {!isSavingSelection && <FaArrowRight size={14} />}
              </button>
            </div>
          )}
        </>
      )}

      {stage === "pay" && totals && (
        <>
          <button
            type="button"
            onClick={() => setStage("picker")}
            className="inline-flex items-center gap-2 text-sm font-semibold text-[var(--text-secondary)] cursor-pointer"
          >
            <FaChevronLeft size={12} /> Back to items
          </button>
          <div className="rounded-3xl bg-[var(--card-bg-light)] p-6 shadow-sm dark:bg-[var(--card-bg-dark)] dark:border dark:border-[var(--border-dark)]">
            <p className="text-xs font-semibold uppercase tracking-[0.18em] text-[var(--text-secondary)]">
              Your total
            </p>
            <p className="mt-2 font-mono text-5xl font-bold tracking-tight text-[var(--accent)] dark:text-white">
              {formatMoney(totals.total, currency)}
            </p>
            <div className="mt-6 space-y-2 border-t border-[var(--border-light)] pt-4 text-sm text-[var(--accent)] dark:border-[var(--border-dark)] dark:text-white">
              <div className="flex justify-between">
                <span className="text-[var(--text-secondary)]">Your items</span>
                <span className="font-mono">
                  {formatMoney(totals.subtotal, currency)}
                </span>
              </div>
              <div className="flex justify-between">
                <span className="text-[var(--text-secondary)]">Tax</span>
                <span className="font-mono">
                  {formatMoney(totals.tax_share, currency)}
                </span>
              </div>
              {totals.tip_share > 0 && (
                <div className="flex justify-between">
                  <span className="text-[var(--text-secondary)]">Tip</span>
                  <span className="font-mono">
                    {formatMoney(totals.tip_share, currency)}
                  </span>
                </div>
              )}
            </div>
          </div>
          <div className="rounded-3xl bg-[var(--card-bg-light)] p-5 shadow-sm dark:bg-[var(--card-bg-dark)] dark:border dark:border-[var(--border-dark)]">
            {currentShare?.paid ? (
              <div className="flex items-center gap-3 text-emerald-700 dark:text-emerald-400">
                <div className="flex h-10 w-10 items-center justify-center rounded-full bg-emerald-100 dark:bg-emerald-900/40">
                  <FaCheck size={16} />
                </div>
                <div>
                  <h2 className="font-bold">You&apos;re all paid up</h2>
                  <p className="text-xs text-[var(--text-secondary)]">
                    Your items are marked paid on this receipt.
                  </p>
                </div>
              </div>
            ) : (
              <>
                <h2 className="font-bold text-lg text-[var(--accent)] dark:text-white">
                  Send {formatMoney(totals.total, currency)}
                </h2>
                {venmo && (
                  <a
                    href={
                      isMobileDevice
                        ? buildVenmoPayUrl(
                            venmo.identifier,
                            totals.total.toFixed(2),
                            bill.name,
                          )
                        : buildVenmoWebPayUrl(
                            venmo.identifier,
                            totals.total.toFixed(2),
                            bill.name,
                          )
                    }
                    target={isMobileDevice ? undefined : "_blank"}
                    rel={isMobileDevice ? undefined : "noopener noreferrer"}
                    className="mt-4 flex items-center justify-center rounded-2xl bg-[var(--primary)] px-4 py-4 font-bold text-white no-underline transition-opacity hover:opacity-90"
                  >
                    Pay {formatMoney(totals.total, currency)} on Venmo
                  </a>
                )}
                {configuredMethods.length > 0 && (
                  <div className="mt-4 space-y-2">
                    {configuredMethods.map((method) => {
                      const key = `${method.name}-${method.identifier}`;
                      const copied = copiedMethodKey === key;
                      return (
                        <button
                          key={key}
                          type="button"
                          onClick={() =>
                            void copyMethodIdentifier(key, method.identifier)
                          }
                          className="flex w-full items-center justify-between rounded-xl border border-[var(--border-light)] px-3.5 py-2.5 text-sm text-[var(--accent)] dark:border-[var(--border-dark)] dark:text-white cursor-pointer"
                        >
                          <span>
                            <span className="text-[var(--text-secondary)]">
                              {method.name}:{" "}
                            </span>
                            <span className="font-semibold">
                              {method.identifier}
                            </span>
                          </span>
                          <span className="inline-flex items-center gap-1 text-xs font-medium text-[var(--primary-dark)] dark:text-[var(--primary-light)]">
                            {copied ? (
                              <>
                                <FaCheck size={10} /> Copied
                              </>
                            ) : (
                              <>
                                <FaCopy size={10} /> Copy
                              </>
                            )}
                          </span>
                        </button>
                      );
                    })}
                  </div>
                )}
                <button
                  type="button"
                  disabled={isPaying || !currentShare?.id}
                  onClick={markPaid}
                  className="mt-5 w-full rounded-2xl border border-[var(--border-light)] px-4 py-3.5 text-sm font-semibold text-[var(--accent)] hover:bg-[var(--secondary)] disabled:opacity-50 dark:border-[var(--border-dark)] dark:text-white dark:hover:bg-white/5 cursor-pointer"
                >
                  {isPaying ? "Saving…" : "I've sent payment — Mark as paid"}
                </button>
                <p className="mt-2 text-center text-xs text-[var(--text-secondary)]">
                  Tap after paying so friends see your items are covered.
                </p>
              </>
            )}
          </div>
        </>
      )}

      {error && (
        <p
          role="alert"
          className="rounded-2xl bg-red-50 px-4 py-3 text-sm text-red-600 dark:bg-red-950/30 dark:text-red-300"
        >
          {error}
        </p>
      )}
      {showJoin && (
        <div className="fixed inset-0 z-50 flex items-end justify-center bg-black/40 p-4 sm:items-center">
          <div className="w-full max-w-md rounded-3xl bg-[var(--card-bg-light)] p-6 shadow-2xl dark:bg-[var(--card-bg-dark)]">
            <h2 className="text-xl font-bold text-[var(--accent)] dark:text-white">
              What should we call you?
            </h2>
            <p className="mt-2 text-sm text-[var(--text-secondary)]">
              Use a name friends will recognize.
            </p>
            <input
              value={nameInput}
              maxLength={30}
              onChange={(event) => setNameInput(event.target.value)}
              onKeyDown={(event) => event.key === "Enter" && void saveName()}
              placeholder="Your name"
              className="mt-5 w-full rounded-2xl border border-[var(--border-light)] bg-white px-4 py-3 dark:border-[var(--border-dark)] dark:bg-black/20 dark:text-white"
            />
            <div className="mt-5 flex gap-3">
              <button
                type="button"
                onClick={() => setShowJoin(false)}
                className="flex-1 rounded-2xl border border-[var(--border-light)] px-4 py-3 text-sm font-semibold text-[var(--text-secondary)] cursor-pointer dark:border-[var(--border-dark)]"
              >
                Cancel
              </button>
              <button
                type="button"
                onClick={() => void saveName()}
                className="flex-1 rounded-2xl bg-[var(--primary)] px-4 py-3 text-sm font-semibold text-white cursor-pointer"
              >
                Continue
              </button>
            </div>
          </div>
        </div>
      )}
      {splitItemId !== null && (
        <div className="fixed inset-0 z-50 flex items-end justify-center bg-black/40 p-4 sm:items-center">
          <div className="w-full max-w-md rounded-3xl bg-[var(--card-bg-light)] p-6 shadow-2xl dark:bg-[var(--card-bg-dark)]">
            <p className="text-xs font-semibold uppercase tracking-[0.18em] text-[var(--text-secondary)]">
              Split item
            </p>
            <h2 className="mt-2 text-xl font-bold text-[var(--accent)] dark:text-white">
              {`Split ${bill.items.find((item) => item.id === splitItemId)?.name ?? "item"}`}
            </h2>
            <p className="mt-2 text-sm text-[var(--text-secondary)]">
              Choose how much you had. The rest stays available for someone else
              to claim.
            </p>
            <div className="mt-2 flex items-center justify-between text-sm font-semibold text-[var(--accent)] dark:text-white">
              <span>You · {splitPercentage}%</span>
              <span>
                {Math.max(0, splitUnclaimedCapacity - splitPercentage)}%
                unclaimed
              </span>
            </div>
            <input
              aria-label="Your share percentage"
              type="range"
              min="1"
              max={splitMaximum}
              step="1"
              value={splitPercentage}
              onChange={(event) =>
                setSplitPercentage(Number(event.target.value))
              }
              className="mt-2 w-full accent-[var(--primary)]"
            />
            <div className="mt-5 flex gap-3">
              <button
                type="button"
                onClick={() => {
                  setSplitItemId(null);
                }}
                className="flex-1 rounded-2xl border border-[var(--border-light)] px-4 py-3 text-sm font-semibold text-[var(--text-secondary)] cursor-pointer dark:border-[var(--border-dark)]"
              >
                Cancel
              </button>
              <button
                type="button"
                onClick={setSplit}
                disabled={splitMaximum < 1}
                className="flex-1 rounded-2xl bg-[var(--primary)] px-4 py-3 text-sm font-semibold text-white cursor-pointer"
              >
                Apply split
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}
