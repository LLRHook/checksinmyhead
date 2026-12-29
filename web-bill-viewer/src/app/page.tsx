import Link from "next/link";
import { FaApple } from "react-icons/fa6";
import BillyMark from "@/components/BillyMark";
import BrandLogo from "@/components/BrandLogo";
import HomeHeroActions from "@/components/HomeHeroActions";
import {
  PixelChatLink,
  PixelChest,
  PixelKnight,
  PixelScroll,
  PixelShield,
} from "@/components/PixelIcons";
import ReceiptDemo from "@/components/ReceiptDemo";

const APP_STORE_URL = "https://apps.apple.com/app/id6746379502";
const GITHUB_URL = "https://github.com/dhaliwalg/checksinmyhead";

const STEPS = [
  {
    code: "Step 1",
    icon: PixelScroll,
    title: "Snap the receipt",
    body: "Take a photo on iOS or start a trip link right here. You never have to add everyone's name before you begin.",
  },
  {
    code: "Step 2",
    icon: PixelChatLink,
    title: "Tap what you had",
    body: "Drop the link in the group chat. Friends tap their own food, or split shared plates and Ubers any number of ways.",
  },
  {
    code: "Step 3",
    icon: PixelChest,
    title: "Pay back in one tap",
    body: "Everyone sees their exact total with tax, tip, and your Venmo or Zelle. On trips, combine debts so everyone makes fewer payments.",
  },
];

