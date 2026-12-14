# Billington Backend

Go API server for Billington, built with Gin and PostgreSQL via GORM.

## Architecture

```
cmd/bill-service/main.go     # Entrypoint, route registration, middleware
internal/
├── bill/                     # Bill CRUD
│   ├── handler.go            #   HTTP handlers
│   ├── service.go            #   Business logic
│   └── repository.go         #   Database queries
├── tab/                      # Tabs, members, settlements
│   ├── handler.go            #   Join, finalize, settlement endpoints
│   ├── service.go            #   Finalization logic, member management
│   └── repository.go         #   Tab queries with eager loading
pkg/
├── models/                   # GORM data models (Tab, Bill, TabMember, etc.)
├── database/postgres.go      # DB connection + checked schema startup
└── security/token.go         # Cryptographic token generation
```

Each module follows the **Handler → Service → Repository** pattern. Services define interfaces for testability. Repositories use GORM with eager loading via `Preload`.

## HTTP lifecycle and JSON limits

The API binary uses the shared `pkg/safehttp` lifecycle: 5s read-header, 20s
read, 50s write and 60s idle timeouts, with 32 KiB MaxHeaderBytes. SIGINT/SIGTERM
cancel request contexts; shutdown waits up to 25s and then closes connections.
Ordinary graceful shutdown exits successfully. Startup/migration modes and the
healthcheck-before-database CLI contract are unchanged. Server failure diagnostics
and recovery logs are finite and omit private request/panic/error text.

`TRUSTED_PROXY_CIDRS` is empty by default, trusting no proxy. Configure only verified
canonical network prefixes (at most 32 / 2 KiB); malformed or overly broad values
fail startup without echoing configuration. Only XFF is used; X-Real-IP and platform
headers are ignored. An unconfigured proxy can share a peer quota across users;
these source controls do not verify hosting topology.

