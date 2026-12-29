This is a [Next.js](https://nextjs.org) project bootstrapped with [`create-next-app`](https://nextjs.org/docs/app/api-reference/cli/create-next-app).

## Getting Started

First, run the development server:

```bash
npm run dev
# or
yarn dev
# or
pnpm dev
# or
bun dev
```

Open [http://localhost:3000](http://localhost:3000) with your browser to see the result.

You can start editing the page by modifying `app/page.tsx`. The page auto-updates as you edit the file.

This project uses [`next/font`](https://nextjs.org/docs/app/building-your-application/optimizing/fonts) to automatically optimize and load [Geist](https://vercel.com/font), a new font family for Vercel.

## Learn More

To learn more about Next.js, take a look at the following resources:

- [Next.js Documentation](https://nextjs.org/docs) - learn about Next.js features and API.
- [Learn Next.js](https://nextjs.org/learn) - an interactive Next.js tutorial.

You can check out [the Next.js GitHub repository](https://github.com/vercel/next.js) - your feedback and contributions are welcome!

## Deploy on Vercel

The easiest way to deploy your Next.js app is to use the [Vercel Platform](https://vercel.com/new?utm_medium=default-template&filter=next.js&utm_source=create-next-app&utm_campaign=create-next-app-readme) from the creators of Next.js.

Check out our [Next.js deployment documentation](https://nextjs.org/docs/app/building-your-application/deploying) for more details.

## Bill and tab link previews

The app still shares the original bill or tab link. Anyone receiving that URL,
including a chat service or unfurler, gets its bearer credential and may have
write access. Treat the URL as private. Never paste one into a preview checker,
log, analytics event or test.

Recognized crawlers get a small HTML response before the viewer loads any bill
or tab. Other clients get the normal viewer with generic metadata. The existing
credential checks still control access to the underlying data. The preview builder
takes only `bill` or `tab`. The images at `/share/bill.png` and `/share/tab.png`
are generated at build time for the default Billington web origin.

[Linkylib 0.1.0](https://github.com/LLRHook/linkylib/tree/a33901cf4bf83129537abb36afbbdd3a47804696)
is pinned by GitHub archive and lockfile integrity. The archive lacks a compiled
distribution, so TypeScript and Vitest map the package to its public source
entry and Next transpiles it. The CLI is unavailable in this archive.

Only the match preset exists in this version. The adapter supplies generic copy,
removes the sports link and omits canonical and `og:url` tags so they cannot
redirect taps away from the original link. Linkylib flags missing `og:url`
for WhatsApp and LinkedIn, which may show reduced previews. A future release
with a generic, link-free preset and compiled package can replace this adapter
and the source aliases.

Run `npm test` for synthetic crawler requests, fallback metadata and PNG checks.
No chat account, live invitation or message is needed.
