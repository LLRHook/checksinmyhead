"use client";

import { useEffect, useRef, useState } from "react";
import { FaCheck, FaCopy, FaTrash } from "react-icons/fa6";
import {
  type Bill,
  deleteBill,
  type ItemAssignment,
  splitBillUnclaimed,
  toggleBillItemClaim,
  updatePersonSharePaid,
} from "@/lib/api";
import { formatMoney, roundCurrency } from "@/lib/currency";
import {
  formatItemClaimSubtitle,
  isLazyItemPaid,
  itemSlotSummary,
  lazyBillPaidTotal,
  lazyBillRemainingCurrency,
  lazyBillRemainingTotal,
} from "@/lib/lazy-bill";
import { buildVenmoPayUrl, buildVenmoWebPayUrl } from "@/lib/venmo";

interface LazyBillBoardProps {
  bill: Bill;
  token: string;
  tabId?: string;
  refreshBill?: (updatedBill?: Bill) => Promise<void>;
}

const GLOBAL_NAME_KEY = "billington_display_name";
const SPLIT_PRESETS = [1, 2, 3, 4, 5, 6];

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
  const [billOverride, setBillOverride] = useState<{
    source: Bill;
    bill: Bill;
  } | null>(null);
  const bill =
    billOverride?.source === initialBill ? billOverride.bill : initialBill;

  const storageKey = tabId
    ? `billington_member_${tabId}`
    : `billington_lazy_bill_${bill.id}`;

  const [name, setName] = useState("");
  const [nameInput, setNameInput] = useState("");
  const [editingName, setEditingName] = useState(false);
  const [pendingItemId, setPendingItemId] = useState<number | null>(null);
  const [openSplitItemId, setOpenSplitItemId] = useState<number | null>(null);
  const [busyItemId, setBusyItemId] = useState<number | null>(null);
  const [isSplittingUnclaimed, setIsSplittingUnclaimed] = useState(false);
  const [isPaying, setIsPaying] = useState(false);
  const [copiedKey, setCopiedKey] = useState<string | null>(null);
  const [confirmDelete, setConfirmDelete] = useState(false);
  const [deleted, setDeleted] = useState(false);
  const [isMobileDevice, setIsMobileDevice] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const nameInputRef = useRef<HTMLInputElement>(null);

  useEffect(() => {
    if ((editingName || pendingItemId != null) && nameInputRef.current) {
      nameInputRef.current.scrollIntoView({
        behavior: "smooth",
        block: "nearest",
      });
      nameInputRef.current.focus();
    }
  }, [editingName, pendingItemId]);

  const currency = bill.currency_code ?? "USD";
  const remainingCurrency = lazyBillRemainingCurrency(bill);
  const paidTotal = lazyBillPaidTotal(bill);
  const remainingTotal = lazyBillRemainingTotal(bill);

  useEffect(() => {
    setIsMobileDevice(/iPhone|iPad|iPod|Android/i.test(navigator.userAgent));
  }, []);

  useEffect(() => {
    const raw =
      localStorage.getItem(storageKey) ?? localStorage.getItem(GLOBAL_NAME_KEY);
    if (!raw) return;
    try {
      const parsed = JSON.parse(raw) as { display_name?: string } | string;
      const saved =
        typeof parsed === "string" ? parsed : (parsed.display_name ?? "");
      if (saved.trim()) setName(saved.trim());
    } catch {
      if (raw.trim().length <= 30) setName(raw.trim());
    }
  }, [storageKey]);

  const applyUpdatedBill = async (updated: Bill) => {
    if (refreshBill) {
      await refreshBill(updated);
    } else {
      setBillOverride({ source: initialBill, bill: updated });
    }
  };

  const persistName = (nextName: string) => {
    const trimmed = nextName.trim();
    if (!trimmed || trimmed.length > 30) {
      setError("Enter a name between 1 and 30 characters.");
      return null;
    }
    localStorage.setItem(storageKey, JSON.stringify({ display_name: trimmed }));
    localStorage.setItem(GLOBAL_NAME_KEY, trimmed);
    setName(trimmed);
    setEditingName(false);
    setError(null);
    return trimmed;
  };

  const currentShare = name
    ? bill.person_shares.find(
        (share) => share.person_name.toLowerCase() === name.toLowerCase(),
      )
    : undefined;

  const runToggleClaim = async (itemId: number, activeName: string) => {
    setBusyItemId(itemId);
    setError(null);
    try {
      const updated = await toggleBillItemClaim(
        bill.id,
        itemId,
        { person_name: activeName },
        token,
      );
      await applyUpdatedBill(updated);
    } catch (caught) {
      setError(
        caught instanceof Error ? caught.message : "Could not update item.",
      );
    } finally {
      setBusyItemId(null);
    }
  };

  const handleItemTap = async (itemId: number) => {
    if (busyItemId != null) return;
    if (!name) {
      setPendingItemId(itemId);
      setEditingName(true);
      return;
    }
    await runToggleClaim(itemId, name);
  };

  const handleSetSplitWays = async (itemId: number, ways: number) => {
    setBusyItemId(itemId);
    setError(null);
    try {
      const updated = await toggleBillItemClaim(
        bill.id,
        itemId,
        {
          person_name: name,
          split_ways: ways,
          set_split_only: true,
        },
        token,
      );
      await applyUpdatedBill(updated);
      setOpenSplitItemId(null);
    } catch (caught) {
      setError(
        caught instanceof Error ? caught.message : "Could not update split.",
      );
    } finally {
      setBusyItemId(null);
    }
  };

  const handleSaveName = async () => {
    const saved = persistName(nameInput);
    if (!saved) return;
    if (pendingItemId != null) {
      const itemId = pendingItemId;
      setPendingItemId(null);
      await runToggleClaim(itemId, saved);
    }
  };

  const handleSplitUnclaimed = async () => {
    setIsSplittingUnclaimed(true);
    setError(null);
    try {
      const updated = await splitBillUnclaimed(bill.id, undefined, token);
      await applyUpdatedBill(updated);
    } catch (caught) {
      setError(
        caught instanceof Error
          ? caught.message
          : "Could not split unclaimed items.",
      );
    } finally {
      setIsSplittingUnclaimed(false);
    }
  };

  const handleMarkPaid = async () => {
    if (!currentShare?.id) return;
    setIsPaying(true);
    setError(null);
    try {
      await updatePersonSharePaid(bill.id, currentShare.id, true, token);
      if (refreshBill) await refreshBill();
      else {
        setBillOverride({
          source: initialBill,
          bill: {
            ...bill,
            person_shares: bill.person_shares.map((s) =>
              s.id === currentShare.id ? { ...s, paid: true } : s,
            ),
          },
        });
      }
    } catch {
      setError("Could not mark your share paid yet.");
    } finally {
      setIsPaying(false);
    }
  };

  const copyMethod = async (key: string, value: string) => {
    try {
      await navigator.clipboard.writeText(value);
      setCopiedKey(key);
      window.setTimeout(() => {
        setCopiedKey((curr) => (curr === key ? null : curr));
      }, 1800);
    } catch {
      // Clipboard may be unavailable outside HTTPS.
    }
  };

  const handleDeleteBill = async () => {
    try {
      await deleteBill(bill.id, token);
      setDeleted(true);
    } catch {
      setError("Could not delete this bill.");
    }
  };

  if (deleted) {
    return (
      <div className="pixel-card rounded-xl p-8 text-center">
        <p className="font-mono text-xs uppercase tracking-[0.16em] text-[var(--text-secondary)]">
          Deleted
        </p>
        <h2 className="mt-2 text-xl font-bold text-[var(--accent)] dark:text-white">
          This shared bill has been removed.
        </h2>
      </div>
    );
  }

  const configuredMethods = (bill.payment_methods ?? []).filter(
    (m) => m.identifier?.trim().length > 0,
  );
  const venmo = configuredMethods.find((m) =>
    m.name.toLowerCase().includes("venmo"),
  );
  const sortedShares = [...bill.person_shares].sort((a, b) =>
    a.person_name.localeCompare(b.person_name, undefined, {
      sensitivity: "base",
    }),
  );
  const existingUnpaidNames = sortedShares
    .filter((s) => !s.paid)
    .map((s) => s.person_name);
  const unclaimedCount = bill.items.filter(
    (item) => !itemSlotSummary(item, currency).isFullyClaimed,
  ).length;
  const venmoAmountUSD =
    currentShare && currency !== "USD" && (bill.usd_exchange_rate ?? 0) > 0
      ? roundCurrency(currentShare.total * (bill.usd_exchange_rate ?? 1), "USD")
      : currentShare?.total;

  return (
    <div className="space-y-4">
      {/* Identity bar */}
      <div
        className={`pixel-card rounded-xl px-4 py-3 ${
          pendingItemId != null ? "border-[var(--primary)]" : ""
        }`}
      >
        {!name || editingName ? (
          <div className="space-y-2.5">
            <div className="flex flex-col gap-2 sm:flex-row sm:items-center">
              <label
                htmlFor="lazy-name-input"
                className="font-mono text-[11px] font-semibold uppercase tracking-[0.14em] text-[var(--text-secondary)] shrink-0"
              >
                {pendingItemId != null
                  ? "Who's claiming this?"
                  : "Your name to tap items"}
              </label>
              <div className="flex flex-1 gap-2">
                <input
                  ref={nameInputRef}
                  id="lazy-name-input"
                  value={nameInput}
                  onChange={(e) => setNameInput(e.target.value)}
                  onKeyDown={(e) => {
                    if (e.key === "Enter") void handleSaveName();
                  }}
                  maxLength={30}
                  placeholder="Alex"
                  className="min-w-0 flex-1 rounded-lg border-[1.5px] border-[var(--border-light)] bg-white px-3 py-2 text-sm text-[var(--accent)] focus:border-[var(--primary)] focus:outline-none dark:border-[var(--border-dark)] dark:bg-[#0c0f0f] dark:text-white"
                />
                <button
                  type="button"
                  onClick={() => void handleSaveName()}
                  className="pixel-btn rounded-lg bg-[var(--primary)] px-4 py-2 text-xs font-bold uppercase tracking-wide text-white cursor-pointer"
                >
                  Save
                </button>
              </div>
            </div>
            {existingUnpaidNames.length > 0 && (
              <div className="flex flex-wrap items-center gap-1.5">
                <span className="text-[11px] text-[var(--text-secondary)]">
                  Or tap:
                </span>
                {existingUnpaidNames.map((existing) => (
                  <button
                    key={existing}
                    type="button"
                    onClick={() => {
                      const saved = persistName(existing);
                      if (saved && pendingItemId != null) {
                        const target = pendingItemId;
                        setPendingItemId(null);
                        void runToggleClaim(target, saved);
                      }
                    }}
                    className="rounded-md border border-[var(--border-light)] bg-[var(--secondary)] px-2.5 py-1 text-xs font-semibold text-[var(--accent)] hover:border-[var(--primary)] dark:border-[var(--border-dark)] dark:bg-white/5 dark:text-white cursor-pointer"
                  >
                    {existing}
                  </button>
                ))}
              </div>
            )}
          </div>
        ) : (
          <div className="flex items-center justify-between gap-2">
            <p className="text-sm text-[var(--accent)] dark:text-white">
              Tapping as <span className="font-bold">{name}</span>
              <span className="ml-2 text-xs text-[var(--text-secondary)]">
                — tap any item you had
              </span>
            </p>
            <button
              type="button"
              onClick={() => {
                setNameInput(name);
                setEditingName(true);
              }}
              className="font-mono text-xs font-semibold text-[var(--primary-dark)] hover:underline dark:text-[var(--primary-light)] cursor-pointer shrink-0"
            >
              Change
            </button>
          </div>
        )}
      </div>

      {error && (
        <p className="rounded-lg border border-red-300 bg-red-50 px-3 py-2 text-xs font-medium text-red-800 dark:border-red-900 dark:bg-red-950/40 dark:text-red-200">
          {error}
        </p>
      )}

      {/* Main thermal receipt card */}
      <div className="pixel-card rounded-xl p-4 sm:p-6">
        <div className="flex items-center justify-between gap-2 pb-3">
          <p className="font-mono text-[11px] font-bold uppercase tracking-[0.16em] text-[var(--text-secondary)]">
            Receipt · {bill.items.length} item
            {bill.items.length === 1 ? "" : "s"}
          </p>
          {unclaimedCount > 0 ? (
            <span className="font-mono text-[11px] font-semibold text-amber-800 bg-amber-100 px-2 py-0.5 rounded dark:bg-amber-900/40 dark:text-amber-300">
              {unclaimedCount} open
            </span>
          ) : (
            <span className="font-mono text-[11px] font-semibold text-emerald-700 bg-emerald-100 px-2 py-0.5 rounded dark:bg-emerald-900/40 dark:text-emerald-300">
              All claimed
            </span>
          )}
        </div>

        <div className="receipt-rule divide-y divide-dashed divide-[var(--border-light)] dark:divide-[var(--border-dark)]">
          {bill.items.map((item) => {
            const assignments = item.assignments ?? [];
            const summary = itemSlotSummary(item, currency);
            const paid = isLazyItemPaid(assignments, bill.person_shares);
            const mine =
              name.length > 0 &&
              assignments.some(
                (a) => a.person_name.toLowerCase() === name.toLowerCase(),
              );
            const locked = paid || Boolean(currentShare?.paid);
            const busy = busyItemId === item.id;
            const namesLabel = formatShortNames(assignments);
            const splitOpen = openSplitItemId === item.id;

            return (
              <div key={item.id} className="py-2.5">
                <div className="flex items-center gap-2.5">
                  <button
                    type="button"
                    disabled={locked || busy}
                    onClick={() => void handleItemTap(item.id)}
                    className={`flex min-w-0 flex-1 items-center gap-2.5 text-left cursor-pointer disabled:cursor-not-allowed ${
                      locked ? "opacity-55" : ""
                    }`}
                  >
                    <span
                      className={`flex h-6 w-6 shrink-0 items-center justify-center rounded-md border-[1.5px] transition-colors ${
                        mine
                          ? "border-[#1e2d30] bg-[var(--primary)] text-white"
                          : "border-[var(--border-light)] bg-white dark:border-[var(--border-dark)] dark:bg-[#0c0f0f]"
                      }`}
                    >
                      {mine && <FaCheck size={11} />}
                    </span>
                    <span className="min-w-0 flex-1">
                      <span
                        className={`block truncate text-sm font-medium text-[var(--accent)] dark:text-white ${
                          paid ? "line-through" : ""
                        }`}
                      >
                        {item.name}
                      </span>
                      <span className="block text-[11px] text-[var(--text-secondary)]">
                        {formatItemClaimSubtitle(
                          summary,
                          namesLabel,
                          formatMoney(summary.perSlotPrice, currency),
                          paid,
                          "Tap to claim",
                        )}
                      </span>
                    </span>
                  </button>

                  {!locked && (
                    <button
                      type="button"
                      onClick={() =>
                        setOpenSplitItemId(splitOpen ? null : item.id)
                      }
                      aria-label={`Set split count for ${item.name}`}
                      className={`shrink-0 rounded-md border px-2 py-1 font-mono text-[11px] font-bold cursor-pointer ${
                        summary.effectiveSlots > 1 || splitOpen
                          ? "border-[var(--primary)] bg-[var(--primary)]/10 text-[var(--primary-dark)] dark:text-[var(--primary-light)]"
                          : "border-[var(--border-light)] text-[var(--text-secondary)] hover:border-[var(--primary)] dark:border-[var(--border-dark)]"
                      }`}
                    >
                      ÷{summary.effectiveSlots}
                    </button>
                  )}

                  <span className="shrink-0 font-mono text-sm font-semibold text-[var(--accent)] dark:text-white">
                    {formatMoney(item.price, currency)}
                  </span>
                </div>

                {splitOpen && (
                  <div className="mt-2 ml-8 flex flex-wrap items-center gap-1.5">
                    <span className="font-mono text-[10px] uppercase tracking-wider text-[var(--text-secondary)] mr-1">
                      Split ways:
                    </span>
                    {SPLIT_PRESETS.map((ways) => (
                      <button
                        key={ways}
                        type="button"
                        disabled={busy}
                        onClick={() => void handleSetSplitWays(item.id, ways)}
                        className={`rounded-md border px-2.5 py-1 font-mono text-xs font-bold cursor-pointer ${
                          (item.split_ways ?? 1) === ways
                            ? "border-[#1e2d30] bg-[var(--primary)] text-white"
                            : "border-[var(--border-light)] bg-[var(--secondary)] text-[var(--accent)] dark:border-[var(--border-dark)] dark:bg-white/5 dark:text-white"
                        }`}
                      >
                        ÷{ways}
                      </button>
                    ))}
                  </div>
                )}
              </div>
            );
          })}
        </div>

        {/* 1-tap split unclaimed */}
        {unclaimedCount > 0 && sortedShares.length > 0 && (
          <div className="mt-3 flex flex-wrap items-center justify-between gap-2 rounded-lg border border-amber-300 bg-amber-50 px-3 py-2 text-xs text-amber-900 dark:border-amber-800 dark:bg-amber-950/30 dark:text-amber-200">
            <span>
              {unclaimedCount} item{unclaimedCount === 1 ? "" : "s"} still
              unclaimed
            </span>
            <button
              type="button"
              disabled={isSplittingUnclaimed}
              onClick={() => void handleSplitUnclaimed()}
              className="rounded-md border border-amber-600/40 bg-white px-2.5 py-1 font-mono text-[11px] font-bold text-amber-900 hover:bg-amber-100 disabled:opacity-60 dark:bg-amber-900/40 dark:text-amber-100 cursor-pointer"
            >
              {isSplittingUnclaimed ? "Splitting…" : "Split evenly"}
            </button>
          </div>
        )}

        {/* Receipt totals */}
        <div className="receipt-rule mt-3 space-y-1.5 pt-3 text-sm">
          <div className="flex justify-between text-[var(--text-secondary)]">
            <span>Subtotal</span>
            <span className="font-mono">
              {formatMoney(bill.subtotal, currency)}
            </span>
          </div>
          {bill.tax > 0 && (
            <div className="flex justify-between text-[var(--text-secondary)]">
              <span>{bill.tax_included ? "Tax (included)" : "Tax"}</span>
              <span className="font-mono">
                {formatMoney(bill.tax, currency)}
              </span>
            </div>
          )}
          {(bill.service_charge ?? 0) > 0 && (
            <div className="flex justify-between text-[var(--text-secondary)]">
              <span>Service charge</span>
              <span className="font-mono">
                {formatMoney(bill.service_charge ?? 0, currency)}
              </span>
            </div>
          )}
          {bill.tip_amount > 0 && (
            <div className="flex justify-between text-[var(--text-secondary)]">
              <span>
                {bill.tip_percentage > 0
                  ? `Tip (${Math.round(bill.tip_percentage)}%)`
                  : "Tip"}
              </span>
              <span className="font-mono">
                {formatMoney(bill.tip_amount, currency)}
              </span>
            </div>
          )}
          <div className="flex justify-between border-t border-[var(--border-light)] pt-2 font-bold text-[var(--accent)] dark:border-[var(--border-dark)] dark:text-white">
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
          <div className="flex justify-between pt-1 text-base font-bold text-[var(--accent)] dark:text-white">
            <span>Remaining</span>
            <span className="font-mono">
              {formatMoney(remainingTotal, remainingCurrency)}
            </span>
          </div>
        </div>
      </div>

      {/* Inline Pay Card for current person */}
      {currentShare && currentShare.total > 0 && (
        <div className="pixel-card rounded-xl p-4 sm:p-5">
          <div className="flex items-start justify-between gap-3">
            <div>
              <p className="font-mono text-[11px] font-bold uppercase tracking-[0.14em] text-[var(--text-secondary)]">
                {currentShare.person_name}&apos;s share
              </p>
              <p className="mt-0.5 font-mono text-3xl font-bold text-[var(--accent)] dark:text-white">
                {formatMoney(currentShare.total, currency)}
              </p>
              <p className="mt-0.5 font-mono text-[11px] text-[var(--text-secondary)]">
                Items {formatMoney(currentShare.subtotal, currency)}
                {currentShare.tax_share > 0
                  ? ` + Fee/Tax ${formatMoney(currentShare.tax_share, currency)}`
                  : ""}
                {currentShare.tip_share > 0
                  ? ` + Tip ${formatMoney(currentShare.tip_share, currency)}`
                  : ""}
              </p>
            </div>
            {currentShare.paid && (
              <span className="inline-flex items-center gap-1 rounded-md bg-emerald-100 px-2.5 py-1 font-mono text-xs font-bold text-emerald-800 dark:bg-emerald-900/40 dark:text-emerald-300">
                <FaCheck size={11} /> Paid
              </span>
            )}
          </div>

          {!currentShare.paid && (
            <div className="mt-4 space-y-2.5">
              {venmo && venmoAmountUSD != null && (
                <a
                  href={
                    isMobileDevice
                      ? buildVenmoPayUrl(
                          venmo.identifier,
                          venmoAmountUSD.toFixed(2),
                          bill.name,
                        )
                      : buildVenmoWebPayUrl(
                          venmo.identifier,
                          venmoAmountUSD.toFixed(2),
                          bill.name,
                        )
                  }
                  target={isMobileDevice ? undefined : "_blank"}
                  rel={isMobileDevice ? undefined : "noopener noreferrer"}
                  className="pixel-btn flex w-full items-center justify-center rounded-lg bg-[var(--primary)] px-4 py-3 text-sm font-bold text-white no-underline"
                >
                  Pay {formatMoney(venmoAmountUSD, "USD")} on Venmo
                </a>
              )}

              {configuredMethods.length > 0 && (
                <div className="grid grid-cols-1 gap-2 sm:grid-cols-2">
                  {configuredMethods.map((method) => {
                    const key = `${method.name}-${method.identifier}`;
                    const copied = copiedKey === key;
                    return (
                      <button
                        key={key}
                        type="button"
                        onClick={() => void copyMethod(key, method.identifier)}
                        className="flex items-center justify-between gap-2 rounded-lg border border-[var(--border-light)] bg-[var(--secondary)] px-3 py-2 text-xs text-[var(--accent)] dark:border-[var(--border-dark)] dark:bg-white/5 dark:text-white cursor-pointer"
                      >
                        <span className="truncate font-semibold">
                          {method.name}: {method.identifier}
                        </span>
                        <span className="inline-flex shrink-0 items-center gap-1 font-mono text-[11px] text-[var(--text-secondary)]">
                          <FaCopy size={11} />
                          {copied ? "Copied" : "Copy"}
                        </span>
                      </button>
                    );
                  })}
                </div>
              )}

              <button
                type="button"
                disabled={isPaying}
                onClick={() => void handleMarkPaid()}
                className="w-full rounded-lg border-[1.5px] border-[var(--border-light)] bg-white px-4 py-2.5 text-sm font-semibold text-[var(--accent)] hover:border-[var(--primary)] disabled:opacity-60 dark:border-[var(--border-dark)] dark:bg-[#0c0f0f] dark:text-white cursor-pointer"
              >
                {isPaying ? "Saving…" : "I paid — mark my share paid"}
              </button>
            </div>
          )}
        </div>
      )}

      {/* Who's in so far */}
      {sortedShares.length > 0 && (
        <div className="pixel-card rounded-xl p-4 sm:p-5">
          <p className="font-mono text-[11px] font-bold uppercase tracking-[0.16em] text-[var(--text-secondary)]">
            Who&apos;s in so far
          </p>
          <div className="mt-2 divide-y divide-dashed divide-[var(--border-light)] dark:divide-[var(--border-dark)]">
            {sortedShares.map((share) => (
              <div
                key={share.id}
                className="flex items-center justify-between gap-3 py-2 text-sm"
              >
                <div className="flex min-w-0 items-center gap-2">
                  <span className="truncate font-semibold text-[var(--accent)] dark:text-white">
                    {share.person_name}
                  </span>
                  <span
                    className={`rounded px-1.5 py-0.5 font-mono text-[10px] font-bold uppercase ${
                      share.paid
                        ? "bg-emerald-100 text-emerald-800 dark:bg-emerald-900/40 dark:text-emerald-300"
                        : "bg-amber-100 text-amber-800 dark:bg-amber-900/40 dark:text-amber-300"
                    }`}
                  >
                    {share.paid ? "Paid" : "Open"}
                  </span>
                </div>
                <span className="font-mono text-sm font-semibold text-[var(--accent)] dark:text-white">
                  {formatMoney(share.total, currency)}
                </span>
              </div>
            ))}
          </div>
        </div>
      )}

      {/* Retention + 1-tap delete footer */}
      {!tabId && (
        <div className="flex flex-wrap items-center justify-between gap-2 px-1 pt-2 text-[11px] text-[var(--text-secondary)]">
          <span>Auto-deletes 60 days after last activity</span>
          {!confirmDelete ? (
            <button
              type="button"
              onClick={() => setConfirmDelete(true)}
              className="inline-flex items-center gap-1 font-medium hover:text-red-600 cursor-pointer"
            >
              <FaTrash size={10} /> Delete shared bill
            </button>
          ) : (
            <span className="inline-flex items-center gap-2">
              <button
                type="button"
                onClick={() => void handleDeleteBill()}
                className="font-bold text-red-600 hover:underline cursor-pointer"
              >
                Confirm delete
              </button>
              <button
                type="button"
                onClick={() => setConfirmDelete(false)}
                className="hover:underline cursor-pointer"
              >
                Cancel
              </button>
            </span>
          )}
        </div>
      )}
    </div>
  );
}
