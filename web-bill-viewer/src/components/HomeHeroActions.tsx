"use client";

import { useState } from "react";
import { FaApple, FaGithub, FaLink, FaPlay } from "react-icons/fa6";
import CreateTripLauncher from "@/components/CreateTripLauncher";

const APP_STORE_URL = "https://apps.apple.com/app/id6746379502";
const GITHUB_URL = "https://github.com/dhaliwalg/checksinmyhead";
const DEMO_URL = "https://youtube.com/shorts/T1GHR6JgOX8";

export default function HomeHeroActions() {
  const [showTripLauncher, setShowTripLauncher] = useState(false);

  return (
    <div id="start-trip">
      <div className="mt-8 flex flex-wrap items-center gap-3">
        <a
          href={APP_STORE_URL}
          target="_blank"
          rel="noopener noreferrer"
          className="pixel-btn inline-flex items-center gap-2 rounded-lg bg-[var(--primary)] px-6 py-3.5 text-sm font-bold text-white"
        >
          <FaApple size={16} />
          Download on iOS
        </a>
        <button
          type="button"
          onClick={() => setShowTripLauncher((open) => !open)}
          aria-expanded={showTripLauncher}
          className="pixel-card inline-flex items-center gap-2 rounded-lg px-5 py-3.5 text-sm font-bold text-[var(--accent)] hover:border-[var(--primary)] dark:text-white cursor-pointer"
        >
          <FaLink size={12} className="text-[var(--primary)]" />
          Start a Trip Link
        </button>
      </div>

      <div className="mt-4 flex flex-wrap items-center gap-5 text-xs font-mono text-[var(--text-secondary)]">
        <a
          href={DEMO_URL}
          target="_blank"
          rel="noopener noreferrer"
          className="inline-flex items-center gap-1.5 hover:text-[var(--accent)] dark:hover:text-white"
        >
          <FaPlay size={10} className="text-[var(--primary)]" />
          Watch 60s demo
        </a>
        <a
          href={GITHUB_URL}
          target="_blank"
          rel="noopener noreferrer"
          className="inline-flex items-center gap-1.5 hover:text-[var(--accent)] dark:hover:text-white"
        >
          <FaGithub size={13} />
          Source (GPL-3.0)
        </a>
      </div>

      {showTripLauncher && (
        <CreateTripLauncher onClose={() => setShowTripLauncher(false)} />
      )}
    </div>
  );
}
