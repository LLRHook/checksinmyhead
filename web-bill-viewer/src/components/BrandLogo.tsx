import Link from "next/link";

interface BrandLogoProps {
  className?: string;
  size?: "sm" | "md";
}

export default function BrandLogo({
  className = "",
  size = "sm",
}: BrandLogoProps) {
  const iconSize = size === "md" ? "h-8 w-8" : "h-7 w-7";
  const textSize = size === "md" ? "text-xl" : "text-base";

  return (
    <Link
      href="/"
      className={`inline-flex items-center gap-2.5 no-underline group ${className}`}
    >
      <span
        className={`inline-flex ${iconSize} shrink-0 items-center justify-center rounded-xl bg-[var(--primary)] text-white shadow-sm`}
        aria-hidden="true"
      >
        <svg
          width="16"
          height="16"
          viewBox="0 0 16 16"
          fill="none"
          aria-hidden="true"
          xmlns="http://www.w3.org/2000/svg"
        >
          <path
            d="M3.5 2.25C3.5 1.83579 3.83579 1.5 4.25 1.5H11.75C12.1642 1.5 12.5 1.83579 12.5 2.25V13.75L10.25 12.25L8 13.75L5.75 12.25L3.5 13.75V2.25Z"
            stroke="currentColor"
            strokeWidth="1.4"
            strokeLinejoin="round"
          />
          <path
            d="M6 5.75H10M6 8.5H8.75"
            stroke="currentColor"
            strokeWidth="1.4"
            strokeLinecap="round"
          />
        </svg>
      </span>
      <span
        className={`${textSize} font-bold tracking-tight text-[var(--accent)] dark:text-white`}
      >
        Billington
      </span>
    </Link>
  );
}
