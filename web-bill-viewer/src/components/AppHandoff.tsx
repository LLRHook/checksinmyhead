"use client";

import { useEffect, useState } from "react";
import { FaApple, FaArrowUpRightFromSquare } from "react-icons/fa6";

interface AppHandoffProps {
  kind: "bill" | "tab";
  id: string | number;
  token: string;
}

const APP_STORE_URL = "https://apps.apple.com/app/id6746379502";

export default function AppHandoff({ kind, id, token }: AppHandoffProps) {
  const [isIOS, setIsIOS] = useState(false);

  useEffect(() => {
    const ua = navigator.userAgent;
    const ios =
      /iPhone|iPad|iPod/i.test(ua) ||
      (navigator.platform === "MacIntel" && navigator.maxTouchPoints > 1);
    setIsIOS(ios);
  }, []);

  const appUrl =
    kind === "bill"
      ? `billington://bill/${id}?t=${encodeURIComponent(token)}`
      : `billington://tab/${id}?t=${encodeURIComponent(token)}`;

  return (
    <div className="pixel-card mb-5 rounded-lg px-4 py-3">
      <p className="font-mono text-[11px] font-bold uppercase tracking-[0.12em] text-[var(--primary)]">
        No app required
      </p>
      <p className="mt-1 text-xs leading-relaxed text-[var(--text-secondary)]">
        {kind === "tab"
          ? "Claim spots, add receipts, and settle up right here in your browser."
          : "Tap what you had and pay right here in your browser."}
      </p>
      {isIOS ? (
        <a
          href={appUrl}
          className="mt-2.5 inline-flex w-full items-center justify-center gap-1.5 rounded-md border border-[var(--border-light)] bg-[var(--secondary)] px-3 py-2 font-mono text-[11px] font-bold text-[var(--accent)] no-underline hover:border-[var(--primary)] dark:border-[var(--border-dark)] dark:bg-white/5 dark:text-white"
        >
          <FaArrowUpRightFromSquare size={10} />
          Open in iOS App
        </a>
      ) : (
        <a
          href={APP_STORE_URL}
          target="_blank"
          rel="noopener noreferrer"
          className="mt-2 inline-flex items-center gap-1.5 font-mono text-[11px] font-semibold text-[var(--text-secondary)] hover:text-[var(--accent)] dark:hover:text-white"
        >
          <FaApple size={11} />
          Get the iOS app
        </a>
      )}
    </div>
  );
}
