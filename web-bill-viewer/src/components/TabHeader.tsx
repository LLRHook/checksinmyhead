"use client";

import BrandLogo from "@/components/BrandLogo";
import { PixelCoin, PixelKnight, PixelScroll } from "@/components/PixelIcons";
import { formatMoney } from "@/lib/currency";

interface TabHeaderProps {
  name: string;
  description: string;
  total: number;
  billCount: number;
  currency?: string;
}

export default function TabHeader({
  name,
  description,
  total,
  billCount,
  currency = "USD",
}: TabHeaderProps) {
  return (
    <div className="receipt-scroll mb-4">
      <div className="receipt-teeth-top" aria-hidden="true" />
      <div className="receipt-scroll-body px-5 py-5 text-center lg:text-left text-[var(--accent)]">
        <div className="mb-4 flex items-center justify-between gap-2 border-b-2 border-dashed border-[var(--border-light)] pb-3">
          <BrandLogo size="sm" />
          <PixelKnight size={22} className="shrink-0" />
        </div>
        <span className="pixel-stamp stamp-gold">Group Trip</span>
        <h1 className="mt-2.5 text-2xl font-bold text-[var(--accent)] leading-tight">
          {name}
        </h1>
        {description && (
          <p className="mt-1 text-sm text-[var(--text-secondary)]">
            {description}
          </p>
        )}
        <div className="pixel-inset mt-4 flex items-center justify-between gap-2 px-3.5 py-2.5">
          <span className="inline-flex items-center gap-1.5 font-pixel text-[10px] uppercase text-[var(--text-secondary)]">
            <PixelCoin size={14} />
            Total
          </span>
          <span className="text-xl font-bold font-mono text-[var(--accent)]">
            {formatMoney(total, currency)}
          </span>
        </div>
        <div className="mt-3 flex items-center justify-center lg:justify-start gap-2">
          <span className="inline-flex items-center gap-1.5 rounded-[2px] border-[1.5px] border-[var(--ink-border)] bg-[var(--secondary)] px-2 py-1 font-pixel text-[9px] uppercase text-[var(--text-secondary)]">
            <PixelScroll size={12} />
            {billCount} {billCount === 1 ? "receipt" : "receipts"}
          </span>
        </div>
      </div>
      <div className="receipt-teeth-bottom" aria-hidden="true" />
    </div>
  );
}
