import Link from "next/link";
import { FaApple, FaGithub, FaPlay } from "react-icons/fa6";
import BrandLogo from "@/components/BrandLogo";
import ReceiptDemo from "@/components/ReceiptDemo";

const APP_STORE_URL = "https://apps.apple.com/app/id6746379502";
const GITHUB_URL = "https://github.com/LLRHook/checksinmyhead";
const DEMO_URL = "https://youtube.com/shorts/T1GHR6JgOX8";

const PILLARS = [
  {
    number: "01",
    title: "Math that matches the receipt",
    body: "Multi-quantity lines expand cleanly, pre-tip scans start at 0%, and tax and tip allocate proportionally with cent-accurate rounding so shares always sum to the printed check.",
  },
  {
    number: "02",
    title: "One app, everyone else uses a link",
    body: "Only the person with the receipt needs Billington. Friends open the link in Safari or Chrome, tap what they had, split shared dishes, and pay via Venmo or copy Zelle in one tap.",
  },
  {
    number: "03",
    title: "Trip tabs when one night becomes three",
    body: "Drop multiple dinners and grocery runs into a shared tab. Billington keeps running balances across the whole weekend so you settle once at the end.",
  },
];

export default function HomePage() {
  return (
    <div className="min-h-screen bg-[var(--secondary)] text-[var(--accent)] dark:bg-[var(--dark-bg)] dark:text-white">
      <header className="sticky top-0 z-40 border-b border-[var(--border-light)]/80 bg-[var(--secondary)]/90 backdrop-blur dark:border-[var(--border-dark)]/80 dark:bg-[var(--dark-bg)]/90">
        <div className="mx-auto flex max-w-5xl items-center justify-between px-5 py-4">
          <BrandLogo />

          <nav className="flex items-center gap-5 text-sm">
            <a
              href="#how"
              className="hidden text-[var(--text-secondary)] transition-colors hover:text-[var(--accent)] dark:hover:text-white sm:inline"
            >
              How it works
            </a>
            <a
              href="#privacy"
              className="hidden text-[var(--text-secondary)] transition-colors hover:text-[var(--accent)] dark:hover:text-white sm:inline"
            >
              Privacy
            </a>
            <a
              href={GITHUB_URL}
              target="_blank"
              rel="noopener noreferrer"
              className="hidden text-[var(--text-secondary)] transition-colors hover:text-[var(--accent)] dark:hover:text-white sm:inline"
            >
              GitHub
            </a>
            <a
              href={APP_STORE_URL}
              target="_blank"
              rel="noopener noreferrer"
              className="inline-flex items-center gap-1.5 rounded-full bg-[var(--primary)] px-4 py-2 text-xs font-semibold text-white transition-colors hover:bg-[var(--primary-dark)]"
            >
              <FaApple size={13} />
              Get iOS App
            </a>
          </nav>
        </div>
      </header>

      <main className="mx-auto max-w-5xl px-5">
        <section className="grid grid-cols-1 items-center gap-12 py-14 sm:py-20 lg:grid-cols-12 lg:gap-10">
          <div className="lg:col-span-7">
            <p className="text-xs font-semibold uppercase tracking-[0.18em] text-[var(--primary)]">
              iOS · Free &amp; Open Source · No Accounts
            </p>
            <h1 className="mt-4 text-4xl font-bold tracking-tight text-[var(--accent)] dark:text-white sm:text-5xl lg:text-6xl leading-[1.06]">
              Split the check.
              <br />
              Nothing else.
            </h1>
            <p className="mt-5 max-w-xl text-lg leading-relaxed text-[var(--text-secondary)]">
              Snap a dinner receipt or start a trip tab, send one link, and let
              friends tap what they had. No sign-ups, no feeds, no surprise
              math.
            </p>

            <div className="mt-8 flex flex-wrap items-center gap-3">
              <a
                href={APP_STORE_URL}
                target="_blank"
                rel="noopener noreferrer"
                className="inline-flex items-center gap-2 rounded-2xl bg-[var(--primary)] px-6 py-3.5 text-sm font-semibold text-white shadow-sm transition-colors hover:bg-[var(--primary-dark)]"
              >
                <FaApple size={16} />
                Download Free on iOS
              </a>
              <a
                href={DEMO_URL}
                target="_blank"
                rel="noopener noreferrer"
                className="inline-flex items-center gap-2 rounded-2xl border border-[var(--border-light)] bg-[var(--card-bg-light)] px-5 py-3.5 text-sm font-semibold text-[var(--accent)] transition-colors hover:border-[var(--primary)]/50 dark:border-[var(--border-dark)] dark:bg-[var(--card-bg-dark)] dark:text-white"
              >
                <FaPlay size={11} className="text-[var(--primary)]" />
                Watch 60s demo
              </a>
              <a
                href={GITHUB_URL}
                target="_blank"
                rel="noopener noreferrer"
                className="inline-flex items-center gap-2 px-3 py-3 text-sm font-medium text-[var(--text-secondary)] transition-colors hover:text-[var(--accent)] dark:hover:text-white"
              >
                <FaGithub size={15} />
                Source
              </a>
            </div>
          </div>

          <div className="lg:col-span-5">
            <ReceiptDemo />
          </div>
        </section>

        <section
          id="how"
          className="border-t border-[var(--border-light)] py-14 dark:border-[var(--border-dark)] sm:py-20"
        >
          <div className="mb-10 max-w-xl">
            <p className="text-xs font-semibold uppercase tracking-[0.18em] text-[var(--primary)]">
              How it works
            </p>
            <h2 className="mt-2 text-2xl font-bold tracking-tight sm:text-3xl">
              Built for dinner tables, not growth metrics.
            </h2>
          </div>

          <div className="grid grid-cols-1 gap-5 md:grid-cols-3">
            {PILLARS.map((pillar) => (
              <div
                key={pillar.number}
                className="rounded-2xl border border-[var(--border-light)] bg-[var(--card-bg-light)] p-6 shadow-sm dark:border-[var(--border-dark)] dark:bg-[var(--card-bg-dark)]"
              >
                <span className="font-mono text-xs font-semibold text-[var(--accent-warm)]">
                  {pillar.number}
                </span>
                <h3 className="mt-3 text-lg font-semibold text-[var(--accent)] dark:text-white">
                  {pillar.title}
                </h3>
                <p className="mt-2 text-sm leading-relaxed text-[var(--text-secondary)]">
                  {pillar.body}
                </p>
              </div>
            ))}
          </div>
        </section>

        <section
          id="privacy"
          className="border-t border-[var(--border-light)] py-14 dark:border-[var(--border-dark)] sm:py-20"
        >
          <div className="rounded-3xl border border-[var(--border-light)] bg-[var(--card-bg-light)] p-7 shadow-sm dark:border-[var(--border-dark)] dark:bg-[var(--card-bg-dark)] sm:p-10">
            <div className="flex flex-col gap-3 sm:flex-row sm:items-end sm:justify-between">
              <div>
                <p className="text-xs font-semibold uppercase tracking-[0.18em] text-[var(--primary)]">
                  Honest privacy
                </p>
                <h2 className="mt-2 text-2xl font-bold tracking-tight sm:text-3xl">
                  What stays local vs. what goes online.
                </h2>
              </div>
              <Link
                href="/privacy"
                className="text-sm font-semibold text-[var(--primary-dark)] underline underline-offset-4 dark:text-[var(--primary-light)]"
              >
                Read full Privacy Policy
              </Link>
            </div>

            <div className="mt-8 grid grid-cols-1 gap-6 md:grid-cols-2">
              <div className="rounded-2xl bg-[var(--secondary)] p-5 dark:bg-white/5">
                <h3 className="text-sm font-semibold text-[var(--accent)] dark:text-white">
                  Stays on your device
                </h3>
                <ul className="mt-3 space-y-2 text-sm text-[var(--text-secondary)]">
                  <li>No accounts, emails, or passwords</li>
                  <li>Past bill history and saved friends</li>
                  <li>App preferences and theme color</li>
                </ul>
              </div>
              <div className="rounded-2xl bg-[var(--secondary)] p-5 dark:bg-white/5">
                <h3 className="text-sm font-semibold text-[var(--accent)] dark:text-white">
                  Only when you use a feature
                </h3>
                <ul className="mt-3 space-y-2 text-sm text-[var(--text-secondary)]">
                  <li>
                    Shared bills &amp; tabs are stored online behind an unlisted
                    token link
                  </li>
                  <li>
                    Optional receipt scanning sends the photo to Anthropic
                    Claude to read items (never saved to our database)
                  </li>
                  <li>Foreign-currency bills fetch a daily reference rate</li>
                </ul>
              </div>
            </div>
          </div>
        </section>
      </main>

      <footer className="border-t border-[var(--border-light)] dark:border-[var(--border-dark)]">
        <div className="mx-auto flex max-w-5xl flex-col gap-4 px-5 py-8 text-xs text-[var(--text-secondary)] sm:flex-row sm:items-center sm:justify-between">
          <p>
            Billington — open source (GPL-3.0). Made by friends tired of
            spreadsheets.
          </p>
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
