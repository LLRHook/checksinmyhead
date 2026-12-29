import Image from "next/image";
import Link from "next/link";
import BillyMark from "@/components/BillyMark";

interface BrandLogoProps {
  className?: string;
  size?: "sm" | "md";
  href?: string;
}

export default function BrandLogo({
  className = "",
  size = "sm",
  href = "/",
}: BrandLogoProps) {
  const iconSize = size === "md" ? 30 : 24;
  const wordmarkHeight = size === "md" ? "h-6 sm:h-7" : "h-5 sm:h-[22px]";

  const content = (
    <>
      <BillyMark
        size={iconSize}
        className="shrink-0 transition-transform duration-100 group-hover:-translate-y-0.5"
      />
      <Image
        src="/billington-wordmark.png"
        alt="Billington"
        width={732}
        height={173}
        priority
        unoptimized
        className={`pixelated w-auto select-none ${wordmarkHeight}`}
      />
    </>
  );

  if (!href) {
    return (
      <span className={`inline-flex items-center gap-2 ${className}`}>
        {content}
      </span>
    );
  }

  return (
    <Link
      href={href}
      className={`inline-flex items-center gap-2 no-underline group ${className}`}
    >
      {content}
    </Link>
  );
}
