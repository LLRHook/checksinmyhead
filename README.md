# Billington

**Privacy-first bill splitting for group trips** — [Demo](https://youtube.com/shorts/T1GHR6JgOX8?feature=share) | [Website](https://billingtonapp.vercel.app/)

Billington lets groups split bills, track expenses, and settle up — all without creating accounts. Share a link, add bills, and see who owes what.

## Architecture

```
┌─────────────────┐     ┌─────────────────┐
│   Flutter App   │     │  Next.js Viewer  │
│   (iOS mobile)  │     │  (web client)    │
└────────┬────────┘     └────────┬────────┘
         │                       │
         └───────────┬───────────┘
                     │
          ┌──────────▼──────────┐
          │   Go API (Gin)      │
          │   port 8080         │
          └──────────┬──────────┘
                     │
          ┌──────────▼──────────┐
          │   PostgreSQL 17     │
          └─────────────────────┘
```

## Quickstart

```bash
# One command — starts backend, web viewer, and iOS simulator
./dev.sh
```

Or start each service manually:

```bash
# Terminal 1: Backend
cd backend
cp .env.example .env
docker-compose up --build

# Terminal 2: Web viewer
cd web-bill-viewer
echo "NEXT_PUBLIC_API_URL=http://localhost:8080" > .env.local
npm install && npm run dev

# Terminal 3: Flutter
cd mobile
flutter run -d simulator
```

## Project Structure

```
billington/
├── backend/                  # Go API server
│   ├── cmd/bill-service/     # Main entrypoint
│   ├── internal/             # Business logic (bill, tab, receipt, currency, exchange)
│   │   ├── bill/             #   Bill CRUD (handler/service/repo)
│   │   ├── receipt/          #   Receipt OCR via Anthropic Claude API
│   │   ├── exchange/         #   Unified Frankfurter v2 + open.er-api rate client
│   │   ├── tab/              #   Zero-roster multi-payer trips & settlements
│   ├── pkg/                  # Shared packages
│   │   ├── models/           #   GORM data models
│   │   ├── database/         #   PostgreSQL connection
│   │   └── security/         #   Token generation
│   ├── docker-compose.yml    # PostgreSQL + bill-service
│   └── Makefile
├── web-bill-viewer/          # Next.js web client & product site
│   ├── src/app/              # App Router pages
│   │   ├── page.tsx          #   Product page (/) with interactive receipt demo
│   │   ├── b/[id]/           #   Bill viewer (/b/:id?t=token)
│   │   ├── t/[id]/           #   Tab viewer (/t/:id?t=token)
│   │   └── privacy/          #   Public privacy policy (/privacy)
│   ├── src/components/       # React components
│   └── src/lib/api.ts        # API client + types
├── mobile/                   # Flutter iOS app
│   └── lib/                  # Dart source
├── docs/                     # Project documentation
│   ├── technical-overview.md
│   ├── backend-api.md
│   └── privacy.md
├── dev.sh                    # Full-stack dev startup
└── README.md
```

## Core Concepts

### Trips (Tabs)
A Trip is a zero-roster group expense link (e.g. "Kyoto & Alps"). Anyone with the link can add receipts or flat expenses (e.g. Ubers with `÷N` spots), tap what they had, and view simplified or direct settlements with recorded payments.

### Access Tokens & Retention
No accounts needed. Each shared bill or trip gets an opaque bearer access token embedded in its share link, and records auto-delete 60 days after last activity.

## Testing

```bash
# Backend (Go)
cd backend && go test -v -race ./internal/... ./pkg/...

# Web viewer (Vitest)
cd web-bill-viewer && npm test

# Flutter
cd mobile && flutter test
```

## Tech Stack

| Layer | Technology | Purpose |
|-------|-----------|---------|
| Mobile | Flutter / Dart | iOS app with Drift DB, Provider state |
| Web | Next.js 16 / React 19 | Server-rendered bill & tab viewer |
| API | Go / Gin | REST API with layered architecture |
| Database | PostgreSQL 17 | Primary data store via GORM |
| AI/OCR | Anthropic Claude | Receipt scanning via Messages API |
| Infra | Docker Compose | Local development environment |

## Roadmap

- [x] Foundation — Go API, PostgreSQL, Bill CRUD
- [x] Bill Sharing — Web viewer, Venmo deep links
- [x] Tabs & Group Trips — Multi-bill tabs, per-person totals
- [x] Receipt Scanning — Selected receipt images parsed through Anthropic Claude
- [x] Finalization — Settlements, paid tracking
- [x] Account-less Collaboration — Anonymous member tokens
- [x] Documentation & Testing — Tests, docs, dev script
- [x] Receipt OCR — Anthropic Claude API for receipt scanning
- [x] Production Deployment — Google Cloud Run API + Vercel web viewer

## Documentation

- [Technical Overview](docs/technical-overview.md) — Architecture, data models, design decisions
- [Backend API Reference](docs/backend-api.md) — Full endpoint documentation
- [Privacy](docs/privacy.md) — What Billington stores and sends to service providers
- [Contributing](docs/contribution.md) — Development guidelines

## License

GNU GPL — see [LICENSE](LICENSE).
