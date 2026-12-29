"use client";

import { useEffect, useState } from "react";
import {
  FaArrowRight,
  FaCheck,
  FaCopy,
  FaRotateLeft,
  FaTriangleExclamation,
} from "react-icons/fa6";
import type { NetBalance, Tab } from "@/lib/api";
import { formatMoney } from "@/lib/currency";
import { buildVenmoPayUrl, buildVenmoWebPayUrl } from "@/lib/venmo";

interface TripSettlementsProps {
  tab: Tab;
  currency: string;
  onMarkPaid: (balance: NetBalance) => Promise<void>;
  onUndoPayment: (paymentId: number) => Promise<void>;
}

export default function TripSettlements({
  tab,
  currency,
  onMarkPaid,
  onUndoPayment,
}: TripSettlementsProps) {
  const [mode, setMode] = useState<"simplified" | "direct">("simplified");
  const [busyKey, setBusyKey] = useState<string | null>(null);
  const [copiedKey, setCopiedKey] = useState<string | null>(null);
  const [isMobileDevice, setIsMobileDevice] = useState(false);

  useEffect(() => {
    setIsMobileDevice(/iPhone|iPad|iPod|Android/i.test(navigator.userAgent));
  }, []);

  const simplified = tab.net_balances ?? [];
  const direct = tab.direct_balances ?? simplified;
  const activeBalances = mode === "simplified" ? simplified : direct;
  const ledgers = tab.person_ledgers ?? [];
  const payments = tab.payments ?? [];
  const unclaimedCount = tab.unclaimed_item_count ?? 0;
  const unclaimedTotal = tab.unclaimed_total ?? 0;

  const copyHandle = async (key: string, value: string) => {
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

  const handleMarkPaid = async (balance: NetBalance) => {
    const key = `${balance.from}-${balance.to}-${balance.amount}`;
    setBusyKey(key);
    try {
      await onMarkPaid(balance);
    } finally {
      setBusyKey(null);
    }
  };

  const handleUndo = async (paymentId: number) => {
    setBusyKey(`undo-${paymentId}`);
    try {
      await onUndoPayment(paymentId);
    } finally {
      setBusyKey(null);
    }
  };

  if (
    ledgers.length === 0 &&
    activeBalances.length === 0 &&
    unclaimedCount === 0 &&
    payments.length === 0
  ) {
    return null;
  }

  return (
    <div className="space-y-4 mb-5">
      {unclaimedCount > 0 && (
        <div className="flex items-start gap-2.5 rounded-xl border-[1.5px] border-amber-400 bg-amber-50 px-4 py-3 text-xs text-amber-950 dark:border-amber-700 dark:bg-amber-950/35 dark:text-amber-100">
          <FaTriangleExclamation
            className="mt-0.5 shrink-0 text-amber-600 dark:text-amber-400"
            size={14}
          />
          <p>
            <span className="font-mono font-bold">
              {unclaimedCount} unclaimed item{unclaimedCount === 1 ? "" : "s"}
            </span>
            {unclaimedTotal > 0 && (
              <>
                {" "}
                (
                <span className="font-mono font-semibold">
                  {formatMoney(unclaimedTotal, currency)}
                </span>
                )
              </>
            )}{" "}
            (excluded from totals until claimed or split evenly)
          </p>
        </div>
      )}

      {/* Who Owes Whom card */}
      <div className="receipt-scroll">
        <div className="receipt-teeth-top" aria-hidden="true" />
        <div className="receipt-scroll-body px-4 py-4 sm:px-5 sm:py-5 text-[var(--accent)]">
          <div className="flex flex-wrap items-center justify-between gap-2 pb-3 border-b-2 border-dashed border-[var(--border-light)]">
            <h2 className="font-pixel text-[11px] font-bold uppercase text-[var(--accent)]">
              Who owes whom
            </h2>
            {direct.length > 0 && (
              <div className="inline-flex rounded-[3px] border-[1.5px] border-[var(--ink-border)] bg-[var(--secondary)] p-0.5">
                <button
                  type="button"
                  onClick={() => setMode("simplified")}
                  className={`rounded-[2px] px-2.5 py-1 font-pixel text-[9px] font-bold uppercase cursor-pointer ${
                    mode === "simplified"
                      ? "bg-[var(--primary)] text-white"
                      : "text-[var(--text-secondary)]"
                  }`}
                >
                  Fewer payments
                </button>
                <button
                  type="button"
                  onClick={() => setMode("direct")}
                  className={`rounded-[2px] px-2.5 py-1 font-pixel text-[9px] font-bold uppercase cursor-pointer ${
                    mode === "direct"
                      ? "bg-[var(--primary)] text-white"
                      : "text-[var(--text-secondary)]"
                  }`}
                >
                  By receipt
                </button>
              </div>
            )}
          </div>
          <div className="pt-3">
            {/* Net balance strip proving everyone's total is identical in both modes */}
            {ledgers.length > 0 && (
              <div className="mb-3 flex flex-wrap gap-2">
                {ledgers.map((entry) => (
                  <div
                    key={entry.person_name}
                    className="rounded-lg border border-[var(--border-light)] bg-[var(--secondary)] px-2.5 py-1.5 text-xs dark:border-[var(--border-dark)] dark:bg-white/5"
                  >
                    <span className="font-semibold text-[var(--accent)] dark:text-white">
                      {entry.person_name}
                    </span>
                    <span className="ml-1.5 font-mono text-[11px] text-[var(--text-secondary)]">
                      paid {formatMoney(entry.paid, currency)} · had{" "}
                      {formatMoney(entry.ate, currency)}
                    </span>
                    <span
                      className={`ml-1.5 font-mono text-[11px] font-bold ${
                        entry.net > 0.004
                          ? "text-emerald-700 dark:text-emerald-400"
                          : entry.net < -0.004
                            ? "text-red-700 dark:text-red-400"
                            : "text-[var(--text-secondary)]"
                      }`}
                    >
                      {entry.net > 0 ? "+" : ""}
                      {formatMoney(entry.net, currency)}
                    </span>
                  </div>
                ))}
              </div>
            )}

            <div className="receipt-rule pt-3">
              {activeBalances.length === 0 ? (
                <div className="flex items-center gap-2 py-2 text-sm text-emerald-700 dark:text-emerald-400">
                  <FaCheck size={13} />
                  <span className="font-semibold">All settled up!</span>
                </div>
              ) : (
                <div className="space-y-3">
                  {activeBalances.map((balance) => {
                    const key = `${balance.from}-${balance.to}-${balance.amount}`;
                    const methods = balance.payment_methods ?? [];
                    const venmo = methods.find((m) =>
                      m.name.toLowerCase().includes("venmo"),
                    );
                    const otherMethods = methods.filter(
                      (m) => !m.name.toLowerCase().includes("venmo"),
                    );

                    return (
                      <div
                        key={key}
                        className="rounded-lg border border-[var(--border-light)] bg-white p-3 dark:border-[var(--border-dark)] dark:bg-[#0c0f0f]"
                      >
                        <div className="flex items-center justify-between gap-3">
                          <div className="flex min-w-0 items-center gap-2 text-sm">
                            <span className="truncate font-bold text-[var(--accent)] dark:text-white">
                              {balance.from}
                            </span>
                            <FaArrowRight
                              className="shrink-0 text-[var(--text-secondary)]"
                              size={11}
                            />
                            <span className="truncate font-bold text-[var(--accent)] dark:text-white">
                              {balance.to}
                            </span>
                          </div>
                          <span className="shrink-0 font-mono text-lg font-bold text-[var(--accent)] dark:text-white">
                            {formatMoney(balance.amount, currency)}
                          </span>
                        </div>

                        {mode === "simplified" &&
                          balance.replaces &&
                          balance.replaces.length > 0 && (
                            <p className="mt-1 font-mono text-[11px] text-[var(--text-secondary)]">
                              Combines: {balance.replaces.join(" · ")}
                            </p>
                          )}

                        <div className="mt-2.5 flex flex-wrap items-center gap-2">
                          {venmo && currency.toUpperCase() === "USD" && (
                            <a
                              href={
                                isMobileDevice
                                  ? buildVenmoPayUrl(
                                      venmo.identifier,
                                      balance.amount.toFixed(2),
                                      tab.name,
                                    )
                                  : buildVenmoWebPayUrl(
                                      venmo.identifier,
                                      balance.amount.toFixed(2),
                                      tab.name,
                                    )
                              }
                              target={isMobileDevice ? undefined : "_blank"}
                              rel={
                                isMobileDevice
                                  ? undefined
                                  : "noopener noreferrer"
                              }
                              className="pixel-btn rounded-md bg-[var(--primary)] px-3 py-1.5 text-xs font-bold text-white no-underline"
                            >
                              Pay @{venmo.identifier.replace(/^@/, "")} on Venmo
                            </a>
                          )}
                          {venmo && currency.toUpperCase() !== "USD" && (
                            <button
                              type="button"
                              onClick={() =>
                                void copyHandle(
                                  `${key}-venmo`,
                                  venmo.identifier,
                                )
                              }
                              className="inline-flex items-center gap-1.5 rounded-md border border-[var(--border-light)] bg-[var(--secondary)] px-2.5 py-1.5 font-mono text-[11px] font-semibold text-[var(--accent)] dark:border-[var(--border-dark)] dark:bg-white/5 dark:text-white cursor-pointer"
                            >
                              <FaCopy size={10} />
                              {copiedKey === `${key}-venmo`
                                ? "Copied"
                                : `Venmo: ${venmo.identifier}`}
                            </button>
                          )}
                          {otherMethods.map((m) => {
                            const cKey = `${key}-${m.name}-${m.identifier}`;
                            return (
                              <button
                                key={cKey}
                                type="button"
                                onClick={() =>
                                  void copyHandle(cKey, m.identifier)
                                }
                                className="inline-flex items-center gap-1.5 rounded-md border border-[var(--border-light)] bg-[var(--secondary)] px-2.5 py-1.5 font-mono text-[11px] font-semibold text-[var(--accent)] dark:border-[var(--border-dark)] dark:bg-white/5 dark:text-white cursor-pointer"
                              >
                                <FaCopy size={10} />
                                {copiedKey === cKey
                                  ? "Copied"
                                  : `${m.name}: ${m.identifier}`}
                              </button>
                            );
                          })}
                          <button
                            type="button"
                            disabled={busyKey === key}
                            onClick={() => void handleMarkPaid(balance)}
                            className="ml-auto rounded-md border border-emerald-600/40 bg-emerald-50 px-3 py-1.5 font-mono text-[11px] font-bold text-emerald-800 hover:bg-emerald-100 disabled:opacity-60 dark:bg-emerald-950/40 dark:text-emerald-300 cursor-pointer"
                          >
                            {busyKey === key ? "Saving…" : "Mark paid"}
                          </button>
                        </div>
                      </div>
                    );
                  })}
                </div>
              )}
            </div>

            {/* Recorded settlement history */}
            {payments.length > 0 && (
              <div className="receipt-rule mt-4 pt-3">
                <p className="font-mono text-[10px] font-bold uppercase tracking-[0.16em] text-[var(--text-secondary)]">
                  Recorded payments
                </p>
                <div className="mt-2 space-y-1.5">
                  {payments.map((p) => (
                    <div
                      key={p.id}
                      className="flex items-center justify-between gap-2 text-xs text-[var(--text-secondary)]"
                    >
                      <span>
                        <strong className="text-[var(--accent)] dark:text-white">
                          {p.from}
                        </strong>{" "}
                        paid{" "}
                        <strong className="text-[var(--accent)] dark:text-white">
                          {p.to}
                        </strong>{" "}
                        <span className="font-mono">
                          {formatMoney(p.amount, currency)}
                        </span>
                      </span>
                      <button
                        type="button"
                        disabled={busyKey === `undo-${p.id}`}
                        onClick={() => void handleUndo(p.id)}
                        className="inline-flex items-center gap-1 font-mono text-[11px] hover:text-[var(--accent)] dark:hover:text-white cursor-pointer"
                      >
                        <FaRotateLeft size={9} /> Undo
                      </button>
                    </div>
                  ))}
                </div>
              </div>
            )}
          </div>
        </div>
        <div className="receipt-teeth-bottom" aria-hidden="true" />
      </div>
    </div>
  );
}
