"use client";

import BrandLogo from "@/components/BrandLogo";
import { formatMoney } from "@/lib/currency";

interface BillHeaderProps {
  name: string;
  total: number;
  currency?: string;
  totalLabel?: string;
}

export default function BillHeader({
  name,
  total,
  currency = "USD",
  totalLabel = "Total",
}: BillHeaderProps) {
  return (
    <div className="text-center lg:text-left mb-8">
      <div className="mb-4 flex justify-center lg:justify-start">
        <BrandLogo size="md" />
      </div>
      <h1 className="text-2xl font-bold text-[var(--accent)] dark:text-white mb-3 leading-tight">
        {name}
      </h1>
      <div className="pixel-card inline-flex items-center gap-2.5 rounded-lg px-4 py-2">
        <span className="font-mono text-xs uppercase tracking-wider text-[var(--text-secondary)]">
          {totalLabel}
        </span>
        <span className="text-lg font-bold font-mono text-[var(--accent)] dark:text-white">
          {formatMoney(total, currency)}
        </span>
      </div>
    </div>
  );
}
