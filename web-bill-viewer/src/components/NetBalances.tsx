"use client";

import { FaArrowRight } from "react-icons/fa6";
import type { NetBalance } from "@/lib/api";
import { formatMoney } from "@/lib/currency";
import { firstInitial } from "@/lib/venmo";

interface NetBalancesProps {
  balances: NetBalance[];
  currency?: string;
  displayRate?: number;
}

export default function NetBalances({
  balances,
  currency = "USD",
  displayRate = 1,
}: NetBalancesProps) {
  if (balances.length === 0) return null;

  return (
    <div className="mb-6">
      <div className="mb-3 px-1">
        <h2 className="text-xs font-semibold uppercase tracking-wide text-[var(--text-secondary)]">
          Who owes whom
        </h2>
      </div>
      <div className="space-y-3">
        {balances.map((balance) => (
          <div
            key={`${balance.from}-${balance.to}`}
            className="bg-[var(--card-bg-light)] dark:bg-[var(--card-bg-dark)] rounded-2xl px-5 py-4 shadow-sm dark:shadow-none dark:border dark:border-[var(--border-dark)] flex items-center justify-between gap-3"
          >
            <div className="flex items-center gap-2.5 min-w-0">
              <div className="w-9 h-9 shrink-0 rounded-full bg-red-100 dark:bg-red-900/30 flex items-center justify-center font-semibold text-sm text-red-600 dark:text-red-400">
                {firstInitial(balance.from)}
              </div>
              <span className="font-medium text-[var(--accent)] dark:text-white truncate">
                {balance.from}
              </span>
              <FaArrowRight className="shrink-0 text-[var(--text-secondary)] text-xs" />
              <div className="w-9 h-9 shrink-0 rounded-full bg-emerald-100 dark:bg-emerald-900/30 flex items-center justify-center font-semibold text-sm text-emerald-600 dark:text-emerald-400">
                {firstInitial(balance.to)}
              </div>
              <span className="font-medium text-[var(--accent)] dark:text-white truncate">
                {balance.to}
              </span>
            </div>
            <div className="text-lg sm:text-xl font-bold font-mono text-[var(--accent)] dark:text-white shrink-0">
              {formatMoney(balance.amount * displayRate, currency)}
            </div>
          </div>
        ))}
      </div>
    </div>
  );
}
