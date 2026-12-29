"use client";

import { useState } from "react";
import { FaArrowRight, FaCheck } from "react-icons/fa6";
import BillyMark from "@/components/BillyMark";
import { formatMoney } from "@/lib/currency";

type DemoItem = {
  id: number;
  name: string;
  price: number;
  defaultWays: number;
  canSplit: boolean;
  paidBy?: string;
};

const DEMO_ITEMS: DemoItem[] = [
  {
    id: 1,
    name: "Bacon Cheeseburger",
    price: 13.25,
    defaultWays: 1,
    canSplit: false,
  },
  { id: 2, name: "Loaded Fries", price: 9.0, defaultWays: 3, canSplit: true },
  { id: 3, name: "Uber XL Home", price: 45.0, defaultWays: 3, canSplit: true },
  { id: 4, name: "Coke", price: 4.25, defaultWays: 1, canSplit: false },
  {
    id: 5,
    name: "Spinach Dip",
    price: 12.0,
    defaultWays: 2,
    canSplit: true,
    paidBy: "Maya",
  },
];

const DEMO_SUBTOTAL = DEMO_ITEMS.reduce((sum, item) => sum + item.price, 0);
const DEMO_TAX = 5.85;
const DEMO_TIP = 15.03;
const DEMO_TOTAL =
  Math.round((DEMO_SUBTOTAL + DEMO_TAX + DEMO_TIP) * 100) / 100;

function roundCents(value: number): number {
  return Math.round((value + Number.EPSILON) * 100) / 100;
}