JSON mutation routes share eight nonwaiting process slots, returning 503 and
`Retry-After: 1` when full. Decoder/admission rejection interrupts further body reads
and closes HTTP/1 connections; valid complete requests retain keep-alive. Reads and
health bypass admission. See the
[API resource policy](../docs/backend-api.md#http-resource-policy) for body, collection,
text, EOF and compatibility limits. The optional local measurement test runs with
`A1_MEASURE_OUTPUT=<absolute-file> go test -count=1 -tags=a1perf ./cmd/bill-service
-run '^TestA1JSONMeasurements$'`; it uses injected services, no provider/database
requests, three runs of 100 samples per path and a 75s retention observation.
Its largest path, a 50,000-assignment update, has a 10 ms p95 target. The ordinary
row guards that path without a clock: `TestMaxAssignmentUpdateAllocationBudget`
fails above 12 MiB or 4,000 allocations per request, which a buffered whole-document
decode or unsized command slices exceed. `go test -run '^$' -bench
'^BenchmarkMaxAssignmentUpdate$' ./cmd/bill-service` times the same request.

## Receipt admission and provider limits

`OCR_MAX_INFLIGHT` (default 2, accepts 1–8) bounds concurrent receipt parses with no
queue; an invalid value fails startup even without a provider key. One peer gets 10
admissions per rolling 60s, and multipart uploads are capped at 10 MiB in total.
Slots and peer quotas are per replica, not a durable account or dollar allowance.
See the [API contract](../docs/backend-api.md#post-apireceiptsparse),
[provider pool design](../docs/technical-overview.md#anthropic-claude-for-receipt-ocr) and
[local OCR proof procedure](../docs/backend-ocr-verification.md).

## Quick Start

```bash
# From the repository root, explicitly prepare backend/web dependencies and env examples:
./dev.sh setup --no-mobile
make -C backend up
curl --fail http://localhost:8080/health
```

## Development Commands

```bash
# From backend/ (Docker Compose subcommand required):
make up       # docker compose up --build: PostgreSQL + API
make down     # docker compose down: preserve data volumes
make logs     # Tail service logs
make test     # Default Go suite (go test -v -race ./...)
make dev      # Root dev.sh: full stack after explicit setup
```

Default Compose starts only PostgreSQL and the API. The existing default project
identity and `postgres_data` volume are unchanged. The Next.js viewer is the ordinary
local web client on 3100. The Go HTML service has been removed from the repository;
this source change does not alter hosting accounts or DNS.

The root [startup instructions](../README.md#quickstart) cover locked setup, toolchain
checks, simulator selection and exact ownership cleanup. Existing running services are
preserved; stopped containers are reused, so use `make up` for an intentional rebuild.
No normal command removes PostgreSQL data.

### Local test data reset

`make down` and dev-script cleanup preserve volumes. A destructive test reset requires
an explicitly selected `billington-test-*` or `billington-vv-*` project and a 16–80
character owner token. Before **any** deletion, every project container, network and
volume must have matching `com.docker.compose.project`, `io.billington.test-owner`
and `io.billington.test-data=synthetic` labels. Container mounts must use only those
owned volumes (or tmpfs); bind/foreign mounts reject the reset. At least one owned
volume is required. There is no bypass/force option for unconfirmed data.

```bash
make -C backend reset-test TEST_PROJECT=billington-test-<unique-suffix> TEST_OWNER=<owner-token>
```

Run that from the root only after inventorying/backing up the selected synthetic state.
Provision labels when creating the isolated fixture, as in [Appendix A](../VERIFICATION.md#appendix-a--isolated-local-stack-recipe).
The helper removes exact owned container/network IDs and rechecks volume metadata before
removal; data mounted by other containers is rejected by Docker. It never evaluates
local dotenv or selects the ordinary backend project. A failed partial reset remains
an error requiring inspection; it is not an invitation to use a broader reset.

Regression commands (root):

```bash
/bin/bash -n dev.sh
python3 scripts/test_local_workflow.py
# Requires a local immutable PostgreSQL image ID; creates/removes only owned fixtures:
python3 scripts/verify_local_lifecycle.py --postgres-image sha256:<local-image-id> --output .vv/local-lifecycle-<unique-run>
```

The stub suite never runs real acquisition, Docker, Flutter or simulator operations.
It includes real PTY/process-group checks for interactive quit, driver cancellation,
web failure, blocked probes and failed inventory. `scripts/dev_runtime.py` supplies
only bounded command execution and terminal handoff; `dev.sh` owns service policy.
If inventory remains unavailable after a partial start, follow the printed Compose
inspection instruction; cleanup does not guess an ID or stop the whole project.
The separate lifecycle harness executes the actual Makefile command through a fixture
CLI adapter, proves a real sentinel survives down/restart, then tests guarded reset
rejection and authorized deletion. It validates Compose quietly and lists only service/
volume names. See [original evidence](https://github.com/LLRHook/checksinmyhead/blob/86c3cab03e28938d360e05e3ee2630e9fe14e0bf/docs/reviews/2026-11-03-local-workflow.md)
and [review corrections](https://github.com/LLRHook/checksinmyhead/blob/86c3cab03e28938d360e05e3ee2630e9fe14e0bf/docs/reviews/2026-11-03-local-workflow-correction.md).

### Build toolchain

`go.mod` requires Go 1.27.4. Local commands may use `GOTOOLCHAIN=auto` to
select it. The service Dockerfile pins the official Go builder and supported
`gcr.io/distroless/static-debian13:nonroot` runtime by multi-platform digest.
The production build sets `CGO_ENABLED=0`; the runtime retains CA certificates
and timezone data without libc or OpenSSL. Test/tooling builds retain CGO for
race detection and SQLite. Builders use
`GOTOOLCHAIN=local` so a mismatched module requirement fails instead of downloading
another compiler. Update the module and builder pin together after checking
current security releases and image identities. `pkg/safehttp` and `internal/bill`
import `encoding/json/v2` and `encoding/json/jsontext`, which the pinned toolchain compiles by
default behind its `jsonv2` experiment; do not build with `GOEXPERIMENT=nojsonv2`,
and rerun the assignment decode tests when the toolchain pin changes.

Build from the `backend` context, for example from the repository root:

```bash
docker build --pull --no-cache --platform linux/amd64 -f backend/services/bill-service/Dockerfile -t billington-bill:validation backend
```

`.dockerignore` excludes local environment files, private-key files, generated
binaries/data and verification output; it retains source, test fixtures and
`.env.example`. Pass runtime credentials through the environment, never by copying
them into the image. These local builds do not establish the hosting platform's
architecture or deployment identity; see [verification](../VERIFICATION.md).

### Container liveness

The image executes as UID/GID **65532:65532**. The application binary and directories
remain root-owned and readable/executable. Containers can use a read-only root
filesystem with a writable `/tmp` tmpfs (mode 1777, UID/GID 65532).

The default command remains `./bill-service` (8080).
The binary also supports `--healthcheck`, dispatched before database setup.
It makes one GET to its fixed `127.0.0.1` `/health` address, requires HTTP 200
and the service's expected JSON status, limits the whole request to two seconds
and the body to 4096 bytes, rejects redirects, bypasses proxies, and exits 0/1
without printing responses or transport errors.

Docker's exec-form `HEALTHCHECK` calls that same binary every 30 seconds with a
three-second outer timeout, a ten-second start period and three retries. No
helper runtime packages are required. `/health` checks the live database and required
ledger prefix on each request, with a one-second deadline. Hosting health/readiness
configuration and operator-injected commit values require separate verification.
### Static runtime verification

CGO-disabled builds select Go's resolver and file-based user lookup instead of
libc/NSS. Production imports use PostgreSQL/pgx and Go TLS; SQLite is test-only.
The local harness below checks the actual service ELF/build information and
package inventory, then runs the image with read-only roots, owned `/tmp`, fresh
owned schemas and generated TLS/DNS fixtures. Its diagnostic executable is mounted
for verification and is absent from the production image.

After building the validation image above, set
`BILLINGTON_RUNTIME_TEST_POSTGRES_IMAGE` to an approved **local immutable PostgreSQL
fixture image ID**, then run from the repository root:

```bash
python3 scripts/verify_static_runtime.py \
  --bill-image billington-bill:validation \
  --postgres-image "$BILLINGTON_RUNTIME_TEST_POSTGRES_IMAGE" \
  --output ".vv/static-runtime-$(date +%s)"
```

Requires local Docker, Go, OpenSSL and Python 3; the harness adds no Python packages
or Go modules. It creates only labelled ephemeral containers/networks and
synthetic certificates, uses unique schemas (never public), removes its fixture
resources, and retains local evidence. It never connects to an existing database.
It verifies hosts/service/search/failed DNS lookup and bounded cancellation,
strict database trust/hostname rejection, public CA trust, timezone, actual startup
modes, one-query live readiness, authorized API reads, Docker health failure and
recovery during a paused database. Public HTTPS uses a host-resolved `example.com`
address injected into the fixture hosts file; the dedicated DNS fixture handles
synthetic names only. Failed controls stay failures; no selected test skips.
The fresh-ledger check requires the exact ordered current registry, versions1,2 and3;
missing or extra versions fail. Append any future registry version and its verifier
expectation in the same change. This does not relax any runtime timing budget.

Verify the base's official keyless signature before building; the harness itself
does not authenticate registry signatures or replace an unsuppressed image scan.
Actual hosting resolver/NSS settings, mounted credentials, platform and deployment
identity require separate evidence. Local success establishes no program-branch
deployment or production compatibility with unknown hosting settings.

## Participant identity behavior

Send `X-Billington-Identity-Version: 2` for scoped participant IDs and truthful review
projections. The [participant-reference contract](../docs/backend-api.md#participant-reference-contract)
defines references, claims, binding receipts, lock order and retry rules. The delivery
gate refuses a schema step under a serving revision below the warm-reader floor.

## PostgreSQL schema startup

Both maintained binaries apply/verify frozen 0001 and additive 0002/0003 before serving.
The SQL, catalog recognizers, ledger rules, legacy adoption and startup guard are described
in the [technical overview](../docs/technical-overview.md#immutable-postgresql-schema-and-readiness).

```bash
# Existing command: apply pending migrations, then serve
./bill-service
# Same binary, apply and exit without routes/provider initialization
./bill-service --migrate-only
# Verify the required schema/history without applying, then serve
./bill-service --schema-mode=verify
```

`--schema-mode` accepts only `apply` (default)
or `verify`; invalid flags/values/combinations fail with a generic error. Verify mode
requires an initialized ledger. `--migrate-only` requires apply mode. There is no
migration environment alias or separate binary. `--healthcheck` remains a separate,
silent loopback probe and cannot be combined with startup options.

Startup takes a schema advisory lock before reading the ledger, commits all pending work
in one transaction and fails closed on unknown or partial schemas, with no automatic retry.
It never fills or recalculates historical rows. Readiness is one live ledger query within
one second (HTTP 503 otherwise); rerun verify after out-of-band schema changes.

Before production adoption, separately verify the actual schema, backups and isolated
restore, hosting command/privileges and rollout bridge/drain of older uncooperative
writers. No production migration or predeploy configuration has been performed here.
Keep additive schema/ledger history on application rollback; never run a replay-ignorant
server once keyed clients are active. Database restore is a separate verified procedure.

## Environment Variables

| Variable | Default | Description |
|----------|---------|-------------|
| `DB_HOST` | `postgres` | PostgreSQL host |
| `DB_PORT` | `5432` | PostgreSQL port |
| `DB_NAME` | `billington_data` | Database name |
| `DB_USER` | `billington_admin` | Database user |
| `DB_PASSWORD` | `changeme` | Database password |
| `MINIMUM_SUPPORTED_APP_VERSION` | `2.0.3` | Lowest mobile version allowed to continue after the startup policy check (numeric `major.minor.patch`) |
| `APP_STORE_URL` | Billington App Store page | Store destination returned with the public version policy |

Currency creation, USD preview and display conversion use Frankfurter v2 with no API key.
See [currency ownership and wire contracts](../docs/backend-api.md#currency-quotes) and
[focused replay verification](../docs/backend-replay-verification.md).

The public `GET /api/app/version-policy` endpoint is consumed at app startup. Raise `MINIMUM_SUPPORTED_APP_VERSION` only after the corresponding update is available in the store, and use a three-part numeric version such as `2.1.0`. The app fails open if the endpoint times out or returns invalid data; the version check is a user-facing compatibility gate, not an authorization control. Version policy responses are sent with `Cache-Control: no-store`.

Request logs intentionally omit query strings because share and member bearer tokens may appear in them. Do not change the request logger to include `RequestURI`, `RawQuery`, or Gin's default `Path` field.

SQL logs omit query text, bind values and driver messages at every log level, including startup failures. They retain only elapsed time, row counts, allowlisted operation/table/error categories and known SQLSTATE codes; unknown values become `unknown`. `DB_SLOW_QUERY_MS` sets the slow threshold (default 500 ms); invalid or overflowing values use that default with a fixed warning that omits the supplied value. The missing-database-env guard remains static. API request-error logs use the same finite error categories without printing the original error; typed errors remain available for status decisions. Unrelated provider logging remains outside this database-error policy.

## Testing

```bash
go test -race ./...
# Explicit loopback billington_test fixture, owned random schemas; see VERIFICATION.md:
go test -race -timeout=20m -tags=integration ./cmd/bill-service ./internal/bill ./internal/tab ./pkg/database ./migrations ./internal/startup ./internal/readiness ./internal/testpostgres
```

The default suite combines mocks and SQLite fixtures. The explicit PostgreSQL layer
uses one strict shared harness and the real runner for current schemas, with a separate
frozen SQL fixture for legacy adoption. Missing/unsafe DSNs fail instead of skipping.
It covers migration history/definitions, observed lock waits, rollback/commit failure,
interruption/retry, binary startup modes and bounded live health, alongside existing
authorization/money tests. Atomic lifecycle coverage adds concurrent/lost-response and paid
snapshot retries, insertion/update/deferred-commit rollback, both arrival orders and rollback
for attached/membership/settings writers, current authority, exact share IDs and paid economic
protection. Local query/latency tests use 100 samples per run across three runs, reporting
misses separately. See [lifecycle evidence](https://github.com/LLRHook/checksinmyhead/blob/86c3cab03e28938d360e05e3ee2630e9fe14e0bf/docs/reviews/2026-11-03-atomic-lifecycle.md)
and [mutation contracts](../docs/backend-api.md#receipt-and-tab-mutation-policy).
Synthetic test-only pending versions are never embedded in
the production registry. No whole-product V&V pass is implied.

## Production and history

Production is the Render service at `https://billington-api.onrender.com`; `GET /health`
reports the deployed commit. Publication is owned by the
[managed delivery gate](../ops/ci/README.md); this README gives no manual deploy command.
Railway was tried and abandoned in 2026; [roadmap.md](roadmap.md) is a labeled historical
record, not operating instructions.

Database vendor, backups and alerting are unverified (`FEAT-1793644501`).

## API Documentation

See [docs/backend-api.md](../docs/backend-api.md) for the full endpoint reference.

## PostgreSQL verification retention

Required by VERIFICATION.md Stage 2; these proof obligations are unchanged.

Retain migration/catalog/history/locks/startup/health, all lifecycle/authorization/money
cases: both writer orders, concurrent/lost-response/paid retries, insert/update/deferred
COMMIT rollback, current authority, stable share IDs/paid economics/claim priority and
legacy containment. Preserve HTTP/mobile full/partial/zero/discount/custom-tip/history
([bridge](https://github.com/LLRHook/checksinmyhead/blob/86c3cab03e28938d360e05e3ee2630e9fe14e0bf/docs/reviews/2026-11-03-client-v1-bridge.md)). Keep three runs of 100 samples at
10 bills/8 people, 100 bills/10,000 shares, paid/attachment and 500 items/5,000 assignments.
Separate misses/transaction control; compare raw IDs/children/money/quotes/flags/times
via PG lock waits/channels ([lifecycle](https://github.com/LLRHook/checksinmyhead/blob/86c3cab03e28938d360e05e3ee2630e9fe14e0bf/docs/reviews/2026-11-03-atomic-lifecycle.md)).

Registry1,2,3: retain rows/columns/PK/FK actions and ledger1/2 bytes. Test structural
backfill/legacy defaults, NULL-safe scoped groups, sequence/default/ownership, strict
prefixes/future drift, rollback/cancel/apply locks and old prefix1/2 startup/verify/reads.
Retain old warm-reader failures/old-writer gates. Prove current
API on the same observed warm PID/pool1 through owned additive columns/suffix4;
health reads only ledger; verify checks catalogs. Restore1,2,3/data. Test
ready2 reference authority/revision/receipts, persisted response2, same-label denial/
confirmed-owner success, rename-stable cents, explicit unavailable net and raw legacy
snapshots. Interim nonnumerical: exclude exactly four measured parents; numerical/runtime RED.
[Journey](../mobile/test/live/README.md) is scoped.
Default apply serves; `--migrate-only` applies/exits; `--schema-mode=verify` verifies/serves.
Health: one ledger query; rerun verify after external DDL. No payer backfill. Use owned
schemas/overlays; retain additive schema/ledger on rollback. Production footprint/
backup/restore/predeploy/drain/rollout need [proof](#postgresql-schema-startup).
[PgSleep](https://github.com/LLRHook/checksinmyhead/blob/86c3cab03e28938d360e05e3ee2630e9fe14e0bf/docs/reviews/2026-11-09-migration-deadline.md) ran; no integrated proof.
[Scoped](https://github.com/LLRHook/checksinmyhead/blob/86c3cab03e28938d360e05e3ee2630e9fe14e0bf/docs/reviews/2026-11-06-assignment-snapshot.md)
