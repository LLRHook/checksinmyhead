import { VERSION } from "linkylib";
import { unstable_doesMiddlewareMatch } from "next/experimental/testing/server";
import { NextRequest } from "next/server";
import { afterEach, describe, expect, it, vi } from "vitest";
import { generateMetadata as generateBillMetadata } from "@/app/b/[id]/page";
import { GET } from "@/app/share/[image]/route";
import { generateMetadata as generateTabMetadata } from "@/app/t/[id]/page";
import { resolveSharePreview } from "@/lib/share-preview";
import { config, proxy } from "@/proxy";

function request(path: string, agent: string, method = "GET") {
  return new NextRequest(new URL(path, "https://viewer.example"), {
    method,
    headers: { "user-agent": agent, "x-forwarded-host": "untrusted.example" },
  });
}

afterEach(() => {
  vi.unstubAllGlobals();
});

it("only intercepts viewer routes, never the preview images", () => {
  const matches = (url: string) =>
    unstable_doesMiddlewareMatch({ config, url });
  expect(matches("/b/1?t=fixture")).toBe(true);
  expect(matches("/t/2?t=fixture")).toBe(true);
  expect(matches("/share/bill.png")).toBe(false);
  expect(matches("/share/tab.png")).toBe(false);
  expect(matches("/privacy")).toBe(false);
});

it.each(["SogouMobileBrowser", "YandexBrowser", "Tumblr/1.0", "WhatsApp/2.0"])(
  "keeps the viewer available in a mobile browser with %s in its user agent",
  async (app) => {
    const response = await proxy(
      request("/t/1?t=fixture", `Mozilla/5.0 Mobile Safari/605.1 ${app}`),
    );
    expect(response.headers.get("x-middleware-next")).toBe("1");
  },
);

describe.each([
  [
    "b",
    "bill",
    "A bill to split",
    "Open the receipt and tap what you had. No account needed.",
    generateBillMetadata,
  ],
  [
    "t",
    "tab",
    "A group trip",
    "Open the trip to add receipts or see who owes what.",
    generateTabMetadata,
  ],
] as const)(
  "%s share previews",
  (route, kind, fallbackTitle, description, generateMetadata) => {
    const image = `https://billingtonapp.vercel.app/share/${kind}.png`;
    const path = `/${route}/81277?t=fixture_secret&name=PrivateDinner`;

    it("falls back to generic Linkylib tags when no valid token response is available", async () => {
      vi.stubGlobal(
        "fetch",
        vi.fn().mockResolvedValue(new Response(null, { status: 403 })),
      );
      const response = await proxy(request(path, "Discordbot/2.0"));
      expect(response.status).toBe(200);
      expect(response.headers.get("content-type")).toContain("text/html");
      expect(response.headers.get("cache-control")).toContain("no-store");
      expect(response.headers.get("referrer-policy")).toBe("no-referrer");
      expect(response.headers.get("vary")).toContain("User-Agent");
      const html = await response.text();
      const head = html.split("</head>")[0];
      expect(head).toContain(`property="og:title" content="${fallbackTitle}"`);
      expect(head).toContain(`property="og:image" content="${image}"`);
      expect(head).toContain(
        'name="twitter:card" content="summary_large_image"',
      );
      expect(head).toContain('name="theme-color" content="#2B7A75"');
      expect(html).not.toMatch(
        /81277|fixture_secret|PrivateDinner|example|og:url|canonical|Match result|\?t=/i,
      );
      const script =
        head.match(
          /<script id="discord:component-embed" type="application\/json">(.+?)<\/script>/,
        )?.[1] ?? "";
      expect(Buffer.byteLength(script)).toBeLessThanOrEqual(3000);
      const { component } = JSON.parse(script);
      expect(component).toMatchObject({
        type: 17,
        accent_color: 0x2b7a75,
        components: [
          { content: "**Billington**" },
          { content: `### ${fallbackTitle}` },
          { content: description },
          {
            type: 12,
            items: [{ media: { url: image }, description: expect.any(String) }],
          },
        ],
      });
    });

    it("gives unfurlers the same fallback output with missing credentials without calling fetch", async () => {
      const fetchMock = vi.fn();
      vi.stubGlobal("fetch", fetchMock);
      const sample = await (
        await proxy(request(`/${route}/9`, "Discordbot"))
      ).text();
      for (const agent of [
        "Slackbot-LinkExpanding",
        "WhatsApp/2.0",
        "Twitterbot",
        "Applebot",
        "meta-externalagent/1.1",
        "facebookexternalhit",
        "TelegramBot",
        "LinkedInBot",
        `linkylib-check/${VERSION}`,
      ]) {
        const anonymous = await proxy(request(`/${route}/9`, agent));
        expect(await anonymous.text(), agent).toBe(sample);
      }
      expect(
        await (
          await proxy(request(`/${route}/9`, "Discordbot", "HEAD"))
        ).text(),
      ).toBe("");
      expect(fetchMock).not.toHaveBeenCalled();
    });

    it("leaves viewer navigation intact with fallback metadata on invalid token", async () => {
      vi.stubGlobal("fetch", vi.fn().mockRejectedValue(new Error("timeout")));
      const original = request(path, "Mozilla/5.0 Mobile Safari/605.1");
      const response = await proxy(original);
      expect(response.headers.get("x-middleware-next")).toBe("1");
      expect(response.headers.has("location")).toBe(false);
      expect(response.headers.get("cache-control")).toContain("no-store");
      expect(original.nextUrl.searchParams.get("t")).toBe("fixture_secret");
      const metadata = await generateMetadata({
        params: Promise.resolve({ id: "81277" }),
        searchParams: Promise.resolve({ t: "fixture_secret" }),
      });
      expect(metadata.openGraph).toMatchObject({
        title: fallbackTitle,
        images: [{ url: image }],
      });
      expect(metadata.robots).toEqual({ index: false, follow: false });
      expect(metadata.referrer).toBe("no-referrer");
    });

    it("renders a public 1200 × 630 PNG under 600 KB offline", async () => {
      // Let the renderer load its bundled WASM directly, with no network.
      vi.stubGlobal("fetch", undefined);
      const response = await GET(request(`/share/${kind}.png`, "Discordbot"), {
        params: Promise.resolve({ image: `${kind}.png` }),
      });
      const png = Buffer.from(await response.arrayBuffer());
      expect(response.headers.get("content-type")).toBe("image/png");
      expect(png.subarray(1, 4).toString()).toBe("PNG");
      expect(png.readUInt32BE(16)).toBe(1200);
      expect(png.readUInt32BE(20)).toBe(630);
      expect(png.length).toBeLessThan(600000);
    });
  },
);

