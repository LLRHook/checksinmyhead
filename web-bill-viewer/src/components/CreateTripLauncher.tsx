"use client";

import { useRouter } from "next/navigation";
import { useState } from "react";
import { FaArrowRight, FaXmark } from "react-icons/fa6";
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
      setError("Use a 3-letter ISO currency code (e.g. USD, CHF, JPY, PEN).");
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
      className="pixel-card mt-5 max-w-md rounded-xl p-4 sm:p-5"
    >
      <div className="flex items-center justify-between gap-2 pb-3">
        <p className="font-mono text-[11px] font-bold uppercase tracking-[0.16em] text-[var(--primary)]">
          [NEW TRIP LINK · ZERO SIGNUP]
        </p>
        {onClose && (
          <button
            type="button"
            onClick={onClose}
            aria-label="Close trip launcher"
            className="rounded p-1 text-[var(--text-secondary)] hover:text-[var(--accent)] dark:hover:text-white cursor-pointer"
          >
            <FaXmark size={14} />
          </button>
        )}
      </div>

      <label
        htmlFor="hero-trip-name"
        className="block font-mono text-[11px] font-bold uppercase tracking-[0.12em] text-[var(--text-secondary)]"
      >
        Trip name
      </label>
      <input
        id="hero-trip-name"
        value={name}
        onChange={(e) => setName(e.target.value)}
        maxLength={60}
        placeholder="Tokyo & Kyoto"
        className="mt-1.5 w-full rounded-lg border-[1.5px] border-[var(--border-light)] bg-white px-3 py-2.5 text-sm text-[var(--accent)] focus:border-[var(--primary)] focus:outline-none dark:border-[var(--border-dark)] dark:bg-[#0c0f0f] dark:text-white"
      />

      <div className="mt-3">
        <p className="font-mono text-[11px] font-bold uppercase tracking-[0.12em] text-[var(--text-secondary)]">
          Settle in
        </p>
        <div className="mt-1.5 flex flex-wrap items-center gap-1.5">
          {CURRENCY_CHIPS.map((code) => (
            <button
              key={code}
              type="button"
              onClick={() => setCurrency(code)}
              className={`rounded border px-2 py-1 font-mono text-[11px] font-bold cursor-pointer ${
                normalizedCurrency === code
                  ? "border-[#1e2d30] bg-[var(--primary)] text-white"
                  : "border-[var(--border-light)] bg-[var(--secondary)] text-[var(--accent)] dark:border-[var(--border-dark)] dark:bg-white/5 dark:text-white"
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
            className="w-14 rounded border border-[var(--border-light)] bg-white px-2 py-1 font-mono text-[11px] uppercase text-[var(--accent)] dark:border-[var(--border-dark)] dark:bg-[#0c0f0f] dark:text-white"
          />
        </div>
      </div>

      {error && (
        <p className="mt-2.5 rounded border border-red-300 bg-red-50 px-2.5 py-1.5 text-xs text-red-800 dark:border-red-900 dark:bg-red-950/40 dark:text-red-200">
          {error}
        </p>
      )}

      <button
        type="submit"
        disabled={submitting}
        className="pixel-btn mt-4 inline-flex w-full items-center justify-center gap-2 rounded-lg bg-[var(--primary)] px-4 py-2.5 font-mono text-xs font-bold uppercase tracking-wider text-white disabled:opacity-60 cursor-pointer"
      >
        {submitting ? "Creating…" : "Create Trip Link"}
        {!submitting && <FaArrowRight size={11} />}
      </button>
    </form>
  );
}
