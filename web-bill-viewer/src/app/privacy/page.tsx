import type { Metadata } from "next";
import Link from "next/link";
import { FaArrowLeft } from "react-icons/fa6";
import BrandLogo from "@/components/BrandLogo";
import { PixelShield } from "@/components/PixelIcons";

export const metadata: Metadata = {
  title: "Privacy Policy · Billington",
  description:
    "Plain-English details on what Billington keeps on your device and what is stored online when you share a bill or scan a receipt.",
};

export default function PrivacyPage() {
  return (
    <div className="pixel-canvas min-h-screen">
      <header className="border-b-2 border-[var(--ink-border)] bg-[var(--page-bg)]/95 backdrop-blur">
        <div className="mx-auto flex max-w-3xl items-center justify-between px-5 py-4">
          <BrandLogo />
          <Link
            href="/"
            className="inline-flex items-center gap-1.5 font-pixel text-[11px] uppercase text-[#e4f0ee] hover:text-[#ffe3a4]"
          >
            <FaArrowLeft size={11} />
            Back
          </Link>
        </div>
      </header>

      <main className="mx-auto max-w-3xl px-5 py-12 sm:py-16">
        <div className="receipt-scroll">
          <div className="receipt-teeth-top" aria-hidden="true" />
          <article className="receipt-scroll-body space-y-8 p-7 text-[var(--accent)] sm:p-10">
            <header className="space-y-3 border-b-2 border-dashed border-[var(--border-light)] pb-7">
              <div className="flex items-center gap-2.5">
                <PixelShield size={22} />
                <span className="pixel-stamp stamp-paid">Privacy Policy</span>
              </div>
              <h1 className="text-3xl font-bold tracking-tight sm:text-4xl">
                No accounts, clearly explained.
              </h1>
              <p className="text-base text-[var(--text-secondary)]">
                Billington has no user accounts. History stays on your device,
                and bills or trips you choose to share are stored online so
                friends can open them with a link.
              </p>
              <p className="font-mono text-xs text-[var(--text-secondary)]">
                Effective October 12, 2026
              </p>
            </header>

            <section className="space-y-3 text-sm leading-7 text-[var(--text-secondary)]">
              <h2 className="text-lg font-bold text-[var(--accent)]">
                What gets stored
              </h2>
              <p>
                The iOS app keeps bill history, saved friends, preferences, and
                trip links on your phone. The web viewer remembers your display
                name in your browser so you do not have to retype it. Billington
                has no accounts or passwords.
              </p>
              <p>
                Bills and trips you share are saved online so friends can view
                and tap items. That includes bill titles, items and prices,
                shares, paid status, and optional Venmo or payment handles.
                Anyone with the full share link can view or update it, so treat
                the link like a private key.
              </p>
            </section>

            <section className="space-y-3 text-sm leading-7 text-[var(--text-secondary)]">
              <h2 className="text-lg font-bold text-[var(--accent)]">
                Receipt scans and service providers
              </h2>
              <p>
                When you scan a receipt, the photo is sent to Billington&apos;s
                API and Anthropic&apos;s Claude API to read the items and
                totals. Billington does not save the photo in its database.
                Anthropic normally deletes API inputs and outputs within 30
                days, subject to exceptions in its{" "}
                <a
                  className="underline hover:text-[var(--primary)]"
                  href="https://privacy.anthropic.com/en/articles/7996866-how-long-do-you-store-my-organization-s-data"
                >
                  retention terms
                </a>
                .
              </p>
              <p>
                Currency conversion sends only currency codes to Frankfurter or
                open.er-api.com. Our API logs IP address, request path, response
                status, and timing. Hosting providers (Google Cloud and Vercel)
                process standard technical data needed to serve the app. See{" "}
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
                . Payment apps follow their own policies when you tap through to
                pay.
              </p>
            </section>

            <section className="space-y-3 text-sm leading-7 text-[var(--text-secondary)]">
              <h2 className="text-lg font-bold text-[var(--accent)]">
                Retention and deletion
              </h2>
              <p>
                We use this data only to create shared bills and trips,
                calculate splits, remember local settings, and keep receipt
                scanning safe from abuse. We do not sell bill or trip data.
              </p>
              <p>
                Shared bills and trips automatically delete 60 days after the
                last activity. Anyone with the share link can also delete a bill
                or trip right away from the bottom of the page. Removing the app
                or clearing browser storage removes your local data.
              </p>
              <p>
                Questions or removal requests? Email{" "}
                <a
                  className="underline hover:text-[var(--primary)]"
                  href="mailto:checkmateapp@duck.com"
                >
                  checkmateapp@duck.com
                </a>{" "}
                with the bill or trip link.
              </p>
            </section>
          </article>
          <div className="receipt-teeth-bottom" aria-hidden="true" />
        </div>
      </main>
    </div>
  );
}
