import type { Metadata } from "next";
import BillPageClient from "@/components/BillPageClient";
import MessageCard from "@/components/MessageCard";

export const metadata: Metadata = {
  title: "Shared bill | Billington",
};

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
    return (
      <MessageCard locked title="Access Token Required">
        This bill requires a valid access token to view.
      </MessageCard>
    );
  }

  return <BillPageClient id={id} token={token} />;
}
