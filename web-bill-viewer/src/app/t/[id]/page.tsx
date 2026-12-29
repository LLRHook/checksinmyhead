import type { Metadata } from "next";
import { notFound } from "next/navigation";
import AccessErrorCard from "@/components/AccessErrorCard";
import TripPageClient from "@/components/TripPageClient";
import { getTab, type Tab } from "@/lib/api";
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
  return (await resolveSharePreview("tab", id, token)).metadata;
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
    return <AccessErrorCard kind="trip" reason="missing" />;
  }

  let tab: Tab;
  try {
    tab = await getTab(id, token);
  } catch (error) {
    if (error instanceof Error && error.message === "Invalid access token") {
      return <AccessErrorCard kind="trip" reason="invalid" />;
    }
    notFound();
  }

  return <TripPageClient initialTab={tab} tabId={id} token={token} />;
}
