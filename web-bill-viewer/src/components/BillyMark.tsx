interface BillyMarkProps {
  className?: string;
  size?: number;
}

/**
 * Crisp 8-bit pixel SVG of Billy, Billington's receipt mascot.
 * Matches mobile/assets/images/billy.png on a 20×24 integer pixel grid.
 */
export default function BillyMark({
  className = "",
  size = 28,
}: BillyMarkProps) {
  const height = Math.round((size * 24) / 20);
  return (
    <svg
      width={size}
      height={height}
      viewBox="0 0 20 24"
      shapeRendering="crispEdges"
      fill="none"
      xmlns="http://www.w3.org/2000/svg"
      aria-hidden="true"
      className={className}
    >
      {/* Receipt body with serrated top/bottom teeth */}
      <path d="M1 2h18v20H1V2z" fill="#c9dad8" />
      <rect x="2" y="1" width="2" height="1" fill="#c9dad8" />
      <rect x="6" y="1" width="2" height="1" fill="#c9dad8" />
      <rect x="10" y="1" width="2" height="1" fill="#c9dad8" />
      <rect x="14" y="1" width="2" height="1" fill="#c9dad8" />
      <rect x="2" y="22" width="2" height="1" fill="#c9dad8" />
      <rect x="6" y="22" width="2" height="1" fill="#c9dad8" />
      <rect x="10" y="22" width="2" height="1" fill="#c9dad8" />
      <rect x="14" y="22" width="2" height="1" fill="#c9dad8" />

      {/* Outer pixel outline */}
      <path
        d="M1 2h1V0h2v1h2V0h2v1h2V0h2v1h2V0h2v1h2v1h1v20h-1v1h-2v1h-2v-1h-2v1h-2v-1h-2v1H8v-1H6v1H4v-1H2v-1H1V2zm1 0v20h2v1h2v-1h2v1h2v-1h2v1h2v-1h2v1h2v-1h1V2h-1V1h-2v1h-2V1h-2v1h-2V1H8v1H6V1H4v1H2z"
        fill="#1e2d30"
      />

      {/* Receipt header line */}
      <rect x="3" y="4" width="13" height="1" fill="#7c9193" />

      {/* Left-side line items */}
      <rect x="3" y="7" width="6" height="1" fill="#7c9193" />
      <rect x="3" y="9" width="5" height="1" fill="#7c9193" />
      <rect x="3" y="11" width="6" height="1" fill="#7c9193" />

      {/* Monocle frame + shine + chain */}
      <rect x="11" y="6" width="4" height="1" fill="#1e2d30" />
      <rect x="10" y="7" width="1" height="4" fill="#1e2d30" />
      <rect x="15" y="7" width="1" height="4" fill="#1e2d30" />
      <rect x="11" y="11" width="4" height="1" fill="#1e2d30" />
      <rect x="11" y="7" width="4" height="4" fill="#dce9e7" />
      <rect x="11" y="7" width="2" height="1" fill="#ffffff" />
      <rect x="11" y="8" width="1" height="1" fill="#ffffff" />
      <rect x="16" y="8" width="1" height="9" fill="#1e2d30" />

      {/* Handlebar mustache */}
      <path
        d="M3 14h1v1h3v-1h2v1h2v-1h2v1h3v-1h1v2h-1v1h-4v-1H8v1H4v-1H3v-2z"
        fill="#1e2d30"
      />

      {/* Bottom receipt totals */}
      <rect x="3" y="18" width="12" height="1" fill="#7c9193" />
      <rect x="3" y="20" width="7" height="1" fill="#7c9193" />
      <rect x="12" y="20" width="4" height="1" fill="#328983" />
    </svg>
  );
}
