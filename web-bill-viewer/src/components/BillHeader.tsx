"use client";

import BrandLogo from "@/components/BrandLogo";
import { PixelCoin } from "@/components/PixelIcons";
import { formatMoney } from "@/lib/currency";

interface BillHeaderProps {
  name: string;
  total: number;
  currency?: string;
  totalLabel?: string;
  paidByName?: string;
}

export default function BillHeader({
  name,
  total,
  currency = "USD",
  totalLabel = "Total",
  paidByName,
}: BillHeaderProps) {
  return (
    <div className="text-center pb-5 border-b-2 border-dashed border-[var(--border-light)]">
      <div className="mb-3 flex justify-center">
        <BrandLogo size="sm" />
      </div>
      <h1 className="text-2xl font-bold text-[var(--accent)] leading-tight">
        {name}
      </h1>
      {paidByName && (
        <p className="mt-1 text-xs font-medium text-[var(--text-secondary)]">
          Paid by {paidByName}
        </p>
      )}
      <div className="pixel-inset mt-3 inline-flex items-center gap-2.5 px-4 py-2">
        <PixelCoin size={16} />
        <span className="font-pixel text-[10px] uppercase text-[var(--text-secondary)]">
          {totalLabel}
        </span>
        <span className="text-xl font-bold font-mono text-[var(--accent)]">
          {formatMoney(total, currency)}
        </span>
      </div>
    </div>
  );
}