describe("dynamic share preview resolution", () => {
  it("shows bill name and formatted total while hiding participant names, items, and handles", async () => {
    vi.stubGlobal(
      "fetch",
      vi.fn().mockResolvedValue(
        new Response(
          JSON.stringify({
            name: "Patsy's",
            total: 167.86,
            display_total: 167.86,
            currency_code: "USD",
            display_currency: "USD",
            items: [{ name: "Secret Wagyu Steak", price: 120 }],
            person_shares: [{ person_name: "Alice" }, { person_name: "Bob" }],
            payment_methods: [{ name: "Venmo", identifier: "@alice-private" }],
          }),
          { status: 200, headers: { "Content-Type": "application/json" } },
        ),
      ),
    );

    const response = await proxy(
      request("/b/37?t=valid_tok", "Discordbot/2.0"),
    );
    const html = await response.text();
    expect(html).toContain("<title>Patsy&#39;s ($167.86) · Billington</title>");
    expect(html).toContain("Patsy&#39;s ($167.86)");
    expect(html).not.toMatch(
      /Alice|Bob|Secret Wagyu Steak|@alice-private|valid_tok/i,
    );
  });

  it("shows trip name and formatted total when total_amount > 0, or name only when 0", async () => {
    const fetchMock = vi
      .fn()
      .mockResolvedValueOnce(
        new Response(
          JSON.stringify({
            name: "Japan Trip",
            total_amount: 240,
            display_currency: "USD",
            bills: [{ name: "Ramen", paid_by_name: "Carlos" }],
            net_balances: [{ from: "Alice", to: "Carlos", amount: 50 }],
          }),
          { status: 200, headers: { "Content-Type": "application/json" } },
        ),
      )
      .mockResolvedValueOnce(
        new Response(
          JSON.stringify({
            name: "Empty Weekend",
            total_amount: 0,
            display_currency: "USD",
          }),
          { status: 200, headers: { "Content-Type": "application/json" } },
        ),
      );
    vi.stubGlobal("fetch", fetchMock);

    const filled = await resolveSharePreview("tab", "22", "tok123");
    expect(filled.metadata.title).toBe("Japan Trip ($240.00) · Billington");
    expect(filled.html).not.toMatch(/Carlos|Alice|Ramen|tok123/i);

    const empty = await resolveSharePreview("tab", "23", "tok123");
    expect(empty.metadata.title).toBe("Empty Weekend · Billington");
  });

  it("rejects non-numeric IDs without calling fetch", async () => {
    const fetchMock = vi.fn();
    vi.stubGlobal("fetch", fetchMock);
    const preview = await resolveSharePreview("bill", "not-an-id", "tok123");
    expect(preview.metadata.title).toBe("A bill to split · Billington");
    expect(fetchMock).not.toHaveBeenCalled();
  });

  it("falls back cleanly when the preview fetch times out or throws", async () => {
    vi.stubGlobal(
      "fetch",
      vi.fn().mockRejectedValue(new DOMException("Aborted", "TimeoutError")),
    );
    const preview = await resolveSharePreview("bill", "37", "tok123");
    expect(preview.metadata.title).toBe("A bill to split · Billington");
  });
});
