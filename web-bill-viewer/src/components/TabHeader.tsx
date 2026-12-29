"use client";

import { FaCircleCheck, FaReceipt } from "react-icons/fa6";
import BrandLogo from "@/components/BrandLogo";
import { formatMoney } from "@/lib/currency";

interface TabHeaderProps {
  name: string;
  description: string;
  total: number;
  billCount: number;
  finalized?: boolean;
  currency?: string;
}

export default function TabHeader({
  name,
  description,
  total,
  billCount,
  finalized,
  currency = "USD",
}: TabHeaderProps) {
  return (
    <div className="text-center lg:text-left mb-8">
      <div className="mb-4 flex justify-center lg:justify-start">
        <BrandLogo size="md" />
      </div>
      <h1 className="text-2xl font-bold text-[var(--accent)] dark:text-white mb-1">
        {name}
      </h1>
      {description && (
        <p className="text-sm text-[var(--text-secondary)] mb-3">
          {description}
        </p>
      )}
      <div className="pixel-card inline-flex items-center gap-2.5 rounded-lg px-4 py-2">
        <span className="font-mono text-xs uppercase tracking-wider text-[var(--text-secondary)]">
          Total
        </span>
        <span className="text-xl font-bold font-mono text-[var(--accent)] dark:text-white">
          {formatMoney(total, currency)}
        </span>
      </div>
      <div className="mt-2.5 flex items-center justify-center lg:justify-start gap-2">
        <span className="inline-flex items-center gap-1.5 rounded border border-[var(--border-light)] bg-[var(--card-bg-light)] px-2.5 py-1 font-mono text-[11px] font-bold text-[var(--text-secondary)] dark:border-[var(--border-dark)] dark:bg-[var(--card-bg-dark)]">
          <FaReceipt className="text-[var(--primary)]" size={10} />
          {billCount} bill{billCount === 1 ? "" : "s"}
        </span>
        {finalized && (
          <span className="inline-flex items-center gap-1.5 rounded border border-emerald-500/40 bg-emerald-50 px-2.5 py-1 font-mono text-[11px] font-bold text-emerald-700 dark:bg-emerald-900/30 dark:text-emerald-400">
            <FaCircleCheck size={10} />
            Finalized
          </span>
        )}
      </div>
    </div>
  );
}
