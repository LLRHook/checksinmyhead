"use client";

import type { ReactNode } from "react";
import { FaChevronDown } from "react-icons/fa6";
import { useCollapsible } from "@/hooks/useCollapsible";

interface CollapsibleSectionProps {
  title: string;
  icon: ReactNode;
  children: ReactNode;
  defaultOpen?: boolean;
}

export default function CollapsibleSection({
  title,
  icon,
  children,
  defaultOpen = false,
}: CollapsibleSectionProps) {
  const { isOpen, toggle, contentRef, height } = useCollapsible(defaultOpen);

  return (
    <div className="pixel-inset overflow-hidden">
      <button
        type="button"
        onClick={toggle}
        aria-expanded={isOpen}
        className="w-full px-4 py-3 flex items-center justify-between cursor-pointer hover:bg-[var(--secondary)]/60 transition-colors"
      >
        <div className="flex items-center gap-2.5">
          <span className="text-[var(--primary)]">{icon}</span>
          <h2 className="font-pixel text-[11px] font-bold uppercase text-[var(--accent)]">
            {title}
          </h2>
        </div>
        <FaChevronDown
          className={`text-[var(--text-secondary)] transition-transform duration-150 ${isOpen ? "rotate-180" : ""}`}
          size={12}
        />
      </button>

      <div
        ref={contentRef}
        style={{ maxHeight: height }}
        className="overflow-hidden transition-all duration-150"
      >
        <div className="px-4 pb-4 border-t-2 border-dashed border-[var(--border-light)]">
          {children}
        </div>
      </div>
    </div>
  );
}
