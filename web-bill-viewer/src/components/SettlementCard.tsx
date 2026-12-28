"use client";

import { useState } from "react";
import { FaCheck } from "react-icons/fa6";
import { SiVenmo } from "react-icons/si";
import { type TabSettlement, updateSettlementPaid } from "@/lib/api";
import { formatMoney } from "@/lib/currency";
import { firstInitial, resolveVenmoUrl } from "@/lib/venmo";

interface SettlementCardProps {
  settlements: TabSettlement[];
  venmoId?: string | null;
  tabId: string;
  token: string;
  currency?: string;
  displayRate?: number;
  readOnly?: boolean;
}

export default function SettlementCard({
  settlements: initialSettlements,
  venmoId,
  tabId,
  token,
  currency = "USD",
  displayRate = 1,
  readOnly = false,
}: SettlementCardProps) {
  const [settlements, setSettlements] = useState(initialSettlements);
  const [togglingId, setTogglingId] = useState<number | null>(null);

  const paidCount = settlements.filter((s) => s.paid).length;

  const togglePaid = async (settlement: TabSettlement) => {
    if (togglingId !== null) return;
    const newPaid = !settlement.paid;
    setTogglingId(settlement.id);

    // Optimistic update
    setSettlements((prev) =>
      prev.map((s) => (s.id === settlement.id ? { ...s, paid: newPaid } : s)),
    );

    try {
      await updateSettlementPaid(tabId, settlement.id, newPaid, token);
    } catch {
      // Revert on error
      setSettlements((prev) =>
        prev.map((s) =>
          s.id === settlement.id ? { ...s, paid: !newPaid } : s,
        ),
      );
    } finally {
      setTogglingId(null);
    }
  };

  return (
    <div className="mb-6">
      <div className="mb-3 px-1">
        <div className="flex items-center justify-between">
          <h2 className="text-xs font-semibold uppercase tracking-wide text-[var(--text-secondary)]">
            Settlements
          </h2>
          <span className="text-xs font-medium text-emerald-600 dark:text-emerald-400 bg-emerald-50 dark:bg-emerald-900/30 px-2 py-0.5 rounded-full">
            {paidCount}/{settlements.length} paid
          </span>
        </div>
        <p className="text-xs text-[var(--text-secondary)] opacity-60 mt-0.5">
          {readOnly
            ? "Open Billington to update payment status"
            : "Tap an avatar to mark as paid"}
        </p>
      </div>
      <div className="space-y-3">
        {settlements.map((settlement) => (
          <div
            key={settlement.id}
            className={`bg-[var(--card-bg-light)] dark:bg-[var(--card-bg-dark)] rounded-2xl px-5 py-4 shadow-sm dark:shadow-none flex items-center justify-between transition-opacity ${
              settlement.paid
                ? "dark:border dark:border-emerald-800/50 opacity-75"
                : "dark:border dark:border-[var(--border-dark)]"
            }`}
          >
            <div className="flex items-center gap-4">
              {readOnly ? (
                <div
                  className={`w-11 h-11 rounded-full flex items-center justify-center font-semibold text-base ${
                    settlement.paid
                      ? "bg-emerald-100 dark:bg-emerald-900/40 text-emerald-600 dark:text-emerald-400"
                      : "bg-[var(--secondary)] dark:bg-white/10 text-[var(--text-secondary)]"
                  }`}
                  title={`${settlement.person_name} is ${settlement.paid ? "paid" : "unpaid"}`}
                >
                  {settlement.paid ? (
                    <FaCheck size={16} />
                  ) : (
                    firstInitial(settlement.person_name)
                  )}
                </div>
              ) : (
                <button
                  type="button"
                  onClick={() => togglePaid(settlement)}
                  disabled={togglingId !== null}
                  className={`w-11 h-11 rounded-full flex items-center justify-center font-semibold text-base transition-colors cursor-pointer border-none ${
                    settlement.paid
                      ? "bg-emerald-100 dark:bg-emerald-900/40 text-emerald-600 dark:text-emerald-400"
                      : "bg-[var(--secondary)] dark:bg-white/10 text-[var(--text-secondary)] hover:bg-emerald-50 dark:hover:bg-emerald-900/20 hover:text-emerald-500"
                  } ${togglingId !== null ? "opacity-50" : ""}`}
                  aria-label={`Mark ${settlement.person_name} as ${settlement.paid ? "unpaid" : "paid"}`}
                >
                  {settlement.paid ? (
                    <FaCheck size={16} />
                  ) : (
                    firstInitial(settlement.person_name)
                  )}
                </button>
              )}
              <div>
                <h3
                  className={`font-semibold text-base ${
                    settlement.paid
                      ? "text-[var(--text-secondary)] line-through"
                      : "text-[var(--accent)] dark:text-white"
                  }`}
                >
                  {settlement.person_name}
                </h3>
              </div>
            </div>
            <div className="flex items-center gap-3">
              <div
                className={`text-xl font-bold font-mono ${
                  settlement.paid
                    ? "text-emerald-600 dark:text-emerald-400"
                    : "text-[var(--accent)] dark:text-white"
                }`}
              >
                {formatMoney(settlement.amount * displayRate, currency)}
              </div>
              {!settlement.paid && venmoId && (
                <a
                  href={resolveVenmoUrl(
                    venmoId,
                    settlement.amount.toFixed(2),
                    `Tab settlement - ${settlement.person_name}`,
                  )}
                  target="_blank"
                  rel="noopener noreferrer"
                  aria-label={`Pay ${settlement.person_name} on Venmo`}
                  className="h-9 px-3 bg-gradient-to-br from-[var(--primary)] to-[var(--primary-dark)] text-white font-semibold text-xs rounded-xl flex items-center justify-center gap-1.5 hover:opacity-90 transition-opacity no-underline"
                >
                  <SiVenmo size={16} />
                  Pay
                </a>
              )}
            </div>
          </div>
        ))}
      </div>
    </div>
  );
}