export default function HomePage() {
  return (
    <div className="pixel-canvas min-h-screen text-[var(--text-light)]">
      <header className="sticky top-0 z-40 border-b-2 border-[var(--ink-border)] bg-[var(--page-bg)]/95 backdrop-blur">
        <div className="mx-auto flex max-w-5xl items-center justify-between px-5 py-3.5">
          <BrandLogo />

          <nav className="flex items-center gap-4 sm:gap-5">
            <a
              href="#how"
              className="hidden font-pixel text-[11px] uppercase text-[#e4f0ee] hover:text-[#ffe3a4] sm:inline"
            >
              How it works
            </a>
            <a
              href="#privacy"
              className="hidden font-pixel text-[11px] uppercase text-[#e4f0ee] hover:text-[#ffe3a4] sm:inline"
            >
              Privacy
            </a>
            <a
              href={GITHUB_URL}
              target="_blank"
              rel="noopener noreferrer"
              className="hidden font-pixel text-[11px] uppercase text-[#e4f0ee] hover:text-[#ffe3a4] sm:inline"
            >
              GitHub
            </a>
            <a
              href={APP_STORE_URL}
              target="_blank"
              rel="noopener noreferrer"
              className="pixel-btn inline-flex items-center gap-1.5 bg-[#eab949] px-3.5 py-2 font-pixel text-[11px] font-bold uppercase text-[#152224]"
            >
              <FaApple size={13} />
              Get iOS App
            </a>
          </nav>
        </div>
      </header>

      <main>
        <section className="border-b-2 border-[var(--ink-border)]">
          <div className="mx-auto grid max-w-5xl grid-cols-1 items-center gap-10 px-5 py-12 sm:py-16 lg:grid-cols-12 lg:gap-10">
            <div className="lg:col-span-7">
              <div className="pixel-stamp stamp-gold">
                <PixelKnight size={14} className="billy-bob" />
                <span>iOS + Web · Free</span>
              </div>

              <h1 className="mt-5 text-4xl font-bold tracking-tight text-white sm:text-5xl lg:text-6xl leading-[1.06] [text-shadow:3px_3px_0_var(--pixel-shadow)]">
                Split the check.
                <br />
                Send the link.
              </h1>

              <p className="mt-4 max-w-lg text-base leading-relaxed text-[#e6f1ef] sm:text-lg">
                Scan a dinner receipt or drop a trip link in the group chat.
                Friends open the link and tap what they ordered. Tax and tip
                split fairly in any browser.
              </p>

              <HomeHeroActions />

              <div className="mt-8 flex flex-wrap gap-x-5 gap-y-2 border-t-2 border-dashed border-white/25 pt-4 font-pixel text-[10px] uppercase text-[#dcebe8]">
                <span>Free forever</span>
                <span>Any currency</span>
                <span>Works in any browser</span>
                <span>Auto-deletes in 60 days</span>
              </div>
            </div>

            <div className="lg:col-span-5">
              <ReceiptDemo />
            </div>
          </div>
        </section>

        <section id="how" className="mx-auto max-w-5xl px-5 py-14 sm:py-18">
          <div className="mb-8 max-w-xl">
            <span className="pixel-stamp stamp-gold">How it works</span>
            <h2 className="mt-3 text-2xl font-bold tracking-tight text-white sm:text-3xl [text-shadow:2px_2px_0_var(--pixel-shadow)]">
              In and out in 15 seconds.
            </h2>
          </div>

          <div className="relative">
            <div
              aria-hidden="true"
              className="hidden md:block absolute top-11 left-12 right-12 border-t-2 border-dashed border-[#eab949]/60"
            />
            <div className="relative grid grid-cols-1 gap-5 md:grid-cols-3">
              {STEPS.map((step) => {
                const Icon = step.icon;
                return (
                  <div
                    key={step.code}
                    className="pixel-card p-5 text-[var(--accent)]"
                  >
                    <div className="flex items-center justify-between gap-2">
                      <span className="pixel-stamp stamp-gold">
                        {step.code}
                      </span>
                      <div className="flex h-10 w-10 items-center justify-center rounded-[3px] border-2 border-[var(--ink-border)] bg-[var(--secondary)]">
                        <Icon size={24} />
                      </div>
                    </div>
                    <h3 className="mt-4 text-base font-bold text-[var(--accent)]">
                      {step.title}
                    </h3>
                    <p className="mt-2 text-sm leading-relaxed text-[var(--text-secondary)]">
                      {step.body}
                    </p>
                  </div>
                );
              })}
            </div>
          </div>
        </section>

        <section id="privacy" className="mx-auto max-w-5xl px-5 pb-16 sm:pb-20">
          <div className="receipt-scroll">
            <div className="receipt-teeth-top" aria-hidden="true" />
            <div className="receipt-scroll-body px-6 py-7 text-[var(--accent)] sm:px-8 sm:py-9">
              <div className="flex flex-col gap-3 border-b-2 border-dashed border-[var(--border-light)] pb-5 sm:flex-row sm:items-end sm:justify-between">
                <div className="flex items-start gap-3">
                  <div className="flex h-11 w-11 shrink-0 items-center justify-center rounded-[3px] border-2 border-[var(--ink-border)] bg-[var(--stamp-paid-bg)]">
                    <PixelShield size={26} />
                  </div>
                  <div>
                    <span className="pixel-stamp stamp-paid">Privacy</span>
                    <h2 className="mt-2 text-2xl font-bold tracking-tight sm:text-3xl">
                      Private on your phone. Temporary when shared.
                    </h2>
                  </div>
                </div>
                <Link
                  href="/privacy"
                  className="font-pixel text-[11px] uppercase text-[var(--primary)] underline underline-offset-4 hover:text-[var(--accent)] shrink-0"
                >
                  Read Privacy Policy
                </Link>
              </div>

              <div className="mt-6 grid grid-cols-1 gap-5 md:grid-cols-2">
                <div className="pixel-inset p-5">
                  <h3 className="font-pixel text-[11px] uppercase text-[var(--accent)]">
                    On your phone
                  </h3>
                  <ul className="mt-3 space-y-2 text-sm text-[var(--text-secondary)]">
                    <li>· No accounts, emails, or passwords</li>
                    <li>· Past bills and saved friends stay on your device</li>
                    <li>· Receipt photos are read once and never saved</li>
                  </ul>
                </div>
                <div className="pixel-inset p-5">
                  <h3 className="font-pixel text-[11px] uppercase text-[var(--accent)]">
                    Shared links
                  </h3>
                  <ul className="mt-3 space-y-2 text-sm text-[var(--text-secondary)]">
                    <li>· Auto-delete 60 days after the last tap</li>
                    <li>· Delete any bill or trip immediately in one tap</li>
                    <li>· Only people with your exact link can open it</li>
                  </ul>
                </div>
              </div>
            </div>
            <div className="receipt-teeth-bottom" aria-hidden="true" />
          </div>
        </section>
      </main>

      <footer className="border-t-2 border-[var(--ink-border)] bg-[var(--page-bg)]">
        <div className="mx-auto flex max-w-5xl flex-col gap-3 px-5 py-7 font-mono text-xs text-[#dcebe8] sm:flex-row sm:items-center sm:justify-between">
          <div className="flex items-center gap-2">
            <BillyMark size={16} />
            <p>Billington · GPL-3.0 · Built for dinner tables and trips.</p>
          </div>
          <div className="flex flex-wrap items-center gap-5">
            <Link href="/privacy" className="hover:text-[#ffe3a4]">
              Privacy
            </Link>
            <a
              href={GITHUB_URL}
              target="_blank"
              rel="noopener noreferrer"
              className="hover:text-[#ffe3a4]"
            >
              GitHub
            </a>
            <a
              href={APP_STORE_URL}
              target="_blank"
              rel="noopener noreferrer"
              className="hover:text-[#ffe3a4]"
            >
              App Store
            </a>
            <a
              href="mailto:checkmateapp@duck.com"
              className="hover:text-[#ffe3a4]"
            >
              checkmateapp@duck.com
            </a>
          </div>
        </div>
      </footer>
    </div>
  );
}
