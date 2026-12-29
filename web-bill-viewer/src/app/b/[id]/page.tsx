import type { Metadata } from "next";
import { notFound } from "next/navigation";
import AccessErrorCard from "@/components/AccessErrorCard";
import BillPageClient from "@/components/BillPageClient";
import { type Bill, getBill } from "@/lib/api";
import { resolveSharePreview } from "@/lib/share-preview";

export async function generateMetadata({
  params,
  searchParams,
}: {
  params: Promise<{ id: string }>;
  searchParams: Promise<{ t?: string }>;
}): Promise<Metadata> {
  const { id } = await params;
  const { t: token } = await searchParams;
  return (await resolveSharePreview("bill", id, token)).metadata;
}

export default async function BillPage({
  params,
  searchParams,
}: {
  params: Promise<{ id: string }>;
  searchParams: Promise<{ t?: string }>;
}) {
  const { id } = await params;
  const { t: token } = await searchParams;

  if (!token) {
    return <AccessErrorCard kind="bill" reason="missing" />;
  }

  let bill: Bill;
  try {
    bill = await getBill(id, token);
  } catch (error) {
    if (error instanceof Error && error.message === "Invalid access token") {
      return <AccessErrorCard kind="bill" reason="invalid" />;
    }
    notFound();
  }

  return <BillPageClient initialBill={bill} id={id} token={token} />;
}
