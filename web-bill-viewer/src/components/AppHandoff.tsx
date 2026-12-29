"use client";

import { useEffect, useState } from "react";
import { FaApple, FaArrowUpRightFromSquare } from "react-icons/fa6";
import BillyMark from "@/components/BillyMark";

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
    <div className="pixel-card p-4 text-[var(--accent)]">
      <div className="flex items-center gap-2">
        <BillyMark size={16} />
        <span className="font-pixel text-[10px] font-bold uppercase text-[var(--primary)]">
          Works in any browser
        </span>
      </div>
      <p className="mt-1.5 text-xs leading-relaxed text-[var(--text-secondary)]">
        {kind === "tab"
          ? "Add receipts, tap what you had, and settle up right here. No app download needed."
          : "Tap what you had and pay back right here. No app download needed."}
      </p>
      {isIOS ? (
        <a
          href={appUrl}
          className="pixel-inset mt-3 inline-flex w-full items-center justify-center gap-1.5 bg-[var(--secondary)] px-3 py-2 font-pixel text-[10px] font-bold uppercase text-[var(--accent)] no-underline hover:border-[var(--primary)]"
        >
          <FaArrowUpRightFromSquare size={10} />
          Open in iOS App
        </a>
      ) : (
        <a
          href={APP_STORE_URL}
          target="_blank"
          rel="noopener noreferrer"
          className="mt-2.5 inline-flex items-center gap-1.5 font-mono text-[11px] font-semibold text-[var(--text-secondary)] hover:text-[var(--accent)]"
        >
          <FaApple size={11} />
          Get the iOS app
        </a>
      )}
    </div>
  );
}
