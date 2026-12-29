"use client";

import { useEffect, useRef, useState } from "react";
import {
  FaCheck,
  FaChevronDown,
  FaCopy,
  FaPlus,
  FaReceipt,
  FaTrash,
} from "react-icons/fa6";
import AppHandoff from "@/components/AppHandoff";
import DesktopLayout from "@/components/DesktopLayout";
import PaymentDetails from "@/components/PaymentDetails";
import TabHeader from "@/components/TabHeader";
import TripAddBillModal from "@/components/TripAddBillModal";
import TripSettlements from "@/components/TripSettlements";
import {
  type Bill,
  createTabPayment,
  deleteTab,
  deleteTabPayment,
  getTab,
  type NetBalance,
  removeTabBill,
  splitTabBillUnclaimed,
  type Tab,
  toggleTabBillItemClaim,
  updateTabBill,
} from "@/lib/api";
import { formatMoney } from "@/lib/currency";
import {
  clearSavedTapperName,
  formatItemClaimSubtitle,
  formatShortNames,
  isLazyItemPaid,
  itemSlotSummary,
  readSavedTapperName,
  SPLIT_PRESETS,
  writeSavedTapperName,
} from "@/lib/lazy-bill";

interface TripPageClientProps {
  initialTab: Tab;
  tabId: string;
  token: string;
}

