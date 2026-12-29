import { VERSION } from "linkylib";
import { unstable_doesMiddlewareMatch } from "next/experimental/testing/server";
import { NextRequest } from "next/server";
import { afterEach, describe, expect, it, vi } from "vitest";
import { metadata as billMetadata } from "@/app/b/[id]/page";
import { GET } from "@/app/share/[image]/route";
import { metadata as tabMetadata } from "@/app/t/[id]/page";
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
  (app) => {
    const response = proxy(
      request("/t/1?t=fixture", `Mozilla/5.0 Mobile Safari/605.1 ${app}`),
    );
    expect(response.headers.get("x-middleware-next")).toBe("1");
  },
);

describe.each([
  ["b", "bill", "A bill to split", billMetadata],
  ["t", "tab", "Your group tab", tabMetadata],
] as const)("%s share previews", (route, kind, title, metadata) => {
  const image = `https://billingtonapp.vercel.app/share/${kind}.png`;
  const path = `/${route}/81277?t=fixture_secret&name=PrivateDinner`;

  it("serves Linkylib's card and standard tags in the initial head without a lookup", async () => {
    vi.stubGlobal("fetch", vi.fn());
    const response = proxy(request(path, "Discordbot/2.0"));
    expect(response.status).toBe(200);
    expect(response.headers.get("content-type")).toContain("text/html");
    expect(response.headers.get("cache-control")).toContain("no-store");
    expect(response.headers.get("referrer-policy")).toBe("no-referrer");
    expect(response.headers.get("vary")).toContain("User-Agent");
    const html = await response.text();
    const head = html.split("</head>")[0];
    expect(head).toContain(`property="og:title" content="${title}"`);
    expect(head).toContain(`property="og:image" content="${image}"`);
    expect(head).toContain('name="twitter:card" content="summary_large_image"');
    expect(head).toContain('name="theme-color" content="#328983"');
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
      accent_color: 0x328983,
      components: [
        { content: "**Billington**" },
        { content: `### ${title}` },
        { content: metadata.description },
        {
          type: 12,
          items: [{ media: { url: image }, description: expect.any(String) }],
        },
      ],
    });
    expect(fetch).not.toHaveBeenCalled();
  });

  it("gives unfurlers the same output with any or no credentials", async () => {
    const sample = await proxy(request(path, "Discordbot")).text();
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
      const anonymous = proxy(request(`/${route}/9`, agent));
      expect(await anonymous.text(), agent).toBe(sample);
    }
    expect(await proxy(request(path, "Discordbot", "HEAD")).text()).toBe("");
  });

  it("leaves viewer navigation intact with generic fallback metadata", () => {
    const original = request(path, "Mozilla/5.0 Mobile Safari/605.1");
    const response = proxy(original);
    expect(response.headers.get("x-middleware-next")).toBe("1");
    expect(response.headers.has("location")).toBe(false);
    expect(response.headers.get("cache-control")).toContain("no-store");
    expect(original.nextUrl.searchParams.get("t")).toBe("fixture_secret");
    expect(metadata.openGraph).toMatchObject({
      title,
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
});
