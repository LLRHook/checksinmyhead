"use client";

import { useCallback, useEffect, useState } from "react";
import AppHandoff from "@/components/AppHandoff";
import BillBreakdown from "@/components/BillBreakdown";
import BillHeader from "@/components/BillHeader";
import LazyBillBoard from "@/components/LazyBillBoard";
import PaymentDetails from "@/components/PaymentDetails";
import PersonShare from "@/components/PersonShare";
import { type Bill, deleteBill, getBill } from "@/lib/api";
import { lazyBillRemainingTotal } from "@/lib/lazy-bill";

interface BillPageClientProps {
  initialBill: Bill;
  id: string;
  token: string;
}

export default function BillPageClient({
  initialBill,
  id,
  token,
}: BillPageClientProps) {
  const [bill, setBill] = useState<Bill>(initialBill);
  const [confirmDelete, setConfirmDelete] = useState(false);
  const [deleted, setDeleted] = useState(false);

  const refreshBill = useCallback(
    async (updatedBill?: Bill) => {
      if (updatedBill) {
        setBill(updatedBill);
        return;
      }
      try {
        setBill(await getBill(id, token));
      } catch {
        // Keep showing the current bill if background refresh fails.
      }
    },
    [id, token],
  );

  const isLazyBill = bill.lazy_mode === true;

  useEffect(() => {
    if (!isLazyBill) return;
    let refreshing = false;
    const refresh = async () => {
      if (refreshing || document.visibilityState !== "visible") return;
      refreshing = true;
      try {
        const next = await getBill(id, token);
        if (next.lazy_mode) setBill(next);
      } catch {
        // Keep showing the last loaded receipt when a background refresh fails.
      } finally {
        refreshing = false;
      }
    };
    const onVisibilityChange = () => {
      if (document.visibilityState === "visible") void refresh();
    };
    const interval = window.setInterval(refresh, 10_000);
    window.addEventListener("focus", refresh);
    document.addEventListener("visibilitychange", onVisibilityChange);
    return () => {
      window.clearInterval(interval);
      window.removeEventListener("focus", refresh);
      document.removeEventListener("visibilitychange", onVisibilityChange);
    };
  }, [id, isLazyBill, token]);

  if (deleted) {
    return (
      <div className="pixel-canvas min-h-screen flex items-center justify-center px-4">
        <div className="pixel-card p-10 text-center max-w-md w-full">
          <span className="pixel-stamp stamp-gold">Deleted</span>
          <h1 className="mt-3 text-xl font-bold text-[var(--accent)]">
            This shared bill has been removed.
          </h1>
        </div>
      </div>
    );
  }

  const hasVenmo =
    bill.payment_methods?.find((pm) => pm.name?.toLowerCase().includes("venmo"))
      ?.identifier || null;

  if (bill.lazy_mode) {
    return (
      <div className="pixel-canvas min-h-screen px-4 py-8 sm:py-10">
        <div className="mx-auto max-w-xl space-y-5">
          <div className="receipt-scroll">
            <div className="receipt-teeth-top" aria-hidden="true" />
            <div className="receipt-scroll-body px-5 py-6 text-[var(--accent)] sm:px-6">
              <BillHeader
                name={bill.name}
                total={lazyBillRemainingTotal(bill)}
                currency={bill.display_currency ?? bill.currency_code ?? "USD"}
                totalLabel="Remaining"
                paidByName={bill.paid_by_name}
              />
              <div className="pt-5">
                <LazyBillBoard
                  bill={bill}
                  token={token}
                  refreshBill={refreshBill}
                />
              </div>
            </div>
            <div className="receipt-teeth-bottom" aria-hidden="true" />
          </div>

          <AppHandoff kind="bill" id={bill.id} token={token} />
        </div>
      </div>
    );
  }

  const handlePaidChange = (shareId: number, paid: boolean) => {
    setBill((current) => ({
      ...current,
      person_shares: current.person_shares.map((share) =>
        share.id === shareId ? { ...share, paid } : share,
      ),
    }));
  };

  const paidCount = bill.person_shares.filter((s) => s.paid).length;

  return (
    <div className="pixel-canvas min-h-screen px-4 py-8 sm:py-10">
      <div className="mx-auto max-w-xl space-y-5">
        <div className="receipt-scroll">
          <div className="receipt-teeth-top" aria-hidden="true" />
          <div className="receipt-scroll-body px-5 py-6 text-[var(--accent)] sm:px-6 space-y-6">
            <BillHeader
              name={bill.name}
              total={bill.display_total ?? bill.total}
              currency={bill.display_currency ?? bill.currency_code ?? "USD"}
              paidByName={bill.paid_by_name}
            />

            {bill.payment_methods?.some(
              (m) => m.identifier?.trim().length > 0,
            ) && <PaymentDetails paymentMethods={bill.payment_methods} />}

            <div>
              <div className="mb-3 flex items-end justify-between gap-2">
                <div>
                  <h2 className="font-pixel text-[11px] font-bold uppercase text-[var(--accent)]">
                    Who owes what
                  </h2>
                  <p className="text-xs text-[var(--text-secondary)] mt-0.5">
                    Tap a badge to mark paid
                  </p>
                </div>
                {bill.person_shares.length > 0 && (
                  <span
                    className={`pixel-stamp ${
                      paidCount === bill.person_shares.length
                        ? "stamp-paid"
                        : "stamp-gold"
                    }`}
                  >
                    {paidCount} of {bill.person_shares.length} paid
                  </span>
                )}
              </div>
              <div className="space-y-2.5">
                {[...bill.person_shares]
                  .sort((a, b) =>
                    a.person_name.localeCompare(b.person_name, undefined, {
                      sensitivity: "base",
                    }),
                  )
                  .map((share) => (
                    <PersonShare
                      key={share.id}
                      personShare={share}
                      bill={bill}
                      hasVenmo={hasVenmo}
                      billId={bill.id}
                      token={token}
                      currency={
                        bill.display_currency ?? bill.currency_code ?? "USD"
                      }
                      onPaidChange={handlePaidChange}
                    />
                  ))}
              </div>
            </div>

            <div className="receipt-rule pt-5">
              <BillBreakdown bill={bill} />
            </div>

            <div className="receipt-rule flex flex-wrap items-center justify-between gap-2 pt-4 text-[11px] text-[var(--text-secondary)]">
              <span>Auto-deletes 60 days after last activity</span>
              {!confirmDelete ? (
                <button
                  type="button"
                  onClick={() => setConfirmDelete(true)}
                  className="font-medium hover:text-red-500 cursor-pointer"
                >
                  Delete shared bill
                </button>
              ) : (
                <span className="inline-flex items-center gap-2">
                  <button
                    type="button"
                    onClick={async () => {
                      await deleteBill(bill.id, token);
                      setDeleted(true);
                    }}
                    className="font-bold text-red-500 hover:underline cursor-pointer"
                  >
                    Confirm delete
                  </button>
                  <button
                    type="button"
                    onClick={() => setConfirmDelete(false)}
                    className="hover:underline cursor-pointer"
                  >
                    Cancel
                  </button>
                </span>
              )}
            </div>
          </div>
          <div className="receipt-teeth-bottom" aria-hidden="true" />
        </div>

        <AppHandoff kind="bill" id={bill.id} token={token} />
      </div>
    </div>
  );
}
