import { notFound } from "next/navigation";
import { FaLock, FaTriangleExclamation } from "react-icons/fa6";
import BillHeader from "@/components/BillHeader";
import DesktopLayout from "@/components/DesktopLayout";
import LazyBillBoard from "@/components/LazyBillBoard";
import PaymentDetails from "@/components/PaymentDetails";
import TripPageClient from "@/components/TripPageClient";
import { getTab, type Tab } from "@/lib/api";
import { lazyBillRemainingTotal } from "@/lib/lazy-bill";
import { sharePreview } from "@/lib/share-preview";

export const metadata = sharePreview("tab").metadata;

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
      <div className="min-h-screen flex items-center justify-center px-4 bg-[var(--light-bg)] dark:bg-[var(--dark-bg)]">
        <div className="pixel-card text-center rounded-xl p-10 max-w-md">
          <FaLock className="text-4xl text-[var(--primary)] mb-4 mx-auto" />
          <h1 className="text-xl font-bold mb-2 text-[var(--accent)] dark:text-white">
            Access Token Required
          </h1>
          <p className="text-sm text-[var(--text-secondary)]">
            This trip requires a valid access token to view.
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
        <div className="min-h-screen flex items-center justify-center px-4 bg-[var(--light-bg)] dark:bg-[var(--dark-bg)]">
          <div className="pixel-card text-center rounded-xl p-10 max-w-md">
            <FaTriangleExclamation className="text-4xl text-red-500 mb-4 mx-auto" />
            <h1 className="text-xl font-bold mb-2 text-[var(--accent)] dark:text-white">
              Invalid Access Token
            </h1>
            <p className="text-sm text-[var(--text-secondary)]">
              The access token provided is not valid for this trip.
            </p>
          </div>
        </div>
      );
    }
    notFound();
  }

  const primaryBill = tab.bills[0] ?? null;
  const isLegacyLazyTab =
    tab.description.toLowerCase().includes("lazy mode") &&
    tab.bills.length === 1 &&
    primaryBill != null;

  if (isLegacyLazyTab && primaryBill) {
    return (
      <DesktopLayout
        sidebar={
          <>
            <BillHeader
              name={primaryBill.name}
              total={lazyBillRemainingTotal(primaryBill)}
              currency={
                primaryBill.display_currency ?? primaryBill.currency_code
              }
              totalLabel="Remaining"
            />
            {primaryBill.payment_methods?.length > 0 && (
              <PaymentDetails paymentMethods={primaryBill.payment_methods} />
            )}
          </>
        }
      >
        <LazyBillBoard bill={primaryBill} token={token} tabId={id} />
      </DesktopLayout>
    );
  }

  return <TripPageClient initialTab={tab} tabId={id} token={token} />;
}
