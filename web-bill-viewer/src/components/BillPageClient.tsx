"use client";

import { useCallback, useEffect, useState } from "react";
import { FaTriangleExclamation } from "react-icons/fa6";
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
  id: string;
  token: string;
}

type LoadingState =
  | { status: "loading" }
  | { status: "retrying"; attempt: number; maxAttempts: number }
  | { status: "error"; errorType: "invalid_token" | "not_found" | "failed" }
  | { status: "success"; bill: Bill };

const RETRY_DELAYS = [5000, 10000, 15000];

export default function BillPageClient({ id, token }: BillPageClientProps) {
  const [state, setState] = useState<LoadingState>({ status: "loading" });
  const [progress, setProgress] = useState(0);
  const [confirmDelete, setConfirmDelete] = useState(false);
  const [deleted, setDeleted] = useState(false);

  const fetchBill = useCallback(async () => {
    setState({ status: "loading" });
    setProgress(0);

    for (let attempt = 0; attempt <= RETRY_DELAYS.length; attempt++) {
      try {
        const bill = await getBill(id, token);
        setState({ status: "success", bill });
        return;
      } catch (error) {
        if (
          error instanceof Error &&
          error.message === "Invalid access token"
        ) {
          setState({ status: "error", errorType: "invalid_token" });
          return;
        }
        if (error instanceof Error && error.message === "Bill not found") {
          setState({ status: "error", errorType: "not_found" });
          return;
        }

        // If we have retries left, wait and try again
        if (attempt < RETRY_DELAYS.length) {
          const delay = RETRY_DELAYS[attempt];
          setState({
            status: "retrying",
            attempt: attempt + 1,
            maxAttempts: RETRY_DELAYS.length,
          });

          // Animate progress bar during the delay
          setProgress(0);
          const startTime = Date.now();
          await new Promise<void>((resolve) => {
            const interval = setInterval(() => {
              const elapsed = Date.now() - startTime;
              const pct = Math.min((elapsed / delay) * 100, 100);
              setProgress(pct);
              if (elapsed >= delay) {
                clearInterval(interval);
                resolve();
              }
            }, 100);
          });
        }
      }
    }

    // All retries exhausted
    setState({ status: "error", errorType: "failed" });
  }, [id, token]);

  const refreshBill = useCallback(
    async (updatedBill?: Bill) => {
      if (updatedBill) {
        setState((current) =>
          current.status === "success"
            ? { ...current, bill: updatedBill }
            : current,
        );
        return;
      }
      try {
        const bill = await getBill(id, token);
        setState((current) =>
          current.status === "success" ? { ...current, bill } : current,
        );
      } catch {
        // Keep the current viewer and its interaction state if refresh fails.
      }
    },
    [id, token],
  );

  useEffect(() => {
    fetchBill();
  }, [fetchBill]);

  const isLazyBill =
    state.status === "success" && state.bill.lazy_mode === true;

  useEffect(() => {
    if (!isLazyBill) return;
    let refreshing = false;
    const refresh = async () => {
      if (refreshing || document.visibilityState !== "visible") return;
      refreshing = true;
      try {
        const bill = await getBill(id, token);
        setState((current) =>
          current.status === "success" && current.bill.lazy_mode
            ? { ...current, bill }
            : current,
        );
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

  // --- Loading state ---
  if (state.status === "loading") {
    return (
      <div className="min-h-screen flex items-center justify-center px-4 bg-[var(--secondary)] dark:bg-[var(--dark-bg)]">
        <div className="text-center">
          <div className="w-10 h-10 border-3 border-[var(--secondary)] dark:border-white/10 border-t-[var(--primary)] rounded-full animate-spin mx-auto mb-4" />
          <p className="text-sm text-[var(--text-secondary)]">
            Loading your bill...
          </p>
          <p className="mt-1 max-w-xs text-xs text-[var(--text-secondary)]">
            If this takes a moment, the backend is probably waking up.
          </p>
        </div>
      </div>
    );
  }

  // --- Retrying state ---
  if (state.status === "retrying") {
    return (
      <div className="min-h-screen flex items-center justify-center px-4 bg-[var(--secondary)] dark:bg-[var(--dark-bg)]">
        <div className="text-center max-w-sm">
          <div className="w-10 h-10 border-3 border-[var(--secondary)] dark:border-white/10 border-t-[var(--primary)] rounded-full animate-spin mx-auto mb-4" />
          <p className="text-base font-semibold text-[var(--accent)] dark:text-white mb-1">
            Waking up the server...
          </p>
          <p className="text-sm text-[var(--text-secondary)] mb-5">
            This usually takes 10-15 seconds. Hang tight!
          </p>

          {/* Progress bar */}
          <div className="w-full h-1.5 bg-[var(--border-light)] dark:bg-[var(--border-dark)] rounded-full overflow-hidden">
            <div
              className="h-full bg-[var(--primary)] rounded-full transition-all duration-100 ease-linear"
              style={{ width: `${progress}%` }}
            />
          </div>
          <p className="text-xs text-[var(--text-secondary)] mt-2">
            Retry {state.attempt} of {state.maxAttempts}
          </p>
        </div>
      </div>
    );
  }

  // --- Error states ---
  if (state.status === "error") {
    if (state.errorType === "invalid_token") {
      return (
        <div className="min-h-screen flex items-center justify-center px-4 bg-[var(--secondary)] dark:bg-[var(--dark-bg)]">
          <div className="text-center bg-[var(--card-bg-light)] dark:bg-[var(--card-bg-dark)] rounded-3xl p-12 shadow-xl dark:shadow-none dark:border dark:border-[var(--border-dark)] max-w-md">
            <FaTriangleExclamation className="text-5xl text-red-500 mb-6 mx-auto" />
            <h1 className="text-2xl font-bold mb-4 text-[var(--accent)] dark:text-white">
              Invalid Access Token
            </h1>
            <p className="text-[var(--text-secondary)]">
              The access token provided is not valid for this bill.
            </p>
          </div>
        </div>
      );
    }

    if (state.errorType === "not_found") {
      return (
        <div className="min-h-screen flex items-center justify-center px-4 bg-[var(--secondary)] dark:bg-[var(--dark-bg)]">
          <div className="text-center bg-[var(--card-bg-light)] dark:bg-[var(--card-bg-dark)] rounded-3xl p-12 shadow-xl dark:shadow-none dark:border dark:border-[var(--border-dark)] max-w-md">
            <FaTriangleExclamation className="text-5xl text-red-500 mb-6 mx-auto" />
            <h1 className="text-2xl font-bold mb-4 text-[var(--accent)] dark:text-white">
              Bill Not Found
            </h1>
            <p className="text-[var(--text-secondary)]">
              The bill you are looking for does not exist or has been removed.
            </p>
          </div>
        </div>
      );
    }

    // errorType === "failed" — all retries exhausted
    return (
      <div className="min-h-screen flex items-center justify-center px-4 bg-[var(--secondary)] dark:bg-[var(--dark-bg)]">
        <div className="text-center bg-[var(--card-bg-light)] dark:bg-[var(--card-bg-dark)] rounded-3xl p-12 shadow-xl dark:shadow-none dark:border dark:border-[var(--border-dark)] max-w-md">
          <FaTriangleExclamation className="text-5xl text-red-500 mb-6 mx-auto" />
          <h1 className="text-2xl font-bold mb-4 text-[var(--accent)] dark:text-white">
            Something Went Wrong
          </h1>
          <p className="text-[var(--text-secondary)] mb-6">
            We couldn&apos;t load this bill after several attempts. The server
            may be temporarily unavailable.
          </p>
          <button
            type="button"
            onClick={fetchBill}
            className="pixel-btn px-6 py-3 bg-[var(--primary)] text-white font-bold rounded-lg cursor-pointer"
          >
            Try Again
          </button>
        </div>
      </div>
    );
  }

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

  // --- Success state ---
  const { bill } = state;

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
    setState((current) =>
      current.status === "success"
        ? {
            status: "success",
            bill: {
              ...current.bill,
              person_shares: current.bill.person_shares.map((share) =>
                share.id === shareId ? { ...share, paid } : share,
              ),
            },
          }
        : current,
    );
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
