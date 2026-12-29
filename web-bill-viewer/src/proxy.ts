import { type NextRequest, NextResponse } from "next/server";
import { escapeHtml, resolveSharePreview } from "@/lib/share-preview";

export const config = { matcher: ["/b/:id", "/t/:id"] };

// Broad bot detection also matches browsers such as SogouMobileBrowser.
const unfurler =
  /\b(?:Discordbot|Slackbot|Twitterbot|facebookexternalhit|facebookcatalog|LinkedInBot|SkypeUriPreview|Applebot|redditbot|Googlebot|Bingbot|BingPreview|TelegramBot|LinkPreview|meta-externalagent|meta-externalfetcher|linkylib-check)\b|^WhatsApp\b/i;

export async function proxy(request: NextRequest) {
  const headers = {
    "Cache-Control": "private, no-store",
    "Referrer-Policy": "no-referrer",
    "X-Robots-Tag": "noindex, nofollow",
    Vary: "User-Agent",
  };

  // Skip the viewer entirely for unfurlers so private line items, participant
  // names, and payment handles are never serialized into unfurl responses.
  const agent = request.headers.get("user-agent") ?? "";
  if (!["GET", "HEAD"].includes(request.method) || !unfurler.test(agent)) {
    return NextResponse.next({ headers });
  }

  const kind = request.nextUrl.pathname.startsWith("/b/") ? "bill" : "tab";
  const id = request.nextUrl.pathname.split("/")[2] ?? "";
  const token = request.nextUrl.searchParams.get("t") ?? undefined;
  const { html, metadata } = await resolveSharePreview(kind, id, token);
  const title = escapeHtml(
    typeof metadata.title === "string" ? metadata.title : "Billington",
  );

  return new Response(
    request.method === "HEAD"
      ? null
      : `<!doctype html><html lang="en"><head><meta charset="utf-8"><title>${title}</title>\n${html}\n</head><body></body></html>`,
    { headers: { ...headers, "Content-Type": "text/html; charset=utf-8" } },
  );
}
