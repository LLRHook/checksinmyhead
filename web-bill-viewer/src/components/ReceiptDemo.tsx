"use client";

import { useState } from "react";
import { FaArrowRight } from "react-icons/fa6";
import BillyMark from "@/components/BillyMark";
import { PixelCheck, PixelCoin, PixelKnight } from "@/components/PixelIcons";
import { formatMoney } from "@/lib/currency";
import { formatSplitBadge, formatSplitLabel } from "@/lib/lazy-bill";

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
  const [tripMode, setTripMode] = useState<"fewer" | "receipt">("fewer");
  const [demoPaid, setDemoPaid] = useState(false);
  const [payBurstKey, setPayBurstKey] = useState(0);
  const [billyLine, setBillyLine] = useState(
    "Tap what you ordered, or split shared plates.",
  );

  const toggleItem = (item: DemoItem) => {
    setDemoPaid(false);
    setSelectedIds((current) => {
      const removing = current.includes(item.id);
      setBillyLine(
        removing
          ? `Dropped ${item.name} from your tab.`
          : `Added ${item.name} to your tab.`,
      );
      return removing
        ? current.filter((entry) => entry !== item.id)
        : [...current, item.id];
    });
  };

  const cycleWays = (item: DemoItem) => {
    setDemoPaid(false);
    setWaysByItem((curr) => {
      const current = curr[item.id] ?? 1;
      const next = current >= 3 ? 1 : current + 1;
      const each = formatMoney(roundCents(item.price / next));
      setBillyLine(
        next === 1
          ? `${item.name} set to just you.`
          : `${item.name} split ${next} ways. ${each} each.`,
      );
      return { ...curr, [item.id]: next };
    });
  };

  const switchTab = (next: "dinner" | "trip") => {
    setTab(next);
    setBillyLine(
      next === "trip"
        ? "One trip link, any currency. Settle up at the end."
        : "Tap what you ordered, or split shared plates.",
    );
  };

  const switchTripMode = (next: "fewer" | "receipt") => {
    setTripMode(next);
    setBillyLine(
      next === "fewer"
        ? "Combined 2 transfers into 1 payment."
        : "Showing every receipt separately.",
    );
  };

  const handleMarkPaid = () => {
    if (demoPaid) {
      setDemoPaid(false);
      setBillyLine("Reset. Tap items or splits to try again.");
      return;
    }
    setDemoPaid(true);
    setPayBurstKey((k) => k + 1);
    setBillyLine("Settled! Your share is stamped paid.");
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
    <div className="receipt-scroll mx-auto w-full max-w-md text-[var(--accent)]">
      <div className="receipt-teeth-top" aria-hidden="true" />
      <div className="receipt-scroll-body px-4 py-4 sm:px-5 sm:py-5">
        <div className="mb-4 grid grid-cols-2 gap-1 rounded-[3px] border-2 border-[var(--ink-border)] bg-[var(--secondary)] p-1">
          <button
            type="button"
            onClick={() => switchTab("dinner")}
            className={`rounded-[2px] py-1.5 font-pixel text-[10px] font-bold uppercase cursor-pointer ${
              tab === "dinner"
                ? "bg-[var(--primary)] text-white"
                : "text-[var(--text-secondary)] hover:text-[var(--accent)]"
            }`}
          >
            Dinner Check
          </button>
          <button
            type="button"
            onClick={() => switchTab("trip")}
            className={`rounded-[2px] py-1.5 font-pixel text-[10px] font-bold uppercase cursor-pointer ${
              tab === "trip"
                ? "bg-[var(--primary)] text-white"
                : "text-[var(--text-secondary)] hover:text-[var(--accent)]"
            }`}
          >
            Group Trip
          </button>
        </div>

        {tab === "dinner" ? (
          <>
            <div className="flex items-center justify-between gap-2 pb-3 border-b-2 border-dashed border-[var(--border-light)]">
              <div className="flex items-center gap-2.5">
                <BillyMark size={24} className="shrink-0" />
                <div>
                  <p className="font-pixel text-[9px] uppercase text-[var(--primary)]">
                    Receipt #042
                  </p>
                  <p className="text-sm font-bold text-[var(--accent)]">
                    Patsy&apos;s Dinner
                  </p>
                </div>
              </div>
              <span className="inline-flex items-center gap-1 rounded-[3px] border-2 border-[var(--ink-border)] bg-[var(--card-bg)] px-2 py-0.5 font-mono text-xs font-bold text-[var(--accent)]">
                <PixelCoin size={13} />
                {formatMoney(DEMO_TOTAL)}
              </span>
            </div>

            <div className="divide-y-2 divide-dashed divide-[var(--border-light)]">
              {DEMO_ITEMS.map((item) => {
                const isPaid = Boolean(item.paidBy);
                const isSelected = selectedIds.includes(item.id);
                const ways = waysByItem[item.id] ?? 1;
                const slotPrice = roundCents(item.price / ways);

                return (
                  <div
                    key={item.id}
                    className={`flex items-center gap-2 py-2.5 ${
                      isPaid ? "opacity-60" : ""
                    }`}
                  >
                    <button
                      type="button"
                      disabled={isPaid}
                      onClick={() => toggleItem(item)}
                      className={`flex min-w-0 flex-1 items-center gap-2.5 text-left ${
                        isPaid ? "cursor-default" : "cursor-pointer"
                      }`}
                    >
                      <span
                        className={`flex h-5 w-5 shrink-0 items-center justify-center rounded-[2px] border-2 transition-colors ${
                          isSelected
                            ? "border-[var(--ink-border)] bg-[var(--primary)] text-white"
                            : "border-[var(--ink-border)] bg-[var(--card-bg)]"
                        }`}
                      >
                        {isSelected && <PixelCheck size={11} />}
                      </span>
                      <span className="min-w-0 flex-1">
                        <span
                          className={`block truncate text-sm text-[var(--accent)] ${
                            isPaid ? "line-through" : "font-medium"
                          }`}
                        >
                          {item.name}
                        </span>
                        {!isPaid && ways > 1 && (
                          <span className="block font-mono text-[10px] text-[var(--text-secondary)]">
                            {formatSplitBadge(ways)} · {formatMoney(slotPrice)}{" "}
                            each
                          </span>
                        )}
                      </span>
                    </button>

                    {isPaid ? (
                      <span className="pixel-stamp stamp-paid">Paid</span>
                    ) : item.canSplit ? (
                      <button
                        type="button"
                        onClick={() => cycleWays(item)}
                        aria-label={`Change split for ${item.name}`}
                        className={`rounded-[2px] border-[1.5px] px-1.5 py-1 font-pixel text-[9px] font-bold uppercase cursor-pointer whitespace-nowrap ${
                          ways > 1
                            ? "border-[var(--ink-border)] bg-[var(--stamp-gold-bg)] text-[var(--stamp-gold)]"
                            : "border-[var(--border-light)] bg-[var(--card-bg)] text-[var(--text-secondary)]"
                        }`}
                      >
                        {formatSplitLabel(ways)}
                      </button>
                    ) : null}

                    <span className="w-14 shrink-0 text-right font-mono text-xs font-semibold text-[var(--accent)]">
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
                <span>Your tax</span>
                <span className="font-mono">{formatMoney(myTax)}</span>
              </div>
              <div className="flex justify-between">
                <span>Your tip (18%)</span>
                <span className="font-mono">{formatMoney(myTip)}</span>
              </div>
              <div className="relative flex items-center justify-between border-t-2 border-[var(--ink-border)] pt-2 text-base font-bold text-[var(--accent)]">
                <span className="inline-flex items-center gap-2 font-pixel text-[11px] uppercase">
                  You owe
                  {demoPaid && (
                    <span
                      key={payBurstKey}
                      className="pixel-stamp stamp-paid animate-stamp-slam"
                    >
                      Paid
                    </span>
                  )}
                </span>
                <span className="relative font-mono text-lg text-[var(--primary)]">
                  {demoPaid && (
                    <span
                      key={payBurstKey}
                      aria-hidden="true"
                      className="animate-coin-pop pointer-events-none absolute -top-5 right-0 whitespace-nowrap font-pixel text-[10px] font-bold text-[#eab949]"
                    >
                      +{formatMoney(myTotal)}
                    </span>
                  )}
                  <span className={demoPaid ? "line-through opacity-60" : ""}>
                    {formatMoney(myTotal)}
                  </span>
                </span>
              </div>
            </div>

            <button
              type="button"
              disabled={!demoPaid && myTotal === 0}
              onClick={handleMarkPaid}
              className={`pixel-btn mt-3 w-full py-2.5 font-pixel text-[10px] font-bold uppercase cursor-pointer disabled:cursor-not-allowed disabled:opacity-50 ${
                demoPaid
                  ? "bg-[var(--card-bg)] text-[var(--accent)]"
                  : "bg-[#eab949] text-[#152224]"
              }`}
            >
              {demoPaid ? "Reset demo" : "Mark Paid"}
            </button>
          </>
        ) : (
          <>
            <div className="flex items-center justify-between gap-2 pb-3 border-b-2 border-dashed border-[var(--border-light)]">
              <div className="flex items-center gap-2.5">
                <PixelKnight size={24} className="shrink-0" />
                <div>
                  <p className="font-pixel text-[9px] uppercase text-[var(--primary)]">
                    Trip · USD
                  </p>
                  <p className="text-sm font-bold text-[var(--accent)]">
                    Zurich &amp; Lima
                  </p>
                </div>
              </div>
              <span className="inline-flex items-center gap-1 rounded-[3px] border-2 border-[var(--ink-border)] bg-[var(--card-bg)] px-2 py-0.5 font-mono text-xs font-bold text-[var(--accent)]">
                <PixelCoin size={13} />
                $85.34
              </span>
            </div>

            <div className="space-y-2 py-3 text-xs border-b-2 border-dashed border-[var(--border-light)]">
              <div className="pixel-inset flex items-center justify-between px-2.5 py-2">
                <div>
                  <p className="font-bold text-[var(--accent)]">
                    Zurich Uber{" "}
                    <span className="font-pixel text-[9px] text-[var(--stamp-gold)]">
                      3 ways
                    </span>
                  </p>
                  <p className="font-mono text-[10px] text-[var(--text-secondary)]">
                    Alex paid CHF 45.00 · Card charge
                  </p>
                </div>
                <span className="font-mono font-bold">$51.00</span>
              </div>
              <div className="pixel-inset flex items-center justify-between px-2.5 py-2">
                <div>
                  <p className="font-bold text-[var(--accent)]">
                    Lima Ceviche{" "}
                    <span className="pixel-stamp stamp-gold ml-1">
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
                <span className="font-pixel text-[10px] uppercase text-[var(--text-secondary)]">
                  Who owes whom
                </span>
                <div className="inline-flex rounded-[3px] border-[1.5px] border-[var(--ink-border)] bg-[var(--secondary)] p-0.5">
                  <button
                    type="button"
                    onClick={() => switchTripMode("fewer")}
                    className={`rounded-[2px] px-2 py-0.5 font-pixel text-[9px] font-bold uppercase cursor-pointer ${
                      tripMode === "fewer"
                        ? "bg-[var(--primary)] text-white"
                        : "text-[var(--text-secondary)]"
                    }`}
                  >
                    Fewer payments
                  </button>
                  <button
                    type="button"
                    onClick={() => switchTripMode("receipt")}
                    className={`rounded-[2px] px-2 py-0.5 font-pixel text-[9px] font-bold uppercase cursor-pointer ${
                      tripMode === "receipt"
                        ? "bg-[var(--primary)] text-white"
                        : "text-[var(--text-secondary)]"
                    }`}
                  >
                    By receipt
                  </button>
                </div>
              </div>

              {tripMode === "fewer" ? (
                <div className="pixel-inset p-2.5">
                  <div className="flex items-center justify-between text-xs font-bold">
                    <span className="inline-flex items-center gap-1.5">
                      Sam <FaArrowRight size={9} /> Alex
                    </span>
                    <span className="font-mono text-[var(--primary)]">
                      $17.00
                    </span>
                  </div>
                  <p className="mt-1 font-mono text-[10px] text-[var(--text-secondary)]">
                    Combines: Sam → Maya ($17.00) · Maya → Alex ($17.00)
                  </p>
                </div>
              ) : (
                <div className="space-y-1.5">
                  <div className="pixel-inset flex items-center justify-between px-2.5 py-2 text-xs font-bold">
                    <span className="inline-flex items-center gap-1.5">
                      Sam <FaArrowRight size={9} /> Maya
                    </span>
                    <span className="font-mono">$17.00</span>
                  </div>
                  <div className="pixel-inset flex items-center justify-between px-2.5 py-2 text-xs font-bold">
                    <span className="inline-flex items-center gap-1.5">
                      Maya <FaArrowRight size={9} /> Alex
                    </span>
                    <span className="font-mono">$17.00</span>
                  </div>
                </div>
              )}
            </div>
          </>
        )}

        {/* Compact RPG dialogue box */}
        <div
          aria-live="polite"
          className="mt-3 flex items-center gap-2.5 rounded-[3px] border-2 border-[var(--ink-border)] bg-[var(--secondary)] px-3 py-2"
        >
          <PixelKnight size={24} className="billy-bob shrink-0" />
          <div className="min-w-0">
            <p className="font-pixel text-[8px] font-bold uppercase text-[var(--stamp-gold)]">
              Sir Billy
            </p>
            <p className="font-mono text-[11px] leading-snug text-[var(--accent)]">
              {billyLine}
            </p>
          </div>
        </div>
      </div>
      <div className="receipt-teeth-bottom" aria-hidden="true" />
    </div>
  );
}
