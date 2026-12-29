"use client";

import { useState } from "react";
import {
  clampSplitWays,
  formatSplitLabel,
  MAX_SPLIT_WAYS,
  SPLIT_PRESETS,
} from "@/lib/lazy-bill";

interface SplitWaysPickerProps {
  value: number;
  onChange: (ways: number) => void | Promise<void>;
  disabled?: boolean;
  commitOnSubmit?: boolean;
  className?: string;
}

export default function SplitWaysPicker({
  value,
  onChange,
  disabled = false,
  commitOnSubmit = false,
  className = "",
}: SplitWaysPickerProps) {
  const isCustomValue = value > 6;
  const [showCustom, setShowCustom] = useState(isCustomValue);
  const [customInput, setCustomInput] = useState(
    isCustomValue ? String(value) : "",
  );

  const commitCustom = () => {
    const parsed = Number.parseInt(customInput, 10);
    if (!Number.isFinite(parsed) || parsed < 1) return;
    const clamped = clampSplitWays(parsed);
    setCustomInput(String(clamped));
    if (clamped <= 6) {
      setShowCustom(false);
    }
    void onChange(clamped);
  };

  return (
    <div className={`flex flex-wrap items-center gap-1.5 ${className}`}>
      {SPLIT_PRESETS.map((ways) => (
        <button
          key={ways}
          type="button"
          disabled={disabled}
          onClick={() => {
            setShowCustom(false);
            setCustomInput("");
            void onChange(ways);
          }}
          className={`rounded-[2px] border-[1.5px] px-2 py-1 font-pixel text-[9px] font-bold uppercase cursor-pointer disabled:opacity-50 ${
            value === ways
              ? "border-[var(--ink-border)] bg-[var(--primary)] text-white"
              : "border-[var(--border-light)] bg-[var(--card-bg)] text-[var(--accent)]"
          }`}
        >
          {formatSplitLabel(ways)}
        </button>
      ))}

      <button
        type="button"
        disabled={disabled}
        onClick={() => {
          setShowCustom((open) => !open);
          if (!customInput && isCustomValue) {
            setCustomInput(String(value));
          }
        }}
        className={`rounded-[2px] border-[1.5px] px-2 py-1 font-pixel text-[9px] font-bold uppercase cursor-pointer disabled:opacity-50 ${
          isCustomValue || showCustom
            ? "border-[var(--ink-border)] bg-[var(--stamp-gold-bg)] text-[var(--stamp-gold)]"
            : "border-[var(--border-light)] bg-[var(--card-bg)] text-[var(--text-secondary)]"
        }`}
      >
        {isCustomValue ? `${value} ways` : "Custom"}
      </button>

      {showCustom && (
        <span className="inline-flex items-center gap-1">
          <input
            type="number"
            min={2}
            max={MAX_SPLIT_WAYS}
            inputMode="numeric"
            value={customInput}
            disabled={disabled}
            aria-label="Custom split count"
            placeholder={`7-${MAX_SPLIT_WAYS}`}
            onChange={(e) => {
              const raw = e.target.value;
              setCustomInput(raw);
              if (!commitOnSubmit) {
                const parsed = Number.parseInt(raw, 10);
                if (Number.isFinite(parsed) && parsed >= 1) {
                  void onChange(clampSplitWays(parsed));
                }
              }
            }}
            onKeyDown={(e) => {
              if (e.key === "Enter") {
                e.preventDefault();
                commitCustom();
              }
            }}
            className="w-16 rounded-[2px] border-[1.5px] border-[var(--ink-border)] bg-white px-2 py-0.5 font-mono text-xs text-[var(--accent)] focus:border-[var(--primary)] focus:outline-none dark:bg-[#0c0f0f] dark:text-white"
          />
          {commitOnSubmit && (
            <button
              type="button"
              disabled={disabled || !Number.parseInt(customInput, 10)}
              onClick={commitCustom}
              className="rounded-[2px] border-[1.5px] border-[var(--ink-border)] bg-[var(--primary)] px-2 py-1 font-pixel text-[9px] font-bold uppercase text-white cursor-pointer disabled:opacity-50"
            >
              Set
            </button>
          )}
        </span>
      )}
    </div>
  );
}
