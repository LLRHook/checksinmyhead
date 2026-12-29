"use client";

import { useRouter } from "next/navigation";
import { useState } from "react";
import { FaArrowRight, FaXmark } from "react-icons/fa6";
import { PixelScroll } from "@/components/PixelIcons";
import { createTab } from "@/lib/api";

const CURRENCY_CHIPS = ["USD", "EUR", "CHF", "JPY", "GBP", "CAD", "PEN"];

interface CreateTripLauncherProps {
  onClose?: () => void;
}

export default function CreateTripLauncher({
  onClose,
}: CreateTripLauncherProps) {
  const router = useRouter();
  const [name, setName] = useState("");
  const [currency, setCurrency] = useState("USD");
  const [submitting, setSubmitting] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const normalizedCurrency = currency.trim().toUpperCase() || "USD";

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    const trimmed = name.trim();
    if (!trimmed) {
      setError("Enter a trip name.");
      return;
    }
    if (!/^[A-Z]{3}$/.test(normalizedCurrency)) {
      setError("Use a 3-letter currency code like USD, CHF, JPY, or PEN.");
      return;
    }

    setSubmitting(true);
    setError(null);
    try {
      const created = await createTab({
        name: trimmed,
        display_currency: normalizedCurrency,
      });
      router.push(
        `/t/${created.tab_id}?t=${encodeURIComponent(created.access_token)}`,
      );
    } catch (caught) {
      setError(
        caught instanceof Error ? caught.message : "Could not create trip.",
      );
      setSubmitting(false);
    }
  };

  return (
    <form
      onSubmit={(e) => void handleSubmit(e)}
      className="pixel-card mt-5 max-w-md p-4 text-[var(--accent)] sm:p-5"
    >
      <div className="flex items-center justify-between gap-2 pb-3 border-b-2 border-dashed border-[var(--border-light)]">
        <span className="pixel-stamp stamp-gold">
          <PixelScroll size={13} />
          New trip link
        </span>
        {onClose && (
          <button
            type="button"
            onClick={onClose}
            aria-label="Close trip launcher"
            className="rounded-[2px] border border-[var(--border-light)] p-1 text-[var(--text-secondary)] hover:border-[var(--ink-border)] hover:text-[var(--accent)] cursor-pointer"
          >
            <FaXmark size={13} />
          </button>
        )}
      </div>

      <label
        htmlFor="hero-trip-name"
        className="mt-3 block font-pixel text-[10px] uppercase text-[var(--text-secondary)]"
      >
        Trip name
      </label>
      <input
        id="hero-trip-name"
        value={name}
        onChange={(e) => setName(e.target.value)}
        maxLength={60}
        placeholder="Tokyo & Kyoto"
        className="mt-1.5 w-full rounded-[3px] border-2 border-[var(--ink-border)] bg-white px-3 py-2.5 text-sm text-[#152224] focus:border-[var(--primary)] focus:outline-none dark:bg-[#0f2223] dark:text-white"
      />

      <div className="mt-3.5">
        <p className="font-pixel text-[10px] uppercase text-[var(--text-secondary)]">
          Settle in
        </p>
        <div className="mt-1.5 flex flex-wrap items-center gap-1.5">
          {CURRENCY_CHIPS.map((code) => (
            <button
              key={code}
              type="button"
              onClick={() => setCurrency(code)}
              className={`rounded-[3px] border-[1.5px] px-2 py-1 font-mono text-[11px] font-bold cursor-pointer ${
                normalizedCurrency === code
                  ? "border-[var(--ink-border)] bg-[var(--primary)] text-white"
                  : "border-[var(--border-light)] bg-[var(--secondary)] text-[var(--accent)]"
              }`}
            >
              {code}
            </button>
          ))}
          <input
            value={currency}
            onChange={(e) => setCurrency(e.target.value.toUpperCase())}
            maxLength={3}
            aria-label="Custom currency code"
            className="w-14 rounded-[3px] border-[1.5px] border-[var(--ink-border)] bg-white px-2 py-1 font-mono text-[11px] uppercase text-[#152224] dark:bg-[#0f2223] dark:text-white"
          />
        </div>
      </div>

      {error && (
        <p className="mt-2.5 rounded-[3px] border-[1.5px] border-red-700 bg-red-50 px-2.5 py-1.5 text-xs text-red-900 dark:border-red-500 dark:bg-red-950/60 dark:text-red-200">
          {error}
        </p>
      )}

      <button
        type="submit"
        disabled={submitting}
        className="pixel-btn mt-4 inline-flex w-full items-center justify-center gap-2 bg-[var(--primary)] px-4 py-2.5 font-pixel text-xs font-bold uppercase text-white disabled:opacity-60 cursor-pointer"
      >
        {submitting ? "Creating..." : "Create Trip Link"}
        {!submitting && <FaArrowRight size={11} />}
      </button>
    </form>
  );
}
