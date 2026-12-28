import type { Metadata } from "next";
import { notFound } from "next/navigation";
import { FaLock, FaTriangleExclamation } from "react-icons/fa6";
import AppHandoff from "@/components/AppHandoff";
import BillHeader from "@/components/BillHeader";
import DesktopLayout from "@/components/DesktopLayout";
import LazyBillBoard from "@/components/LazyBillBoard";
import MemberList from "@/components/MemberList";
import NetBalances from "@/components/NetBalances";
import PaymentDetails from "@/components/PaymentDetails";
import SettlementCard from "@/components/SettlementCard";
import TabBillList from "@/components/TabBillList";
import TabHeader from "@/components/TabHeader";
import TabPersonTotals from "@/components/TabPersonTotals";
import {
  computeFallbackTabNetBalances,
  computeTabPersonTotals,
  getSettlements,
  getTab,
  getTabDisplayRate,
  getTabMembers,
  type Tab,
} from "@/lib/api";
import { lazyBillRemainingTotal } from "@/lib/lazy-bill";

export async function generateMetadata({
  params,
  searchParams,
}: {
  params: Promise<{ id: string }>;
  searchParams: Promise<{ t?: string }>;
}): Promise<Metadata> {
  const { id } = await params;
  const { t: token } = await searchParams;
  if (!token) return { title: "Billington" };
  try {
    const tab = await getTab(id, token);
    return { title: `${tab.name} - Billington` };
  } catch {
    return { title: "Billington" };
  }
}

export default async function TabPage({
  params,
  searchParams,
}: {
  params: Promise<{ id: string }>;
  searchParams: Promise<{ t?: string }>;
}) {
  const { id } = await params;
  const { t: token } = await searchParams;

  if (!token) {
    return (
      <div className="min-h-screen flex items-center justify-center px-4 bg-[var(--secondary)] dark:bg-[var(--dark-bg)]">
        <div className="text-center bg-[var(--card-bg-light)] dark:bg-[var(--card-bg-dark)] rounded-3xl p-12 shadow-xl dark:shadow-none dark:border dark:border-[var(--border-dark)] max-w-md">
          <FaLock className="text-5xl text-[var(--primary)] mb-6 mx-auto" />
          <h1 className="text-2xl font-bold mb-4 text-[var(--accent)] dark:text-white">
            Access Token Required
          </h1>
          <p className="text-[var(--text-secondary)]">
            This tab requires a valid access token to view.
          </p>
        </div>
      </div>
    );
  }

  let tab: Tab;
  try {
    tab = await getTab(id, token);
  } catch (error) {
    if (error instanceof Error && error.message === "Invalid access token") {
      return (
        <div className="min-h-screen flex items-center justify-center px-4 bg-[var(--secondary)] dark:bg-[var(--dark-bg)]">
          <div className="text-center bg-[var(--card-bg-light)] dark:bg-[var(--card-bg-dark)] rounded-3xl p-12 shadow-xl dark:shadow-none dark:border dark:border-[var(--border-dark)] max-w-md">
            <FaTriangleExclamation className="text-5xl text-red-500 mb-6 mx-auto" />
            <h1 className="text-2xl font-bold mb-4 text-[var(--accent)] dark:text-white">
              Invalid Access Token
            </h1>
            <p className="text-[var(--text-secondary)]">
              The access token provided is not valid for this tab.
            </p>
          </div>
        </div>
      );
    }
    notFound();
  }

  const personTotals = computeTabPersonTotals(tab);
  const primaryBill = tab.bills[0] ?? null;
  const isLegacyLazyTab = tab.description.toLowerCase().includes("lazy mode");
  const settlements = tab.finalized ? await getSettlements(id, token) : [];
  const members = await getTabMembers(id, token);
  const display = await getTabDisplayRate(tab.display_currency);
  const netBalances = computeFallbackTabNetBalances(tab, members);
  const paymentMethods = Array.from(
    new Map(
      tab.bills
        .flatMap((bill) => bill.payment_methods || [])
        .map(
          (method) => [`${method.name}-${method.identifier}`, method] as const,
        ),
    ).values(),
  );
  const venmoHandles = Array.from(
    new Set(
      tab.bills
        .flatMap((b) => b.payment_methods || [])
        .filter((pm) => pm.name?.toLowerCase().includes("venmo"))
        .map((pm) => pm.identifier?.trim().replace(/^@/, "").toLowerCase())
        .filter((handle): handle is string => Boolean(handle)),
    ),
  );
  const venmoId = venmoHandles.length === 1 ? venmoHandles[0] : null;

  const sidebar = (
    <>
      {isLegacyLazyTab && primaryBill ? (
        <BillHeader
          name={primaryBill.name}
          total={lazyBillRemainingTotal(primaryBill)}
          currency={primaryBill.display_currency ?? primaryBill.currency_code}
          totalLabel="Remaining"
        />
      ) : (
        <TabHeader
          name={tab.name}
          description={tab.description}
          total={tab.total_amount * display.rate}
          billCount={tab.bills.length}
          finalized={tab.finalized}
          currency={display.currency}
        />
      )}

      {!isLegacyLazyTab && members.length > 0 && (
        <MemberList members={members} />
      )}

      {!isLegacyLazyTab && <AppHandoff kind="tab" id={id} token={token} />}

      {paymentMethods.length > 0 && (
        <PaymentDetails paymentMethods={paymentMethods} />
      )}
    </>
  );

  return (
    <DesktopLayout sidebar={sidebar}>
      {isLegacyLazyTab && primaryBill ? (
        <LazyBillBoard bill={primaryBill} token={token} tabId={id} />
      ) : (
        <>
          {netBalances.length > 0 && (
            <NetBalances
              balances={netBalances}
              currency={display.currency}
              displayRate={display.rate}
            />
          )}

          {tab.finalized && settlements.length > 0 ? (
            <SettlementCard
              settlements={settlements}
              venmoId={venmoId}
              tabId={id}
              token={token}
              currency={display.currency}
              displayRate={display.rate}
              readOnly
            />
          ) : (
            personTotals.length > 0 && (
              <TabPersonTotals
                personTotals={personTotals}
                currency={display.currency}
                displayRate={display.rate}
              />
            )
          )}

          <TabBillList bills={tab.bills} tabToken={token} members={members} />
        </>
      )}
    </DesktopLayout>
  );
}
