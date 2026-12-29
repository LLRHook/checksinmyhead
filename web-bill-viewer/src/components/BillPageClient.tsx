"use client";

import { useCallback, useEffect, useState } from "react";
import AppHandoff from "@/components/AppHandoff";
import BillBreakdown from "@/components/BillBreakdown";
import BillHeader from "@/components/BillHeader";
import DesktopLayout from "@/components/DesktopLayout";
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
      <div className="min-h-screen flex items-center justify-center px-4 bg-[var(--light-bg)] dark:bg-[var(--dark-bg)]">
        <div className="pixel-card rounded-xl p-10 text-center max-w-md">
          <p className="font-mono text-xs uppercase tracking-[0.16em] text-[var(--text-secondary)]">
            Deleted
          </p>
          <h1 className="mt-2 text-xl font-bold text-[var(--accent)] dark:text-white">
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
      <DesktopLayout
        sidebar={
          <>
            <BillHeader
              name={bill.name}
              total={lazyBillRemainingTotal(bill)}
              currency={bill.display_currency ?? bill.currency_code ?? "USD"}
              totalLabel="Remaining"
            />
            <PaymentDetails paymentMethods={bill.payment_methods} />
            <AppHandoff kind="bill" id={bill.id} token={token} />
          </>
        }
      >
        <LazyBillBoard bill={bill} token={token} refreshBill={refreshBill} />
        <p className="mt-5 text-center text-xs text-[var(--text-secondary)]">
          Bill better with Billington ·{" "}
          <a
            href="https://apps.apple.com/app/id6746379502"
            className="underline"
          >
            Get the app
          </a>
        </p>
      </DesktopLayout>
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

  const sidebar = (
    <>
      <BillHeader
        name={bill.name}
        total={bill.display_total ?? bill.total}
        currency={bill.display_currency ?? bill.currency_code ?? "USD"}
      />
      {bill.paid_by_name && (
        <p className="mb-4 px-1 text-center text-xs font-medium text-[var(--text-secondary)]">
          Paid by {bill.paid_by_name}
        </p>
      )}
      <PaymentDetails paymentMethods={bill.payment_methods} />
    </>
  );

  return (
    <DesktopLayout sidebar={sidebar}>
      <div className="mb-6">
        <div className="mb-3 px-1">
          <div className="flex items-center justify-between">
            <h2 className="text-xs font-semibold uppercase tracking-wide text-[var(--text-secondary)]">
              Individual Shares
            </h2>
            {bill.person_shares.length > 0 && (
              <span className="text-xs font-medium text-emerald-600 dark:text-emerald-400 bg-emerald-50 dark:bg-emerald-900/30 px-2 py-0.5 rounded-full">
                {paidCount}/{bill.person_shares.length} paid
              </span>
            )}
          </div>
          <p className="text-xs text-[var(--text-secondary)] opacity-60 mt-0.5">
            Tap an avatar to mark as paid
          </p>
        </div>
        <div className="space-y-3">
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
                currency={bill.display_currency ?? bill.currency_code ?? "USD"}
                onPaidChange={handlePaidChange}
              />
            ))}
        </div>
      </div>

      <BillBreakdown bill={bill} />

      <div className="mt-5 flex flex-wrap items-center justify-between gap-2 px-1 text-[11px] text-[var(--text-secondary)]">
        <span>Auto-deletes 60 days after last activity</span>
        {!confirmDelete ? (
          <button
            type="button"
            onClick={() => setConfirmDelete(true)}
            className="font-medium hover:text-red-600 cursor-pointer"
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
              className="font-bold text-red-600 hover:underline cursor-pointer"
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
    </DesktopLayout>
  );
}
