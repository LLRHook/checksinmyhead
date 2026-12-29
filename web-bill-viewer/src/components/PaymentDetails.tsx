"use client";

import { useState } from "react";
import { FaCopy, FaCreditCard } from "react-icons/fa6";
import { SiApplepay, SiCashapp, SiVenmo, SiZelle } from "react-icons/si";
import { PixelCheck } from "@/components/PixelIcons";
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
    <div>
      <h3 className="font-pixel text-[10px] uppercase text-[var(--text-secondary)] mb-2.5">
        Pay back via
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
              className="pixel-inset w-full flex items-center justify-between gap-3 px-3 py-2.5 text-left text-[var(--accent)] transition-colors hover:border-[var(--primary)] cursor-pointer"
              aria-label={`Copy ${method.name} ${method.identifier}`}
            >
              <div className="flex items-center gap-3 min-w-0">
                <div
                  className={`w-8 h-8 shrink-0 ${bg} rounded-[2px] border-[1.5px] border-[var(--ink-border)] flex items-center justify-center`}
                >
                  <Icon className="text-white" size={16} />
                </div>
                <div className="min-w-0">
                  <div className="font-pixel text-[9px] text-[var(--text-secondary)] uppercase">
                    {method.name}
                  </div>
                  <div className="font-semibold text-sm truncate">
                    {method.identifier}
                  </div>
                </div>
              </div>
              <span
                className={`pixel-stamp shrink-0 ${
                  copied ? "stamp-paid" : "stamp-gold"
                }`}
              >
                {copied ? (
                  <>
                    <PixelCheck size={10} />
                    Copied
                  </>
                ) : (
                  <>
                    <FaCopy size={9} />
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
