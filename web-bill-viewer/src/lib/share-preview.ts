import { createLinky, type Tag, toHtml } from "linkylib";
import type { Metadata } from "next";
import { API_BASE_URL } from "./api";
import { formatMoney } from "./currency";

const origin = "https://billingtonapp.vercel.app";
const siteName = "Billington";
const linky = createLinky({
  siteName,
  locale: "en-US",
  accentColor: "#2b7a75",
  canonical: false,
});

const copy = {
  bill: {
    title: "A bill to split",
    description: "Open the receipt and tap what you had. No account needed.",
    alt: "Billington: Split the check. A pixel receipt scroll with a gold check mark.",
  },
  tab: {
    title: "A group trip",
    description: "Open the trip to add receipts or see who owes what.",
    alt: "Billington: One trip, zero signup. A stack of pixel receipt scrolls.",
  },
};

export type ShareKind = keyof typeof copy;

const MAX_TITLE_NAME_LENGTH = 80;

interface BillPreviewPayload {
  name?: unknown;
  total?: unknown;
  display_total?: unknown;
  currency_code?: unknown;
  display_currency?: unknown;
}

interface TabPreviewPayload {
  name?: unknown;
  total_amount?: unknown;
  display_currency?: unknown;
}

// Linkylib 0.1 only offers the match preset. Keep its generated card, minus
// the sports link. A different shape should fall back to standard tags.
// Neither og:url nor a canonical URL should replace the original tap target.
function linkFreeTags(tags: Tag[]): Tag[] {
  const link = ` [Match result](${origin}/)`;
  return tags.flatMap((tag) => {
    if (tag.tag === "script") {
      if (!tag.content?.includes(link)) return [];
      return [{ ...tag, content: tag.content.replace(link, "") }];
    }
    return tag.tag === "meta" && tag.attributes.property !== "og:url"
      ? [tag]
      : [];
  });
}

export function escapeHtml(value: string): string {
  return value
    .replaceAll("&", "&amp;")
    .replaceAll("<", "&lt;")
    .replaceAll(">", "&gt;")
    .replaceAll('"', "&quot;")
    .replaceAll("'", "&#39;");
}

function cleanName(raw: unknown): string | undefined {
  if (typeof raw !== "string") return undefined;
  const trimmed = raw.replace(/\s+/g, " ").trim();
  if (!trimmed) return undefined;
  return trimmed.length > MAX_TITLE_NAME_LENGTH
    ? `${trimmed.slice(0, MAX_TITLE_NAME_LENGTH - 3).trimEnd()}...`
    : trimmed;
}

function validAmount(raw: unknown): number | undefined {
  return typeof raw === "number" && Number.isFinite(raw) && raw >= 0
    ? raw
    : undefined;
}

function validCurrency(raw: unknown): string {
  return typeof raw === "string" && raw.trim()
    ? raw.trim().toUpperCase()
    : "USD";
}

export function sharePreview(
  kind: ShareKind,
  overrides?: { title?: string; description?: string },
) {
  const base = copy[kind];
  const title = overrides?.title?.trim() || base.title;
  const description = overrides?.description?.trim() || base.description;
  const image = {
    url: `${origin}/share/${kind}.png`,
    width: 1200,
    height: 630,
    alt: base.alt,
  };
  const { tags } = linky.preview({
    kind: "match",
    participants: [{ name: siteName }],
    url: origin,
    title,
    description,
    image,
  });

  // Unrecognized clients still get standard tags in the normal viewer.
  const metadata: Metadata = {
    title: `${title} · ${siteName}`,
    description,
    robots: { index: false, follow: false },
    referrer: "no-referrer",
    openGraph: {
      type: "website",
      siteName,
      title,
      description,
      images: [image],
    },
    twitter: {
      card: "summary_large_image",
      title,
      description,
      images: [image],
    },
  };

  return { metadata, html: toHtml(linkFreeTags(tags)) };
}

/**
 * Resolve a share preview using only the bill/trip name and formatted total.
 * Never exposes participant names, line items, or payment handles.
 * Falls back to generic copy on missing/invalid token, errors, or >1.5s timeout.
 */
export async function resolveSharePreview(
  kind: ShareKind,
  id: string,
  token?: string,
) {
  const trimmedToken = token?.trim();
  if (!trimmedToken || !/^\d+$/.test(id)) {
    return sharePreview(kind);
  }

  try {
    const endpoint = kind === "bill" ? "bills" : "tabs";
    const response = await fetch(`${API_BASE_URL}/api/${endpoint}/${id}`, {
      headers: { Authorization: `Bearer ${trimmedToken}` },
      cache: "no-store",
      signal: AbortSignal.timeout(1500),
    });
    if (!response.ok) return sharePreview(kind);

    if (kind === "bill") {
      const data = (await response.json()) as BillPreviewPayload;
      const name = cleanName(data.name) ?? copy.bill.title;
      const amount = validAmount(data.display_total) ?? validAmount(data.total);
      const currency = validCurrency(
        data.display_currency ?? data.currency_code,
      );
      const title =
        amount !== undefined
          ? `${name} (${formatMoney(amount, currency)})`
          : name;
      return sharePreview("bill", {
        title,
        description: copy.bill.description,
      });
    }

    const data = (await response.json()) as TabPreviewPayload;
    const name = cleanName(data.name) ?? copy.tab.title;
    const amount = validAmount(data.total_amount);
    const currency = validCurrency(data.display_currency);
    const title =
      amount !== undefined && amount > 0
        ? `${name} (${formatMoney(amount, currency)})`
        : name;
    return sharePreview("tab", {
      title,
      description: copy.tab.description,
    });
  } catch {
    return sharePreview(kind);
  }
}
