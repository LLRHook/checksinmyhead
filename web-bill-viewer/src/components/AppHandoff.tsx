"use client";

import { useEffect, useState } from "react";
import { FaArrowUpRightFromSquare, FaDownload } from "react-icons/fa6";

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

  if (kind === "bill") {
    if (!isIOS) return null;
    const appUrl = `billington://bill/${id}?t=${encodeURIComponent(token)}`;
    return (
      <a
        href={appUrl}
        className="mb-5 inline-flex w-full items-center justify-center gap-2 rounded-xl border border-[var(--border-light)] px-4 py-3 text-sm font-semibold text-[var(--accent)] no-underline transition-colors hover:bg-black/5 dark:border-[var(--border-dark)] dark:text-white dark:hover:bg-white/5"
      >
        <FaArrowUpRightFromSquare size={13} />
        Open in Billington
      </a>
    );
  }

  const appUrl = `billington://tab/${id}?t=${encodeURIComponent(token)}`;
  return (
    <div className="mb-6 rounded-2xl border border-[var(--border-light)] dark:border-[var(--border-dark)] bg-[var(--card-bg-light)] dark:bg-[var(--card-bg-dark)] px-5 py-4 shadow-sm">
      <p className="text-sm font-semibold text-[var(--accent)] dark:text-white">
        {isIOS
          ? "This trip lives in the Billington app"
          : "Viewing shared trip summary"}
      </p>
      <p className="mt-1 text-xs leading-relaxed text-[var(--text-secondary)]">
        {isIOS
          ? "Open the app to join, add expenses, and settle up. This page is a read-only trip summary."
          : "Friends with an iPhone can join and add receipts in the Billington iOS app."}
      </p>
      {isIOS && (
        <a
          href={appUrl}
          className="mt-3 inline-flex w-full items-center justify-center gap-2 rounded-xl bg-gradient-to-br from-[var(--primary)] to-[var(--primary-dark)] px-4 py-3 text-sm font-semibold text-white no-underline transition-opacity hover:opacity-90"
        >
          <FaArrowUpRightFromSquare size={13} />
          Open in Billington
        </a>
      )}
      <a
        href={APP_STORE_URL}
        className="mt-2 inline-flex w-full items-center justify-center gap-2 rounded-xl border border-[var(--border-light)] dark:border-[var(--border-dark)] px-4 py-2.5 text-xs font-semibold text-[var(--text-secondary)] no-underline transition-colors hover:bg-black/5 dark:hover:bg-white/5"
      >
        <FaDownload size={12} />
        {isIOS ? "Get the iOS app" : "View on the App Store"}
      </a>
    </div>
  );
}
