"use client";

import { PixelCoin, PixelScroll } from "@/components/PixelIcons";
import type { Bill } from "@/lib/api";
import { formatOriginalMoney } from "@/lib/currency";
import CollapsibleSection from "./CollapsibleSection";

interface BillBreakdownProps {
  bill: Bill;
}

export default function BillBreakdown({ bill }: BillBreakdownProps) {
  return (
    <div className="space-y-3">
      <CollapsibleSection title="Items" icon={<PixelScroll size={16} />}>
        <div className="space-y-2 mt-3 text-sm">
          {bill.items.map((item) => (
            <div
              key={item.id}
              className="flex justify-between items-center py-0.5"
            >
              <span className="font-medium text-[var(--accent)]">
                {item.name}
              </span>
              <span className="font-semibold font-mono text-[var(--accent)]">
                {formatOriginalMoney(item.price, bill)}
              </span>
            </div>
          ))}
        </div>
      </CollapsibleSection>

      <CollapsibleSection title="Totals" icon={<PixelCoin size={16} />}>
        <div className="space-y-2 mt-3 text-sm">
          <div className="flex justify-between py-0.5">
            <span className="text-[var(--text-secondary)]">Subtotal</span>
            <span className="font-semibold font-mono text-[var(--accent)]">
              {formatOriginalMoney(bill.subtotal, bill)}
            </span>
          </div>
          {bill.tax > 0 && (
            <div className="flex justify-between py-0.5">
              <span className="text-[var(--text-secondary)]">
                {bill.tax_included ? "Tax (included)" : "Tax"}
              </span>
              <span className="font-semibold font-mono text-[var(--accent)]">
                {formatOriginalMoney(bill.tax, bill)}
              </span>
            </div>
          )}
          {(bill.service_charge ?? 0) > 0 && (
            <div className="flex justify-between py-0.5">
              <span className="text-[var(--text-secondary)]">
                Service charge
              </span>
              <span className="font-semibold font-mono text-[var(--accent)]">
                {formatOriginalMoney(bill.service_charge ?? 0, bill)}
              </span>
            </div>
          )}
          {bill.tip_amount > 0 && (
            <div className="flex justify-between py-0.5">
              <span className="text-[var(--text-secondary)]">
                {bill.tip_percentage > 0
                  ? `Tip (${Math.round(bill.tip_percentage)}%)`
                  : "Tip"}
              </span>
              <span className="font-semibold font-mono text-[var(--accent)]">
                {formatOriginalMoney(bill.tip_amount, bill)}
              </span>
            </div>
          )}
          <div className="flex justify-between border-t-2 border-dashed border-[var(--border-light)] pt-2.5">
            <span className="font-pixel text-[11px] uppercase text-[var(--accent)]">
              Total
            </span>
            <span className="font-bold font-mono text-[var(--accent)]">
              {formatOriginalMoney(bill.total, bill)}
            </span>
          </div>
        </div>
      </CollapsibleSection>
    </div>
  );
}