export default function ReceiptDemo() {
  const [tab, setTab] = useState<"dinner" | "trip">("dinner");
  const [selectedIds, setSelectedIds] = useState<number[]>([1, 2, 3, 4]);
  const [waysByItem, setWaysByItem] = useState<Record<number, number>>({
    2: 3,
    3: 3,
    5: 2,
  });
  const [tripMode, setTripMode] = useState<"simplified" | "direct">(
    "simplified",
  );

  const toggleItem = (id: number) => {
    setSelectedIds((current) =>
      current.includes(id)
        ? current.filter((entry) => entry !== id)
        : [...current, id],
    );
  };

  const cycleWays = (id: number) => {
    setWaysByItem((curr) => {
      const current = curr[id] ?? 1;
      const next = current >= 3 ? 1 : current + 1;
      return { ...curr, [id]: next };
    });
  };

  const mySubtotal = roundCents(
    DEMO_ITEMS.filter((item) => selectedIds.includes(item.id)).reduce(
      (sum, item) => sum + item.price / (waysByItem[item.id] ?? 1),
      0,
    ),
  );
  const proportion = DEMO_SUBTOTAL > 0 ? mySubtotal / DEMO_SUBTOTAL : 0;
  const myTax = roundCents(DEMO_TAX * proportion);
  const myTip = roundCents(DEMO_TIP * proportion);
  const myTotal = roundCents(mySubtotal + myTax + myTip);

  return (
    <div className="mx-auto w-full max-w-md">
      <div className="receipt-teeth-top" aria-hidden="true" />
      <div className="pixel-card rounded-none px-4 py-4 sm:px-5 sm:py-5 border-y-0">
        {/* Top mode switch */}
        <div className="mb-4 grid grid-cols-2 gap-1 rounded border border-[var(--border-light)] bg-[var(--secondary)] p-1 dark:border-[var(--border-dark)] dark:bg-[#0c0f0f]">
          <button
            type="button"
            onClick={() => setTab("dinner")}
            className={`rounded-sm py-1.5 font-mono text-[11px] font-bold uppercase tracking-wider cursor-pointer ${
              tab === "dinner"
                ? "bg-[var(--primary)] text-white"
                : "text-[var(--text-secondary)]"
            }`}
          >
            Dinner Check
          </button>
          <button
            type="button"
            onClick={() => setTab("trip")}
            className={`rounded-sm py-1.5 font-mono text-[11px] font-bold uppercase tracking-wider cursor-pointer ${
              tab === "trip"
                ? "bg-[var(--primary)] text-white"
                : "text-[var(--text-secondary)]"
            }`}
          >
            Group Trip
          </button>
        </div>

        {tab === "dinner" ? (
          <>
            <div className="flex items-center justify-between gap-2 pb-3 border-b-[1.5px] border-dashed border-[var(--border-light)] dark:border-[var(--border-dark)]">
              <div className="flex items-center gap-2.5">
                <BillyMark size={20} className="shrink-0" />
                <div>
                  <p className="font-mono text-[10px] font-bold uppercase tracking-[0.16em] text-[var(--primary)]">
                    Receipt #042
                  </p>
                  <p className="text-sm font-bold text-[var(--accent)] dark:text-white">
                    Patsy&apos;s Dinner
                  </p>
                </div>
              </div>
              <span className="rounded border border-[var(--border-light)] bg-[var(--secondary)] px-2 py-0.5 font-mono text-xs font-bold text-[var(--accent)] dark:border-[var(--border-dark)] dark:bg-white/10 dark:text-white">
                {formatMoney(DEMO_TOTAL)}
              </span>
            </div>

            <div className="divide-y divide-dashed divide-[var(--border-light)] dark:divide-[var(--border-dark)]">
              {DEMO_ITEMS.map((item) => {
                const isPaid = Boolean(item.paidBy);
                const isSelected = selectedIds.includes(item.id);
                const ways = waysByItem[item.id] ?? 1;
                const slotPrice = roundCents(item.price / ways);

                return (
                  <div
                    key={item.id}
                    className={`flex items-center gap-2 py-2.5 ${
                      isPaid ? "opacity-55" : ""
                    }`}
                  >
                    <button
                      type="button"
                      disabled={isPaid}
                      onClick={() => toggleItem(item.id)}
                      className={`flex min-w-0 flex-1 items-center gap-2.5 text-left ${
                        isPaid ? "cursor-default" : "cursor-pointer"
                      }`}
                    >
                      <span
                        className={`flex h-5 w-5 shrink-0 items-center justify-center rounded-sm border-[1.5px] transition-colors ${
                          isSelected
                            ? "border-[#1e2d30] bg-[var(--primary)] text-white"
                            : "border-[var(--border-light)] dark:border-[var(--border-dark)]"
                        }`}
                      >
                        {isSelected && <FaCheck size={10} />}
                      </span>
                      <span className="min-w-0 flex-1">
                        <span
                          className={`block truncate text-sm text-[var(--accent)] dark:text-white ${
                            isPaid ? "line-through" : "font-medium"
                          }`}
                        >
                          {item.name}
                        </span>
                        {!isPaid && ways > 1 && (
                          <span className="block font-mono text-[10px] text-[var(--text-secondary)]">
                            1/{ways} spot · {formatMoney(slotPrice)} ea
                          </span>
                        )}
                      </span>
                    </button>

                    {isPaid ? (
                      <span className="rounded border border-emerald-500/40 bg-emerald-100 px-1.5 py-0.5 font-mono text-[10px] font-bold text-emerald-800 dark:bg-emerald-900/40 dark:text-emerald-300">
                        {item.paidBy} · Paid
                      </span>
                    ) : item.canSplit ? (
                      <button
                        type="button"
                        onClick={() => cycleWays(item.id)}
                        aria-label={`Change split ways for ${item.name}`}
                        className={`rounded border px-1.5 py-0.5 font-mono text-[11px] font-bold cursor-pointer ${
                          ways > 1
                            ? "border-[var(--primary)] bg-[var(--primary)]/10 text-[var(--primary-dark)] dark:text-[var(--primary-light)]"
                            : "border-[var(--border-light)] text-[var(--text-secondary)] dark:border-[var(--border-dark)]"
                        }`}
                      >
                        ÷{ways}
                      </button>
                    ) : null}

                    <span className="w-14 shrink-0 text-right font-mono text-xs font-semibold text-[var(--accent)] dark:text-white">
                      {formatMoney(item.price)}
                    </span>
                  </div>
                );
              })}
            </div>

            <div className="receipt-rule mt-2 space-y-1 pt-3 text-xs text-[var(--text-secondary)]">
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
              <div className="flex justify-between border-t border-[var(--border-light)] pt-2 text-base font-bold text-[var(--accent)] dark:border-[var(--border-dark)] dark:text-white">
                <span>You owe</span>
                <span className="font-mono text-[var(--primary-dark)] dark:text-[var(--primary-light)]">
                  {formatMoney(myTotal)}
                </span>
              </div>
            </div>

            <p className="mt-3 text-center font-mono text-[10px] uppercase tracking-wider text-[var(--text-secondary)]">
              Tap items or ÷N spots · Live math preview
            </p>
          </>
        ) : (
          <>
            <div className="flex items-center justify-between gap-2 pb-3 border-b-[1.5px] border-dashed border-[var(--border-light)] dark:border-[var(--border-dark)]">
              <div className="flex items-center gap-2.5">
                <BillyMark size={20} className="shrink-0" />
                <div>
                  <p className="font-mono text-[10px] font-bold uppercase tracking-[0.16em] text-[var(--primary)]">
                    Trip Tab · USD
                  </p>
                  <p className="text-sm font-bold text-[var(--accent)] dark:text-white">
                    Zurich &amp; Lima
                  </p>
                </div>
              </div>
              <span className="rounded border border-[var(--border-light)] bg-[var(--secondary)] px-2 py-0.5 font-mono text-xs font-bold text-[var(--accent)] dark:border-[var(--border-dark)] dark:bg-white/10 dark:text-white">
                $85.34
              </span>
            </div>

            <div className="space-y-2 py-3 text-xs border-b-[1.5px] border-dashed border-[var(--border-light)] dark:border-[var(--border-dark)]">
              <div className="flex items-center justify-between rounded border border-[var(--border-light)] bg-[var(--secondary)] px-2.5 py-2 dark:border-[var(--border-dark)] dark:bg-white/5">
                <div>
                  <p className="font-bold text-[var(--accent)] dark:text-white">
                    Zurich Uber{" "}
                    <span className="font-mono text-[10px] text-[var(--primary)]">
                      ÷3
                    </span>
                  </p>
                  <p className="font-mono text-[10px] text-[var(--text-secondary)]">
                    Alex paid CHF 45.00 · Card override
                  </p>
                </div>
                <span className="font-mono font-bold">$51.00</span>
              </div>
              <div className="flex items-center justify-between rounded border border-[var(--border-light)] bg-[var(--secondary)] px-2.5 py-2 dark:border-[var(--border-dark)] dark:bg-white/5">
                <div>
                  <p className="font-bold text-[var(--accent)] dark:text-white">
                    Lima Ceviche{" "}
                    <span className="rounded border border-[var(--border-light)] px-1 font-mono text-[9px] dark:border-[var(--border-dark)]">
                      Tax incl.
                    </span>
                  </p>
                  <p className="font-mono text-[10px] text-[var(--text-secondary)]">
                    Maya paid PEN 120.00
                  </p>
                </div>
                <span className="font-mono font-bold">$34.34</span>
              </div>
            </div>

            <div className="pt-3">
              <div className="flex items-center justify-between gap-2 pb-2">
                <span className="font-mono text-[10px] font-bold uppercase tracking-[0.14em] text-[var(--text-secondary)]">
                  Who owes whom
                </span>
                <div className="inline-flex rounded border border-[var(--border-light)] p-0.5 dark:border-[var(--border-dark)]">
                  <button
                    type="button"
                    onClick={() => setTripMode("simplified")}
                    className={`rounded-sm px-2 py-0.5 font-mono text-[10px] font-bold cursor-pointer ${
                      tripMode === "simplified"
                        ? "bg-[var(--primary)] text-white"
                        : "text-[var(--text-secondary)]"
                    }`}
                  >
                    Simplified
                  </button>
                  <button
                    type="button"
                    onClick={() => setTripMode("direct")}
                    className={`rounded-sm px-2 py-0.5 font-mono text-[10px] font-bold cursor-pointer ${
                      tripMode === "direct"
                        ? "bg-[var(--primary)] text-white"
                        : "text-[var(--text-secondary)]"
                    }`}
                  >
                    Direct
                  </button>
                </div>
              </div>

              {tripMode === "simplified" ? (
                <div className="rounded border border-[var(--border-light)] bg-white p-2.5 dark:border-[var(--border-dark)] dark:bg-[#0c0f0f]">
                  <div className="flex items-center justify-between text-xs font-bold">
                    <span className="inline-flex items-center gap-1.5">
                      Sam <FaArrowRight size={9} /> Alex
                    </span>
                    <span className="font-mono text-[var(--primary-dark)] dark:text-[var(--primary-light)]">
                      $17.00
                    </span>
                  </div>
                  <p className="mt-1 font-mono text-[10px] text-[var(--text-secondary)]">
                    Combines: Sam → Maya ($17.00) · Maya → Alex ($17.00)
                  </p>
                </div>
              ) : (
                <div className="space-y-1.5">
                  <div className="flex items-center justify-between rounded border border-[var(--border-light)] bg-white px-2.5 py-2 text-xs font-bold dark:border-[var(--border-dark)] dark:bg-[#0c0f0f]">
                    <span className="inline-flex items-center gap-1.5">
                      Sam <FaArrowRight size={9} /> Maya
                    </span>
                    <span className="font-mono">$17.00</span>
                  </div>
                  <div className="flex items-center justify-between rounded border border-[var(--border-light)] bg-white px-2.5 py-2 text-xs font-bold dark:border-[var(--border-dark)] dark:bg-[#0c0f0f]">
                    <span className="inline-flex items-center gap-1.5">
                      Maya <FaArrowRight size={9} /> Alex
                    </span>
                    <span className="font-mono">$17.00</span>
                  </div>
                </div>
              )}

              <p className="mt-3 text-center font-mono text-[10px] uppercase tracking-wider text-[var(--text-secondary)]">
                Same exact net totals · Zero guesswork
              </p>
            </div>
          </>
        )}
      </div>
      <div className="receipt-teeth-bottom" aria-hidden="true" />
    </div>
  );
}
