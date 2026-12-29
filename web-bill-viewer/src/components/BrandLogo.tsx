import Link from "next/link";
import BillyMark from "@/components/BillyMark";

interface BrandLogoProps {
  className?: string;
  size?: "sm" | "md";
}

export default function BrandLogo({
  className = "",
  size = "sm",
}: BrandLogoProps) {
  const iconSize = size === "md" ? 28 : 22;
  const textSize = size === "md" ? "text-xl" : "text-base";

  return (
    <Link
      href="/"
      className={`inline-flex items-center gap-2.5 no-underline group ${className}`}
    >
      <BillyMark
        size={iconSize}
        className="shrink-0 transition-transform duration-150 group-hover:-translate-y-0.5"
      />
      <span
        className={`${textSize} font-bold tracking-tight text-[var(--accent)] dark:text-white`}
      >
        Billington
      </span>
    </Link>
  );
}
