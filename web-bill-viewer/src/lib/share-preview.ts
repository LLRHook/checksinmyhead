import { createLinky, type Tag, toHtml } from "linkylib";
import type { Metadata } from "next";

const origin = "https://billingtonapp.vercel.app";
const siteName = "Billington";
const linky = createLinky({
  siteName,
  locale: "en-US",
  accentColor: "#328983",
  canonical: false,
});

const copy = {
  bill: {
    title: "A bill to split",
    description: "Open the receipt and see your share. No account needed.",
    alt: "Billington • Split the check. A receipt with a gold check mark.",
  },
  tab: {
    title: "Your group tab",
    description: "See shared expenses and who owes what, all in one place.",
    alt: "Billington • One tab for the group. A stack of shared receipts.",
  },
};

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

// Deliberately accept only a route kind. No request URL, ID or private record
// can become part of a preview, even when the link grants write access.
export function sharePreview(kind: keyof typeof copy) {
  const { title, description, alt } = copy[kind];
  const image = {
    url: `${origin}/share/${kind}.png`,
    width: 1200,
    height: 630,
    alt,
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
