# Billington Web Viewer

Next.js 16 (App Router + Turbopack) web app for Billington's product page, shared bills (`/b/[id]`), and zero-roster multi-payer trips (`/t/[id]`).

## Development

```bash
npm install
NEXT_PUBLIC_API_URL=http://localhost:8080 npm run dev
```

Runs at `http://localhost:3100`.

## Checks

```bash
npm run lint     # Biome check
npm test         # Vitest unit tests
npm run build    # Production Next.js build
```

Production auto-deploys from `main` to `https://billingtonapp.vercel.app` (Root Directory: `web-bill-viewer`).