export default function TripPageClient({
  initialTab,
  tabId,
  token,
}: TripPageClientProps) {
  const [tab, setTab] = useState<Tab>(initialTab);
  const [name, setName] = useState("");
  const [nameInput, setNameInput] = useState("");
  const [editingName, setEditingName] = useState(false);
  const [pendingClaim, setPendingClaim] = useState<{
    billId: number;
    itemId: number;
  } | null>(null);
  const [expandedBillIds, setExpandedBillIds] = useState<number[]>(() =>
    initialTab.bills.map((b) => b.id),
  );
  const [openSplitKey, setOpenSplitKey] = useState<string | null>(null);
  const [busyKey, setBusyKey] = useState<string | null>(null);
  const [showAddModal, setShowAddModal] = useState(false);
  const [editingBillId, setEditingBillId] = useState<number | null>(null);
  const [editPaidBy, setEditPaidBy] = useState("");
  const [editCardOverride, setEditCardOverride] = useState("");
  const [confirmRemoveBillId, setConfirmRemoveBillId] = useState<number | null>(
    null,
  );
  const [confirmDeleteTrip, setConfirmDeleteTrip] = useState(false);
  const [deleted, setDeleted] = useState(false);
  const [copiedLink, setCopiedLink] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const nameInputRef = useRef<HTMLInputElement>(null);

  useEffect(() => {
    if ((editingName || pendingClaim != null) && nameInputRef.current) {
      nameInputRef.current.scrollIntoView({
        behavior: "smooth",
        block: "nearest",
      });
      nameInputRef.current.focus();
    }
  }, [editingName, pendingClaim]);

  const handleCopyTripLink = async () => {
    try {
      await navigator.clipboard.writeText(window.location.href);
      setCopiedLink(true);
      window.setTimeout(() => setCopiedLink(false), 1800);
    } catch {
      // Clipboard may be unavailable outside HTTPS.
    }
  };

  const storageKey = `billington_member_${tabId}`;
  const currency = (tab.display_currency || "USD").toUpperCase();

  useEffect(() => {
    const saved = readSavedTapperName(storageKey);
    if (saved) setName(saved);
  }, [storageKey]);

  // Keep trip live when friends claim items or add receipts.
  useEffect(() => {
    let active = true;
    const poll = async () => {
      if (document.visibilityState !== "visible") return;
      try {
        const fresh = await getTab(tabId, token);
        if (active) setTab(fresh);
      } catch {
        // Keep last rendered state on transient errors.
      }
    };
    const interval = window.setInterval(() => void poll(), 10_000);
    window.addEventListener("focus", poll);
    document.addEventListener("visibilitychange", poll);
    return () => {
      active = false;
      window.clearInterval(interval);
      window.removeEventListener("focus", poll);
      document.removeEventListener("visibilitychange", poll);
    };
  }, [tabId, token]);

  const persistName = (raw: string) => {
    const trimmed = raw.trim();
    if (!trimmed || trimmed.length > 30) {
      setError("Enter a name between 1 and 30 characters.");
      return null;
    }
    writeSavedTapperName(storageKey, trimmed);
    setName(trimmed);
    setEditingName(false);
    setError(null);
    return trimmed;
  };

  const toggleExpand = (billId: number) => {
    setExpandedBillIds((curr) =>
      curr.includes(billId)
        ? curr.filter((id) => id !== billId)
        : [...curr, billId],
    );
  };

  const runClaim = async (billId: number, itemId: number, who: string) => {
    const key = `${billId}-${itemId}`;
    setBusyKey(key);
    setError(null);
    try {
      const updated = await toggleTabBillItemClaim(
        tabId,
        billId,
        itemId,
        { person_name: who },
        token,
      );
      setTab(updated);
    } catch (caught) {
      setError(
        caught instanceof Error ? caught.message : "Could not update claim.",
      );
    } finally {
      setBusyKey(null);
    }
  };

  const handleItemTap = async (billId: number, itemId: number) => {
    if (busyKey === `${billId}-${itemId}`) return;
    if (!name) {
      setPendingClaim({ billId, itemId });
      setEditingName(true);
      return;
    }
    await runClaim(billId, itemId, name);
  };

  const handleSetSplitWays = async (
    billId: number,
    itemId: number,
    ways: number,
  ) => {
    const key = `${billId}-${itemId}`;
    setBusyKey(key);
    setError(null);
    try {
      const updated = await toggleTabBillItemClaim(
        tabId,
        billId,
        itemId,
        { person_name: name, split_ways: ways, set_split_only: true },
        token,
      );
      setTab(updated);
      setOpenSplitKey(null);
    } catch (caught) {
      setError(
        caught instanceof Error ? caught.message : "Could not update split.",
      );
    } finally {
      setBusyKey(null);
    }
  };

  const handleSaveName = async () => {
    const saved = persistName(nameInput);
    if (!saved) return;
    if (pendingClaim) {
      const target = pendingClaim;
      setPendingClaim(null);
      await runClaim(target.billId, target.itemId, saved);
    }
  };

  const handleSplitUnclaimed = async (billId: number) => {
    setBusyKey(`unclaimed-${billId}`);
    setError(null);
    try {
      const updated = await splitTabBillUnclaimed(
        tabId,
        billId,
        undefined,
        token,
      );
      setTab(updated);
    } catch (caught) {
      setError(
        caught instanceof Error
          ? caught.message
          : "Could not split unclaimed items.",
      );
    } finally {
      setBusyKey(null);
    }
  };

  const handleSaveBillEdit = async (bill: Bill) => {
    setBusyKey(`edit-${bill.id}`);
    setError(null);
    try {
      const overrideVal = Number.parseFloat(editCardOverride);
      const updated = await updateTabBill(
        tabId,
        bill.id,
        {
          paid_by_name: editPaidBy.trim() || undefined,
          card_override_total:
            Number.isFinite(overrideVal) && overrideVal > 0
              ? overrideVal
              : undefined,
        },
        token,
      );
      setTab(updated);
      setEditingBillId(null);
    } catch {
      setError("Could not update expense.");
    } finally {
      setBusyKey(null);
    }
  };

  const handleRemoveBill = async (billId: number) => {
    setBusyKey(`remove-${billId}`);
    setError(null);
    try {
      await removeTabBill(tabId, billId, token);
      const fresh = await getTab(tabId, token);
      setTab(fresh);
      setConfirmRemoveBillId(null);
    } catch {
      setError("Could not remove expense.");
    } finally {
      setBusyKey(null);
    }
  };

  const handleMarkPayment = async (balance: NetBalance) => {
    setError(null);
    try {
      const updated = await createTabPayment(
        tabId,
        { from: balance.from, to: balance.to, amount: balance.amount },
        token,
      );
      setTab(updated);
    } catch {
      setError("Could not record payment.");
    }
  };

  const handleUndoPayment = async (paymentId: number) => {
    setError(null);
    try {
      const updated = await deleteTabPayment(tabId, paymentId, token);
      setTab(updated);
    } catch {
      setError("Could not undo payment.");
    }
  };

  const handleDeleteTrip = async () => {
    try {
      await deleteTab(tabId, token);
      setDeleted(true);
    } catch {
      setError("Could not delete this trip.");
    }
  };

  if (deleted) {
    return (
      <div className="min-h-screen flex items-center justify-center px-4 bg-[var(--light-bg)] dark:bg-[var(--dark-bg)]">
        <div className="pixel-card rounded-xl p-10 text-center max-w-md">
          <p className="font-mono text-xs uppercase tracking-[0.16em] text-[var(--text-secondary)]">
            Deleted
          </p>
          <h1 className="mt-2 text-xl font-bold text-[var(--accent)] dark:text-white">
            This trip link has been removed.
          </h1>
        </div>
      </div>
    );
  }

  const knownPeople = Array.from(
    new Set(
      [
        ...(tab.person_ledgers ?? []).map((p) => p.person_name),
        ...tab.bills.map((b) => b.paid_by_name ?? ""),
      ]
        .map((p) => p.trim())
        .filter(Boolean),
    ),
  ).sort((a, b) => a.localeCompare(b, undefined, { sensitivity: "base" }));

  const paymentMethods = Array.from(
    new Map(
      tab.bills
        .flatMap((bill) => bill.payment_methods || [])
        .map((m) => [`${m.name}-${m.identifier}`, m] as const),
    ).values(),
  );

  const sidebar = (
    <>
      <TabHeader
        name={tab.name}
        description={tab.description}
        total={tab.total_amount}
        billCount={tab.bills.length}
        finalized={false}
        currency={currency}
      />

      <button
        type="button"
        onClick={() => setShowAddModal(true)}
        className="pixel-btn mb-2.5 flex w-full items-center justify-center gap-2 rounded-lg bg-[var(--primary)] px-4 py-3 text-sm font-bold text-white cursor-pointer"
      >
        <FaPlus size={12} /> Add receipt or expense
      </button>

      <button
        type="button"
        onClick={() => void handleCopyTripLink()}
        className="pixel-card mb-5 flex w-full items-center justify-center gap-2 rounded-lg px-4 py-2.5 font-mono text-xs font-bold text-[var(--accent)] hover:border-[var(--primary)] dark:text-white cursor-pointer"
      >
        {copiedLink ? (
          <FaCheck size={11} className="text-emerald-600" />
        ) : (
          <FaCopy size={11} />
        )}
        {copiedLink ? "Copied trip link" : "Copy trip link"}
      </button>

      <AppHandoff kind="tab" id={tabId} token={token} />

      {paymentMethods.length > 0 && (
        <PaymentDetails paymentMethods={paymentMethods} />
      )}
    </>
  );

  return (
    <DesktopLayout sidebar={sidebar}>
      {/* Zero-roster identity bar */}
      <div
        className={`pixel-card mb-4 rounded-xl px-4 py-3 ${
          pendingClaim != null ? "border-[var(--primary)]" : ""
        }`}
      >
        {!name || editingName ? (
          <div className="space-y-2">
            <div className="flex flex-col gap-2 sm:flex-row sm:items-center">
              <label
                htmlFor="trip-name-input"
                className="font-mono text-[11px] font-bold uppercase tracking-[0.14em] text-[var(--text-secondary)] shrink-0"
              >
                {pendingClaim ? "Who's claiming this?" : "Your name"}
              </label>
              <div className="flex flex-1 gap-2">
                <input
                  ref={nameInputRef}
                  id="trip-name-input"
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
                {name && editingName && (
                  <button
                    type="button"
                    onClick={() => {
                      clearSavedTapperName(storageKey);
                      setName("");
                      setNameInput("");
                      setEditingName(false);
                      setPendingClaim(null);
                      setError(null);
                    }}
                    className="rounded-lg border border-[var(--border-light)] px-3 py-2 text-xs font-semibold text-[var(--text-secondary)] hover:text-[var(--accent)] dark:border-[var(--border-dark)] dark:hover:text-white cursor-pointer"
                  >
                    Clear
                  </button>
                )}
              </div>
            </div>
            {knownPeople.length > 0 && (
              <div className="flex flex-wrap items-center gap-1.5">
                <span className="text-[11px] text-[var(--text-secondary)]">
                  Or tap:
                </span>
                {knownPeople.map((person) => (
                  <button
                    key={person}
                    type="button"
                    onClick={() => {
                      const saved = persistName(person);
                      if (saved && pendingClaim) {
                        const target = pendingClaim;
                        setPendingClaim(null);
                        void runClaim(target.billId, target.itemId, saved);
                      }
                    }}
                    className="rounded-md border border-[var(--border-light)] bg-[var(--secondary)] px-2.5 py-1 text-xs font-semibold text-[var(--accent)] hover:border-[var(--primary)] dark:border-[var(--border-dark)] dark:bg-white/5 dark:text-white cursor-pointer"
                  >
                    {person}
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
                — no signup needed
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
        <p className="mb-4 rounded-lg border border-red-300 bg-red-50 px-3 py-2 text-xs font-medium text-red-800 dark:border-red-900 dark:bg-red-950/40 dark:text-red-200">
          {error}
        </p>
      )}

      {/* Transparent Who Owes Whom */}
      <TripSettlements
        tab={tab}
        currency={currency}
        onMarkPaid={handleMarkPayment}
        onUndoPayment={handleUndoPayment}
      />

      {/* Claimable receipts list */}
      <div>
        <div className="mb-3 flex items-center justify-between px-1">
          <h2 className="font-mono text-[11px] font-bold uppercase tracking-[0.16em] text-[var(--text-secondary)]">
            Receipts &amp; expenses ({tab.bills.length})
          </h2>
          <button
            type="button"
            onClick={() => setShowAddModal(true)}
            className="inline-flex items-center gap-1 font-mono text-xs font-bold text-[var(--primary-dark)] hover:underline dark:text-[var(--primary-light)] cursor-pointer lg:hidden"
          >
            <FaPlus size={10} /> Add
          </button>
        </div>

        {tab.bills.length === 0 ? (
          <div className="pixel-card rounded-xl p-8 text-center">
            <FaReceipt
              className="mx-auto mb-3 text-[var(--primary)]"
              size={24}
            />
            <p className="font-bold text-[var(--accent)] dark:text-white">
              No receipts yet
            </p>
            <p className="mt-1 text-xs text-[var(--text-secondary)]">
              Add a dinner receipt, Uber, or hotel bill so friends can tap their
              share.
            </p>
            <button
              type="button"
              onClick={() => setShowAddModal(true)}
              className="pixel-btn mt-4 inline-flex items-center gap-2 rounded-lg bg-[var(--primary)] px-4 py-2.5 text-sm font-bold text-white cursor-pointer"
            >
              <FaPlus size={11} /> Add first expense
            </button>
          </div>
        ) : (
          <div className="space-y-3">
            {tab.bills.map((bill) => {
              const billCurrency = (bill.currency_code || "USD").toUpperCase();
              const isOpen = expandedBillIds.includes(bill.id);
              const billUnclaimed = bill.items.filter(
                (it) => !itemSlotSummary(it, billCurrency).isFullyClaimed,
              ).length;
              const settledTotal =
                bill.settlement_total && bill.settlement_total > 0
                  ? bill.settlement_total
                  : (bill.display_total ?? bill.total);
              const isForeign = billCurrency !== currency;
              const isEditing = editingBillId === bill.id;

              return (
                <div
                  key={bill.id}
                  className="pixel-card overflow-hidden rounded-xl"
                >
                  <button
                    type="button"
                    onClick={() => toggleExpand(bill.id)}
                    aria-expanded={isOpen}
                    className="flex w-full items-center justify-between gap-3 px-4 py-3.5 text-left cursor-pointer"
                  >
                    <div className="min-w-0">
                      <div className="flex flex-wrap items-center gap-2">
                        <h3 className="truncate font-bold text-sm text-[var(--accent)] dark:text-white">
                          {bill.name}
                        </h3>
                        {billUnclaimed > 0 ? (
                          <span className="rounded bg-amber-100 px-1.5 py-0.5 font-mono text-[10px] font-bold text-amber-800 dark:bg-amber-900/40 dark:text-amber-300">
                            {billUnclaimed} open
                          </span>
                        ) : bill.items.length > 0 ? (
                          <span className="rounded bg-emerald-100 px-1.5 py-0.5 font-mono text-[10px] font-bold text-emerald-800 dark:bg-emerald-900/40 dark:text-emerald-300">
                            Claimed
                          </span>
                        ) : null}
                      </div>
                      <p className="mt-0.5 text-xs text-[var(--text-secondary)]">
                        {bill.paid_by_name
                          ? `Paid by ${bill.paid_by_name}`
                          : "Unassigned payer"}
                        {bill.card_override_total
                          ? " · Card override"
                          : isForeign
                            ? ` · ${formatMoney(bill.total, billCurrency)}`
                            : ""}
                      </p>
                    </div>
                    <div className="flex shrink-0 items-center gap-2.5">
                      <span className="font-mono text-base font-bold text-[var(--accent)] dark:text-white">
                        {formatMoney(settledTotal, currency)}
                      </span>
                      <FaChevronDown
                        size={11}
                        className={`text-[var(--text-secondary)] transition-transform ${isOpen ? "rotate-180" : ""}`}
                      />
                    </div>
                  </button>

                  {isOpen && (
                    <div className="receipt-rule px-4 pb-3.5 pt-2">
                      {bill.items.length === 0 ? (
                        <p className="py-2 text-xs text-[var(--text-secondary)]">
                          No line items on this bill.
                        </p>
                      ) : (
                        <div className="divide-y divide-dashed divide-[var(--border-light)] dark:divide-[var(--border-dark)]">
                          {bill.items.map((item) => {
                            const assignments = item.assignments ?? [];
                            const summary = itemSlotSummary(item, billCurrency);
                            const paid = isLazyItemPaid(
                              assignments,
                              bill.person_shares,
                            );
                            const mine =
                              name.length > 0 &&
                              assignments.some(
                                (a) =>
                                  a.person_name.toLowerCase() ===
                                  name.toLowerCase(),
                              );
                            const rowKey = `${bill.id}-${item.id}`;
                            const busy = busyKey === rowKey;
                            const namesLabel = formatShortNames(assignments);
                            const splitOpen = openSplitKey === rowKey;

                            return (
                              <div key={item.id} className="py-2">
                                <div className="flex items-center gap-2.5">
                                  <button
                                    type="button"
                                    disabled={paid || busy}
                                    onClick={() =>
                                      void handleItemTap(bill.id, item.id)
                                    }
                                    className="flex min-w-0 flex-1 items-center gap-2.5 text-left cursor-pointer disabled:cursor-not-allowed disabled:opacity-55"
                                  >
                                    <span
                                      className={`flex h-5 w-5 shrink-0 items-center justify-center rounded border-[1.5px] ${
                                        mine
                                          ? "border-[#1e2d30] bg-[var(--primary)] text-white"
                                          : "border-[var(--border-light)] bg-white dark:border-[var(--border-dark)] dark:bg-[#0c0f0f]"
                                      }`}
                                    >
                                      {mine && <FaCheck size={10} />}
                                    </span>
                                    <span className="min-w-0 flex-1">
                                      <span className="block truncate text-sm text-[var(--accent)] dark:text-white">
                                        {item.name}
                                      </span>
                                      <span className="block text-[11px] text-[var(--text-secondary)]">
                                        {formatItemClaimSubtitle(
                                          summary,
                                          namesLabel,
                                          formatMoney(
                                            summary.perSlotPrice,
                                            billCurrency,
                                          ),
                                          paid,
                                          "Tap to claim",
                                        )}
                                      </span>
                                    </span>
                                  </button>

                                  {!paid && (
                                    <button
                                      type="button"
                                      onClick={() =>
                                        setOpenSplitKey(
                                          splitOpen ? null : rowKey,
                                        )
                                      }
                                      aria-label={`Set split count for ${item.name}`}
                                      className={`shrink-0 rounded border px-1.5 py-0.5 font-mono text-[11px] font-bold cursor-pointer ${
                                        summary.effectiveSlots > 1 || splitOpen
                                          ? "border-[var(--primary)] bg-[var(--primary)]/10 text-[var(--primary-dark)] dark:text-[var(--primary-light)]"
                                          : "border-[var(--border-light)] text-[var(--text-secondary)] dark:border-[var(--border-dark)]"
                                      }`}
                                    >
                                      ÷{summary.effectiveSlots}
                                    </button>
                                  )}

                                  <span className="shrink-0 font-mono text-sm font-medium text-[var(--accent)] dark:text-white">
                                    {formatMoney(item.price, billCurrency)}
                                  </span>
                                </div>

                                {splitOpen && (
                                  <div className="mt-1.5 ml-7 flex flex-wrap items-center gap-1">
                                    {SPLIT_PRESETS.map((ways) => (
                                      <button
                                        key={ways}
                                        type="button"
                                        disabled={busy}
                                        onClick={() =>
                                          void handleSetSplitWays(
                                            bill.id,
                                            item.id,
                                            ways,
                                          )
                                        }
                                        className={`rounded border px-2 py-0.5 font-mono text-[11px] font-bold cursor-pointer ${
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
                      )}

                      {/* Unclaimed helper + bill metadata actions */}
                      <div className="mt-2.5 flex flex-wrap items-center gap-2 border-t border-dashed border-[var(--border-light)] pt-2.5 text-[11px] dark:border-[var(--border-dark)]">
                        {billUnclaimed > 0 && knownPeople.length > 0 && (
                          <button
                            type="button"
                            disabled={busyKey === `unclaimed-${bill.id}`}
                            onClick={() => void handleSplitUnclaimed(bill.id)}
                            className="rounded border border-amber-500/40 bg-amber-50 px-2 py-1 font-mono font-bold text-amber-900 hover:bg-amber-100 dark:bg-amber-950/40 dark:text-amber-200 cursor-pointer"
                          >
                            {busyKey === `unclaimed-${bill.id}`
                              ? "Splitting…"
                              : "Split unclaimed evenly"}
                          </button>
                        )}

                        <button
                          type="button"
                          onClick={() => {
                            if (isEditing) {
                              setEditingBillId(null);
                            } else {
                              setEditingBillId(bill.id);
                              setEditPaidBy(bill.paid_by_name ?? "");
                              setEditCardOverride(
                                bill.card_override_total
                                  ? String(bill.card_override_total)
                                  : "",
                              );
                            }
                          }}
                          className="font-semibold text-[var(--text-secondary)] hover:text-[var(--accent)] dark:hover:text-white cursor-pointer"
                        >
                          {isEditing ? "Cancel edit" : "Edit payer / FX"}
                        </button>

                        {confirmRemoveBillId === bill.id ? (
                          <span className="ml-auto inline-flex items-center gap-2">
                            <button
                              type="button"
                              onClick={() => void handleRemoveBill(bill.id)}
                              className="font-bold text-red-600 hover:underline cursor-pointer"
                            >
                              Confirm remove
                            </button>
                            <button
                              type="button"
                              onClick={() => setConfirmRemoveBillId(null)}
                              className="text-[var(--text-secondary)] hover:underline cursor-pointer"
                            >
                              Cancel
                            </button>
                          </span>
                        ) : (
                          <button
                            type="button"
                            onClick={() => setConfirmRemoveBillId(bill.id)}
                            className="ml-auto inline-flex items-center gap-1 text-[var(--text-secondary)] hover:text-red-600 cursor-pointer"
                          >
                            <FaTrash size={9} /> Remove
                          </button>
                        )}
                      </div>

                      {isEditing && (
                        <div className="mt-2.5 grid grid-cols-1 gap-2 rounded-lg bg-[var(--secondary)] p-2.5 sm:grid-cols-3 dark:bg-white/5">
                          <input
                            value={editPaidBy}
                            onChange={(e) => setEditPaidBy(e.target.value)}
                            placeholder="Paid by"
                            className="rounded border border-[var(--border-light)] bg-white px-2.5 py-1.5 text-xs dark:border-[var(--border-dark)] dark:bg-[#0c0f0f] dark:text-white"
                          />
                          <input
                            type="number"
                            step="0.01"
                            inputMode="decimal"
                            value={editCardOverride}
                            onChange={(e) =>
                              setEditCardOverride(e.target.value)
                            }
                            placeholder={`Exact ${currency} charged`}
                            className="rounded border border-[var(--border-light)] bg-white px-2.5 py-1.5 font-mono text-xs dark:border-[var(--border-dark)] dark:bg-[#0c0f0f] dark:text-white"
                          />
                          <button
                            type="button"
                            onClick={() => void handleSaveBillEdit(bill)}
                            className="pixel-btn rounded bg-[var(--primary)] px-3 py-1.5 font-mono text-xs font-bold text-white cursor-pointer"
                          >
                            Save
                          </button>
                        </div>
                      )}
                    </div>
                  )}
                </div>
              );
            })}
          </div>
        )}
      </div>

      {/* Retention + 1-tap delete footer */}
      <div className="mt-6 flex flex-wrap items-center justify-between gap-2 px-1 text-[11px] text-[var(--text-secondary)]">
        <span>Auto-deletes 60 days after last activity</span>
        {!confirmDeleteTrip ? (
          <button
            type="button"
            onClick={() => setConfirmDeleteTrip(true)}
            className="inline-flex items-center gap-1 font-medium hover:text-red-600 cursor-pointer"
          >
            <FaTrash size={10} /> Delete trip link
          </button>
        ) : (
          <span className="inline-flex items-center gap-2">
            <button
              type="button"
              onClick={() => void handleDeleteTrip()}
              className="font-bold text-red-600 hover:underline cursor-pointer"
            >
              Confirm delete
            </button>
            <button
              type="button"
              onClick={() => setConfirmDeleteTrip(false)}
              className="hover:underline cursor-pointer"
            >
              Cancel
            </button>
          </span>
        )}
      </div>

      {showAddModal && (
        <TripAddBillModal
          tabId={tabId}
          token={token}
          tripCurrency={currency}
          defaultPayerName={name}
          knownPeople={knownPeople}
          onClose={() => setShowAddModal(false)}
          onCreated={(updatedTab) => {
            setTab(updatedTab);
            setExpandedBillIds(updatedTab.bills.map((b) => b.id));
            setShowAddModal(false);
          }}
        />
      )}
    </DesktopLayout>
  );
}
