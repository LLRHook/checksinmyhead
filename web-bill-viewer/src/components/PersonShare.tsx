"use client";

import { useState } from "react";
import { FaChevronDown } from "react-icons/fa6";
import { SiVenmo } from "react-icons/si";
import { PixelCheck } from "@/components/PixelIcons";
import { useCollapsible } from "@/hooks/useCollapsible";
import {
  type Bill,
  type PersonShare as PersonShareType,
  updatePersonSharePaid,
} from "@/lib/api";
import {
  billCurrencyCode,
  formatMoney,
  formatUSDMoney,
  toUSD,
} from "@/lib/currency";
import { firstInitial, resolveVenmoUrl } from "@/lib/venmo";

interface PersonShareProps {
  personShare: PersonShareType;
  bill: Bill;
  hasVenmo?: string | null;
  billId: number;
  token: string;
  readOnly?: boolean;
  currency?: string;
  onPaidChange?: (shareId: number, paid: boolean) => void;
}

export default function PersonShare({
  personShare,
  bill,
  hasVenmo,
  billId,
  token,
  readOnly = false,
  currency = "USD",
  onPaidChange,
}: PersonShareProps) {
  const { isOpen, toggle, contentRef, height } = useCollapsible();
  const [paid, setPaid] = useState(personShare.paid);
  const [toggling, setToggling] = useState(false);
  const isForeignCurrency = billCurrencyCode(bill) !== "USD";
  const usdTotal = toUSD(personShare.total, bill);

  const togglePaid = async (e: React.MouseEvent) => {
    e.stopPropagation();
    if (toggling) return;
    const newPaid = !paid;
    setToggling(true);
    setPaid(newPaid);

    try {
      await updatePersonSharePaid(billId, personShare.id, newPaid, token);
      onPaidChange?.(personShare.id, newPaid);
    } catch {
      setPaid(!newPaid);
      onPaidChange?.(personShare.id, !newPaid);
    } finally {
      setToggling(false);
    }
  };

  return (
    <div
      className={`pixel-inset overflow-hidden transition-opacity ${
        paid ? "opacity-85" : ""
      }`}
    >
      <div className="w-full px-4 py-3.5 flex items-center justify-between gap-2">
        <div className="flex items-center gap-3.5 min-w-0">
          {readOnly ? (
            <div
              className={`w-10 h-10 shrink-0 rounded-[3px] border-2 border-[var(--ink-border)] flex items-center justify-center font-pixel text-sm font-bold ${
                paid
                  ? "bg-[var(--stamp-paid-bg)] text-[var(--stamp-paid)]"
                  : "bg-[var(--secondary)] text-[var(--accent)]"
              }`}
              aria-hidden="true"
            >
              {paid ? (
                <PixelCheck size={14} />
              ) : (
                firstInitial(personShare.person_name)
              )}
            </div>
          ) : (
            <button
              type="button"
              onClick={togglePaid}
              disabled={toggling}
              className={`w-10 h-10 shrink-0 rounded-[3px] border-2 border-[var(--ink-border)] flex items-center justify-center font-pixel text-sm font-bold transition-colors cursor-pointer ${
                paid
                  ? "bg-[var(--stamp-paid-bg)] text-[var(--stamp-paid)]"
                  : "bg-[var(--secondary)] text-[var(--accent)] hover:bg-[var(--stamp-paid-bg)] hover:text-[var(--stamp-paid)]"
              } ${toggling ? "opacity-50" : ""}`}
              aria-label={`Mark ${personShare.person_name} as ${paid ? "unpaid" : "paid"}`}
            >
              {paid ? (
                <PixelCheck size={14} />
              ) : (
                firstInitial(personShare.person_name)
              )}
            </button>
          )}
          <div className="text-left min-w-0">
            <div className="flex items-center gap-2">
              <h3
                className={`font-semibold text-base truncate ${
                  paid
                    ? "text-[var(--text-secondary)] line-through"
                    : "text-[var(--accent)]"
                }`}
              >
                {personShare.person_name}
              </h3>
              {paid && <span className="pixel-stamp stamp-paid">Paid</span>}
            </div>
            <div
              className={`text-lg font-bold font-mono ${
                paid ? "text-[var(--stamp-paid)]" : "text-[var(--accent)]"
              }`}
            >
              {formatMoney(personShare.total, currency)}
            </div>
            {isForeignCurrency && (
              <div className="text-xs font-medium text-[var(--primary)]">
                {formatUSDMoney(usdTotal)}
              </div>
            )}
          </div>
        </div>
        <button
          type="button"
          onClick={toggle}
          aria-expanded={isOpen}
          aria-label={`Toggle items for ${personShare.person_name}`}
          className="p-2 cursor-pointer bg-transparent border-none text-[var(--text-secondary)]"
        >
          <FaChevronDown
            className={`transition-transform duration-150 ${isOpen ? "rotate-180" : ""}`}
            size={13}
          />
        </button>
      </div>

      <div
        ref={contentRef}
        style={{ maxHeight: height }}
        className="overflow-hidden transition-all duration-150"
      >
        <div className="px-4 pb-4 pt-3 border-t-2 border-dashed border-[var(--border-light)]">
          <div className="space-y-2">
            {personShare.items.map((item) => (
              <div
                key={`${item.name}-${item.amount}-${item.is_shared}`}
                className="flex justify-between items-center text-sm"
              >
                <span className="text-[var(--accent)]">
                  {item.name}
                  {item.is_shared && (
                    <span className="ml-2 font-pixel text-[9px] uppercase text-[var(--text-secondary)]">
                      Shared
                    </span>
                  )}
                </span>
                <span className="font-medium font-mono text-[var(--text-secondary)]">
                  {formatMoney(item.amount, currency)}
                </span>
              </div>
            ))}
            <div className="pt-2.5 mt-2 border-t-2 border-dashed border-[var(--border-light)] space-y-1.5">
              <div className="flex justify-between text-xs">
                <span className="text-[var(--text-secondary)]">Tax</span>
                <span className="font-mono text-[var(--text-secondary)]">
                  {formatMoney(personShare.tax_share, currency)}
                </span>
              </div>
              <div className="flex justify-between text-xs">
                <span className="text-[var(--text-secondary)]">Tip</span>
                <span className="font-mono text-[var(--text-secondary)]">
                  {formatMoney(personShare.tip_share, currency)}
                </span>
              </div>
              {hasVenmo && (
                <a
                  href={resolveVenmoUrl(
                    hasVenmo,
                    usdTotal.toFixed(2),
                    `Split bill - ${personShare.person_name}`,
                  )}
                  target="_blank"
                  rel="noopener noreferrer"
                  onClick={(e) => e.stopPropagation()}
                  className="pixel-btn w-full mt-3 h-10 bg-[var(--primary)] text-white font-pixel text-[11px] font-bold uppercase flex items-center justify-center no-underline"
                >
                  <span className="flex items-center gap-2">
                    <SiVenmo size={16} />
                    Pay {formatUSDMoney(usdTotal)} on Venmo
                  </span>
                </a>
              )}
            </div>
          </div>
        </div>
      </div>
    </div>
  );
}
