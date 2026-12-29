import type { Metadata } from "next";
import Link from "next/link";
import { FaArrowLeft } from "react-icons/fa6";
import BrandLogo from "@/components/BrandLogo";

export const metadata: Metadata = {
  title: "Privacy Policy — Billington",
  description:
    "Plain-English details on what Billington keeps on your device and what is stored online when you share a bill or scan a receipt.",
};

export default function PrivacyPage() {
  return (
    <div className="min-h-screen bg-[var(--secondary)] dark:bg-[var(--dark-bg)]">
      <header className="border-b border-[var(--border-light)] bg-[var(--card-bg-light)]/90 backdrop-blur dark:border-[var(--border-dark)] dark:bg-[var(--card-bg-dark)]/90">
        <div className="mx-auto flex max-w-3xl items-center justify-between px-5 py-4">
          <BrandLogo />
          <Link
            href="/"
            className="inline-flex items-center gap-1.5 text-sm font-medium text-[var(--text-secondary)] transition-colors hover:text-[var(--accent)] dark:hover:text-white"
          >
            <FaArrowLeft size={12} />
            Back
          </Link>
        </div>
      </header>

      <main className="mx-auto max-w-3xl px-5 py-14 sm:py-20">
        <article className="space-y-10 rounded-3xl bg-[var(--card-bg-light)] p-7 shadow-sm dark:border dark:border-[var(--border-dark)] dark:bg-[var(--card-bg-dark)] sm:p-10">
          <header className="space-y-3 border-b border-[var(--border-light)] pb-8 dark:border-[var(--border-dark)]">
            <p className="text-xs font-semibold uppercase tracking-[0.18em] text-[var(--primary)]">
              Privacy Policy
            </p>
            <h1 className="text-3xl font-bold tracking-tight text-[var(--accent)] dark:text-white sm:text-4xl">
              Account-free, clearly explained.
            </h1>
            <p className="text-base text-[var(--text-secondary)]">
              Billington has no user accounts. History stays on your device, and
              bills or tabs you choose to share are stored online so friends can
              open them by link.
            </p>
            <p className="text-xs text-[var(--text-secondary)]">
              Effective October 12, 2026
            </p>
          </header>

          <section className="space-y-3 text-sm leading-7 text-[var(--text-secondary)]">
            <h2 className="text-lg font-semibold text-[var(--accent)] dark:text-white">
              Information handled
            </h2>
            <p>
              The iOS app stores bill history, participant names, preferences,
              and tab access tokens locally on your device. The web viewer
              stores your chosen display name (and tab member token, when
              joining a trip tab) in browser local storage. Billington does not
              have user accounts.
            </p>
            <p>
              Bills and tabs you choose to share are sent to Billington&apos;s
              online service. This includes bill titles, receipt items and
              amounts, participant shares, payment status, optional payment
              handles, and tab member names. Anyone with a valid share link may
              view or update its contents — treat the link like a private key.
            </p>
          </section>

          <section className="space-y-3 text-sm leading-7 text-[var(--text-secondary)]">
            <h2 className="text-lg font-semibold text-[var(--accent)] dark:text-white">
              Receipt scans and service providers
            </h2>
            <p>
              When you scan a receipt, the image is sent to Billington&apos;s
              API and Anthropic&apos;s Claude API to extract items and totals.
              This flow does not save the image in Billington&apos;s database.
              Anthropic normally deletes API inputs and outputs within 30 days,
              subject to exceptions in its{" "}
              <a
                className="underline hover:text-[var(--primary)]"
                href="https://privacy.anthropic.com/en/articles/7996866-how-long-do-you-store-my-organization-s-data"
              >
                retention terms
              </a>
              .
            </p>
            <p>
              Currency conversion may send currency codes to Frankfurter or,
              when configured, ExchangeRate-API. Our API logs IP address,
              request path, response status, and timing. Hosting providers
              (Google Cloud and Vercel) process standard technical data needed
              to serve the app — see{" "}
              <a
                className="underline hover:text-[var(--primary)]"
                href="https://cloud.google.com/terms/cloud-privacy-notice"
              >
                Google Cloud&apos;s privacy notice
              </a>{" "}
              and{" "}
              <a
                className="underline hover:text-[var(--primary)]"
                href="https://vercel.com/legal/privacy-notice"
              >
                Vercel&apos;s privacy notice
              </a>
              . Payment providers apply their own policies when you follow
              payment links.
            </p>
          </section>

          <section className="space-y-3 text-sm leading-7 text-[var(--text-secondary)]">
            <h2 className="text-lg font-semibold text-[var(--accent)] dark:text-white">
              Use, retention, and deletion
            </h2>
            <p>
              We use information only to create and share bills and tabs,
              calculate splits, remember local preferences, prevent scanning
              abuse, and operate the service. We do not sell bill or tab
              content.
            </p>
            <p>
              Shared bills and tabs automatically expire and are deleted 60 days
              after their last activity. Anyone with the share link can also
              delete a bill or trip immediately from the page footer. Clearing
              app data or uninstalling removes local data only; browser storage
              can be cleared in your browser settings.
            </p>
            <p>
              To ask questions or request removal of shared data, email{" "}
              <a
                className="underline hover:text-[var(--primary)]"
                href="mailto:checkmateapp@duck.com"
              >
                checkmateapp@duck.com
              </a>{" "}
              with the bill or tab link. We may need to verify control before
              removing it.
            </p>
          </section>
        </article>
      </main>
    </div>
  );
}
