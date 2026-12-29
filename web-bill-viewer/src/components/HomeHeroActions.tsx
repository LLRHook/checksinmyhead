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
          className="pixel-btn inline-flex items-center gap-2 bg-[#eab949] px-5 py-3.5 font-pixel text-xs font-bold uppercase text-[#152224]"
        >
          <FaApple size={15} />
          Download on iOS
        </a>
        <button
          type="button"
          onClick={() => setShowTripLauncher((open) => !open)}
          aria-expanded={showTripLauncher}
          className="pixel-btn inline-flex items-center gap-2 bg-[var(--scroll-bg)] px-5 py-3.5 font-pixel text-xs font-bold uppercase text-[var(--text-dark)] cursor-pointer dark:bg-[var(--card-bg)] dark:text-white"
        >
          <FaLink size={12} className="text-[var(--primary)]" />
          Start a Trip Link
        </button>
      </div>

      <div className="mt-4 flex flex-wrap items-center gap-5 text-xs font-mono text-[#dcebe8]">
        <a
          href={DEMO_URL}
          target="_blank"
          rel="noopener noreferrer"
          className="inline-flex items-center gap-1.5 hover:text-[#ffe3a4]"
        >
          <FaPlay size={10} />
          Watch 60s demo
        </a>
        <a
          href={GITHUB_URL}
          target="_blank"
          rel="noopener noreferrer"
          className="inline-flex items-center gap-1.5 hover:text-[#ffe3a4]"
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
