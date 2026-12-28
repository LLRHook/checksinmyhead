"use client";

import { useState } from "react";
import { FaCheck, FaCopy, FaCreditCard } from "react-icons/fa6";
import { SiApplepay, SiCashapp, SiVenmo, SiZelle } from "react-icons/si";
import type { PaymentMethod } from "@/lib/api";

interface PaymentDetailsProps {
  paymentMethods: PaymentMethod[];
}

export default function PaymentDetails({
  paymentMethods,
}: PaymentDetailsProps) {
  const [copiedKey, setCopiedKey] = useState<string | null>(null);

  const visibleMethods = (paymentMethods ?? []).filter(
    (method) => method.identifier?.trim().length > 0,
  );
  if (visibleMethods.length === 0) {
    return null;
  }

  const getIcon = (name: string) => {
    const lowerName = name.toLowerCase();
    if (lowerName.includes("venmo")) {
      return { Icon: SiVenmo, bg: "bg-[#008CFF]" };
    }
    if (lowerName.includes("zelle")) {
      return { Icon: SiZelle, bg: "bg-[#6D1ED4]" };
    }
    if (lowerName.includes("cash app") || lowerName.includes("cashapp")) {
      return { Icon: SiCashapp, bg: "bg-[#00D632]" };
    }
    if (lowerName.includes("apple pay")) {
      return { Icon: SiApplepay, bg: "bg-black" };
    }
    return { Icon: FaCreditCard, bg: "bg-[var(--primary)]" };
  };

  const handleCopy = async (key: string, identifier: string) => {
    try {
      await navigator.clipboard.writeText(identifier);
      setCopiedKey(key);
      window.setTimeout(() => {
        setCopiedKey((current) => (current === key ? null : current));
      }, 1800);
    } catch {
      // Clipboard API may be unavailable in insecure contexts.
    }
  };

  return (
    <div className="mb-6">
      <h3 className="text-xs font-semibold uppercase tracking-wide text-[var(--text-secondary)] mb-3 px-1">
        Payment Methods
      </h3>
      <div className="space-y-2">
        {visibleMethods.map((method) => {
          const key = `${method.name}-${method.identifier}`;
          const { Icon, bg } = getIcon(method.name);
          const copied = copiedKey === key;
          return (
            <button
              key={key}
              type="button"
              onClick={() => void handleCopy(key, method.identifier)}
              className="w-full flex items-center justify-between gap-3 rounded-xl border border-[var(--border-light)] bg-[var(--card-bg-light)] px-3 py-2.5 text-left text-[var(--accent)] transition-colors hover:border-[var(--primary)]/50 dark:border-[var(--border-dark)] dark:bg-[var(--card-bg-dark)] dark:text-white cursor-pointer"
              aria-label={`Copy ${method.name} ${method.identifier}`}
            >
              <div className="flex items-center gap-3 min-w-0">
                <div
                  className={`w-9 h-9 shrink-0 ${bg} rounded-lg flex items-center justify-center`}
                >
                  <Icon className="text-white" size={18} />
                </div>
                <div className="min-w-0">
                  <div className="text-[11px] text-[var(--text-secondary)] uppercase tracking-wide">
                    {method.name}
                  </div>
                  <div className="font-semibold text-sm truncate">
                    {method.identifier}
                  </div>
                </div>
              </div>
              <span
                className={`shrink-0 inline-flex items-center gap-1 rounded-full px-2 py-0.5 text-[11px] font-medium ${
                  copied
                    ? "bg-emerald-100 text-emerald-700 dark:bg-emerald-900/40 dark:text-emerald-300"
                    : "bg-[var(--secondary)] text-[var(--text-secondary)] dark:bg-white/10"
                }`}
              >
                {copied ? (
                  <>
                    <FaCheck size={10} />
                    Copied
                  </>
                ) : (
                  <>
                    <FaCopy size={10} />
                    Copy
                  </>
                )}
              </span>
            </button>
          );
        })}
      </div>
    </div>
  );
}
