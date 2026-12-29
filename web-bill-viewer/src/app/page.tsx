import Link from "next/link";
import { FaApple } from "react-icons/fa6";
import BillyMark from "@/components/BillyMark";
import BrandLogo from "@/components/BrandLogo";
import HomeHeroActions from "@/components/HomeHeroActions";
import ReceiptDemo from "@/components/ReceiptDemo";

const APP_STORE_URL = "https://apps.apple.com/app/id6746379502";
const GITHUB_URL = "https://github.com/dhaliwalg/checksinmyhead";

const STEPS = [
  {
    code: "[01]",
    title: "Snap or start a link",
    body: "Scan a dinner receipt on iOS or open a shared trip link right in the browser. Zero upfront rosters, zero accounts.",
  },
  {
    code: "[02]",
    title: "Tap spots & ÷N Ubers",
    body: "Friends tap what they had. Split shared fries or an airport Uber across ÷N spots, even before everyone responds.",
  },
  {
    code: "[03]",
    title: "Settle & auto-delete",
    body: "Simplified ↔ Direct shows the exact math with Venmo/Zelle handles. Shared links wipe after 60 idle days or 1 tap.",
  },
];

export default function HomePage() {
  return (
    <div className="min-h-screen bg-[var(--secondary)] text-[var(--accent)] dark:bg-[var(--dark-bg)] dark:text-white">
      <header className="sticky top-0 z-40 border-b-[1.5px] border-[var(--border-light)] bg-[var(--secondary)]/95 backdrop-blur dark:border-[var(--border-dark)] dark:bg-[var(--dark-bg)]/95">
        <div className="mx-auto flex max-w-5xl items-center justify-between px-5 py-3.5">
          <BrandLogo />

          <nav className="flex items-center gap-4 text-xs font-mono sm:gap-5">
            <a
              href="#how"
              className="hidden text-[var(--text-secondary)] hover:text-[var(--accent)] dark:hover:text-white sm:inline"
            >
              How it works
            </a>
            <a
              href="#privacy"
              className="hidden text-[var(--text-secondary)] hover:text-[var(--accent)] dark:hover:text-white sm:inline"
            >
              Privacy
            </a>
            <a
              href={GITHUB_URL}
              target="_blank"
              rel="noopener noreferrer"
              className="hidden text-[var(--text-secondary)] hover:text-[var(--accent)] dark:hover:text-white sm:inline"
            >
              GitHub
            </a>
            <a
              href={APP_STORE_URL}
              target="_blank"
              rel="noopener noreferrer"
              className="pixel-btn inline-flex items-center gap-1.5 rounded-md bg-[var(--primary)] px-3.5 py-2 text-xs font-bold text-white"
            >
              <FaApple size={13} />
              Get iOS App
            </a>
          </nav>
        </div>
      </header>

      <main>
        <section className="pixel-dot-bg border-b-[1.5px] border-[var(--border-light)] dark:border-[var(--border-dark)]">
          <div className="mx-auto grid max-w-5xl grid-cols-1 items-center gap-12 px-5 py-12 sm:py-16 lg:grid-cols-12 lg:gap-10">
            <div className="lg:col-span-7">
              <div className="inline-flex items-center gap-2 rounded border border-[var(--border-light)] bg-[var(--card-bg-light)] px-2.5 py-1 font-mono text-[11px] font-bold uppercase tracking-[0.14em] text-[var(--primary)] dark:border-[var(--border-dark)] dark:bg-[var(--card-bg-dark)]">
                <BillyMark size={14} />
                iOS + Web · No Accounts · Free
              </div>

              <h1 className="mt-5 text-4xl font-bold tracking-tight text-[var(--accent)] dark:text-white sm:text-5xl lg:text-6xl leading-[1.05]">
                Split the check.
                <br />
                Skip the signup.
              </h1>

              <p className="mt-4 max-w-lg text-base leading-relaxed text-[var(--text-secondary)] sm:text-lg">
                Scan a dinner receipt or drop a trip link in the chat. Friends
                tap what they had in Safari or Chrome — no app download, no
                accounts, no surprise math.
              </p>

              <HomeHeroActions />

              <div className="mt-8 flex flex-wrap gap-x-5 gap-y-2 border-t-[1.5px] border-dashed border-[var(--border-light)] pt-4 font-mono text-[11px] font-bold uppercase tracking-wider text-[var(--text-secondary)] dark:border-[var(--border-dark)]">
                <span>0 Accounts</span>
                <span>160+ Currencies</span>
                <span>Tax-Incl. Safe</span>
                <span>60-Day Auto-Delete</span>
              </div>
            </div>

            <div className="lg:col-span-5">
              <ReceiptDemo />
            </div>
          </div>
        </section>

        <section id="how" className="mx-auto max-w-5xl px-5 py-14 sm:py-18">
          <div className="mb-8 max-w-xl">
            <p className="font-mono text-xs font-bold uppercase tracking-[0.18em] text-[var(--primary)]">
              [HOW IT WORKS]
            </p>
            <h2 className="mt-2 text-2xl font-bold tracking-tight sm:text-3xl">
              In and out in 15 seconds.
            </h2>
          </div>

          <div className="grid grid-cols-1 gap-5 md:grid-cols-3">
            {STEPS.map((step) => (
              <div key={step.code} className="pixel-card rounded-lg p-5">
                <span className="font-mono text-xs font-bold text-[var(--accent-warm)]">
                  {step.code}
                </span>
                <h3 className="mt-2.5 text-base font-bold text-[var(--accent)] dark:text-white">
                  {step.title}
                </h3>
                <p className="mt-2 text-sm leading-relaxed text-[var(--text-secondary)]">
                  {step.body}
                </p>
              </div>
            ))}
          </div>
        </section>

        <section id="privacy" className="mx-auto max-w-5xl px-5 pb-16 sm:pb-20">
          <div className="pixel-card rounded-lg p-6 sm:p-8">
            <div className="flex flex-col gap-3 sm:flex-row sm:items-end sm:justify-between pb-5 border-b-[1.5px] border-dashed border-[var(--border-light)] dark:border-[var(--border-dark)]">
              <div>
                <p className="font-mono text-xs font-bold uppercase tracking-[0.18em] text-[var(--primary)]">
                  [PRIVACY SPEC]
                </p>
                <h2 className="mt-1.5 text-2xl font-bold tracking-tight sm:text-3xl">
                  Local by default. Temporary when shared.
                </h2>
              </div>
              <Link
                href="/privacy"
                className="font-mono text-xs font-bold text-[var(--primary-dark)] underline underline-offset-4 dark:text-[var(--primary-light)]"
              >
                Full Privacy Policy →
              </Link>
            </div>

            <div className="mt-6 grid grid-cols-1 gap-5 md:grid-cols-2">
              <div className="rounded border border-[var(--border-light)] bg-[var(--secondary)] p-5 dark:border-[var(--border-dark)] dark:bg-white/5">
                <h3 className="font-mono text-xs font-bold uppercase tracking-wider text-[var(--accent)] dark:text-white">
                  On your device
                </h3>
                <ul className="mt-3 space-y-2 text-sm text-[var(--text-secondary)]">
                  <li>· No accounts, emails, or passwords</li>
                  <li>· Past bill history and saved friends</li>
                  <li>· Offline receipt scans auto-delete post-parse</li>
                </ul>
              </div>
              <div className="rounded border border-[var(--border-light)] bg-[var(--secondary)] p-5 dark:border-[var(--border-dark)] dark:bg-white/5">
                <h3 className="font-mono text-xs font-bold uppercase tracking-wider text-[var(--accent)] dark:text-white">
                  Shared links
                </h3>
                <ul className="mt-3 space-y-2 text-sm text-[var(--text-secondary)]">
                  <li>· Auto-delete 60 days after last activity</li>
                  <li>· 1-tap permanent delete on bills and trips</li>
                  <li>· Receipt photos are never stored in our database</li>
                </ul>
              </div>
            </div>
          </div>
        </section>
      </main>

      <footer className="border-t-[1.5px] border-[var(--border-light)] dark:border-[var(--border-dark)]">
        <div className="mx-auto flex max-w-5xl flex-col gap-3 px-5 py-7 font-mono text-xs text-[var(--text-secondary)] sm:flex-row sm:items-center sm:justify-between">
          <p>Billington · GPL-3.0 · Built for dinner tables &amp; trips.</p>
          <div className="flex flex-wrap items-center gap-5">
            <Link
              href="/privacy"
              className="hover:text-[var(--accent)] dark:hover:text-white"
            >
              Privacy
            </Link>
            <a
              href={GITHUB_URL}
              target="_blank"
              rel="noopener noreferrer"
              className="hover:text-[var(--accent)] dark:hover:text-white"
            >
              GitHub
            </a>
            <a
              href={APP_STORE_URL}
              target="_blank"
              rel="noopener noreferrer"
              className="hover:text-[var(--accent)] dark:hover:text-white"
            >
              App Store
            </a>
            <a
              href="mailto:checkmateapp@duck.com"
              className="hover:text-[var(--accent)] dark:hover:text-white"
            >
              checkmateapp@duck.com
            </a>
          </div>
        </div>
      </footer>
    </div>
  );
}
