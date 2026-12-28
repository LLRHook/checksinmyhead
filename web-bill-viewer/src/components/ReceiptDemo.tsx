"use client";

import { useState } from "react";
import { FaCheck } from "react-icons/fa6";
import { formatMoney } from "@/lib/currency";

type DemoItem = {
  id: number;
  name: string;
  price: number;
  paidBy?: string;
};

const DEMO_ITEMS: DemoItem[] = [
  { id: 1, name: "Bacon Cheeseburger", price: 13.25 },
  { id: 2, name: "Loaded Fries", price: 7.0 },
  { id: 3, name: "Spinach Dip", price: 12.0 },
  { id: 4, name: "Coke", price: 4.25 },
  { id: 5, name: "Fries", price: 6.0, paidBy: "Maya" },
];

const DEMO_SUBTOTAL = DEMO_ITEMS.reduce((sum, item) => sum + item.price, 0);
const DEMO_TAX = 4.25;
const DEMO_TIP = 7.65;
const DEMO_TOTAL =
  Math.round((DEMO_SUBTOTAL + DEMO_TAX + DEMO_TIP) * 100) / 100;

function roundCents(value: number): number {
  return Math.round((value + Number.EPSILON) * 100) / 100;
}

export default function ReceiptDemo() {
  const [selectedIds, setSelectedIds] = useState<number[]>([1, 4]);

  const toggleItem = (id: number) => {
    setSelectedIds((current) =>
      current.includes(id)
        ? current.filter((entry) => entry !== id)
        : [...current, id],
    );
  };

  const mySubtotal = roundCents(
    DEMO_ITEMS.filter((item) => selectedIds.includes(item.id)).reduce(
      (sum, item) => sum + item.price,
      0,
    ),
  );
  const proportion = DEMO_SUBTOTAL > 0 ? mySubtotal / DEMO_SUBTOTAL : 0;
  const myTax = roundCents(DEMO_TAX * proportion);
  const myTip = roundCents(DEMO_TIP * proportion);
  const myTotal = roundCents(mySubtotal + myTax + myTip);

  return (
    <div className="rounded-3xl border border-[var(--border-light)] bg-[var(--card-bg-light)] p-5 shadow-sm dark:border-[var(--border-dark)] dark:bg-[var(--card-bg-dark)] sm:p-6">
      <div className="flex items-center justify-between gap-2 pb-4 border-b border-[var(--border-light)] dark:border-[var(--border-dark)]">
        <div>
          <p className="text-[11px] font-semibold uppercase tracking-[0.18em] text-[var(--primary)]">
            Try it live
          </p>
          <p className="mt-0.5 text-base font-bold text-[var(--accent)] dark:text-white">
            Friday Dinner
          </p>
        </div>
        <span className="rounded-full bg-[var(--secondary)] px-3 py-1 font-mono text-xs font-semibold text-[var(--text-secondary)] dark:bg-white/10">
          {formatMoney(DEMO_TOTAL)}
        </span>
      </div>

      <div className="divide-y divide-[var(--border-light)] dark:divide-[var(--border-dark)]">
        {DEMO_ITEMS.map((item) => {
          const isPaid = Boolean(item.paidBy);
          const isSelected = selectedIds.includes(item.id);
          return (
            <button
              key={item.id}
              type="button"
              disabled={isPaid}
              onClick={() => toggleItem(item.id)}
              className={`flex w-full items-center gap-3 py-3 text-left transition-opacity ${
                isPaid ? "cursor-default opacity-55" : "cursor-pointer"
              }`}
            >
              <span
                className={`flex h-5 w-5 shrink-0 items-center justify-center rounded-md border transition-colors ${
                  isSelected
                    ? "border-[var(--primary)] bg-[var(--primary)] text-white"
                    : "border-[var(--border-light)] dark:border-[var(--border-dark)]"
                }`}
              >
                {isSelected && <FaCheck size={10} />}
              </span>
              <span
                className={`min-w-0 flex-1 text-sm text-[var(--accent)] dark:text-white ${
                  isPaid ? "line-through" : ""
                }`}
              >
                {item.name}
              </span>
              {isPaid && (
                <span className="rounded-full bg-emerald-100 px-2 py-0.5 text-[11px] font-medium text-emerald-700 dark:bg-emerald-900/40 dark:text-emerald-300">
                  {item.paidBy} · Paid
                </span>
              )}
              <span className="font-mono text-sm text-[var(--accent)] dark:text-white">
                {formatMoney(item.price)}
              </span>
            </button>
          );
        })}
      </div>

      <div className="mt-3 space-y-1.5 border-t border-[var(--border-light)] pt-3 text-xs text-[var(--text-secondary)] dark:border-[var(--border-dark)]">
        <div className="flex justify-between">
          <span>Your items</span>
          <span className="font-mono">{formatMoney(mySubtotal)}</span>
        </div>
        <div className="flex justify-between">
          <span>Tax share</span>
          <span className="font-mono">{formatMoney(myTax)}</span>
        </div>
        <div className="flex justify-between">
          <span>Tip share (18%)</span>
          <span className="font-mono">{formatMoney(myTip)}</span>
        </div>
        <div className="flex justify-between border-t border-[var(--border-light)] pt-2.5 text-base font-bold text-[var(--accent)] dark:border-[var(--border-dark)] dark:text-white">
          <span>You owe</span>
          <span className="font-mono text-[var(--primary-dark)] dark:text-[var(--primary-light)]">
            {formatMoney(myTotal)}
          </span>
        </div>
      </div>

      <p className="mt-3 text-center text-[11px] text-[var(--text-secondary)]">
        Tap items above. Tax &amp; tip stay proportional to the printed receipt.
      </p>
    </div>
  );
}
