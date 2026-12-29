interface PixelIconProps {
  size?: number;
  className?: string;
}

/** 8-bit Knight helmet crest in Billy's ink, silver-sage, and antique gold palette. */
export function PixelKnight({ size = 20, className = "" }: PixelIconProps) {
  return (
    <svg
      width={size}
      height={size}
      viewBox="0 0 16 16"
      shapeRendering="crispEdges"
      fill="none"
      aria-hidden="true"
      className={className}
    >
      {/* Gold plume */}
      <rect x="6" y="1" width="5" height="2" fill="#eab949" />
      <rect x="5" y="0" width="5" height="1" fill="#1a2628" />
      <rect x="10" y="1" width="2" height="1" fill="#1a2628" />
      <rect x="11" y="2" width="1" height="2" fill="#1a2628" />
      <rect x="5" y="1" width="1" height="2" fill="#1a2628" />
      {/* Helmet outline */}
      <path d="M4 3h8v1h1v7h-1v2h-1v1H5v-1H4v-2H3V6h1V3z" fill="#1a2628" />
      {/* Silver-sage visor dome */}
      <rect x="5" y="4" width="6" height="8" fill="#c9dad8" />
      <rect x="4" y="6" width="8" height="4" fill="#c9dad8" />
      {/* Dome shine */}
      <rect x="5" y="4" width="2" height="2" fill="#eef5f4" />
      <rect x="5" y="10" width="6" height="2" fill="#9fb4b1" />
      {/* Teal visor slit + gold cross bar */}
      <rect x="4" y="7" width="8" height="2" fill="#1a2628" />
      <rect x="7" y="6" width="2" height="6" fill="#eab949" />
      <rect x="5" y="7" width="2" height="1" fill="#328983" />
      <rect x="9" y="7" width="2" height="1" fill="#328983" />
      {/* Chin base */}
      <rect x="5" y="13" width="6" height="2" fill="#328983" />
      <rect x="4" y="14" width="8" height="1" fill="#1a2628" />
    </svg>
  );
}

/** 8-bit rolled receipt scroll icon. */
export function PixelScroll({ size = 20, className = "" }: PixelIconProps) {
  return (
    <svg
      width={size}
      height={size}
      viewBox="0 0 16 16"
      shapeRendering="crispEdges"
      fill="none"
      aria-hidden="true"
      className={className}
    >
      <rect x="2" y="1" width="11" height="3" fill="#eab949" />
      <rect x="1" y="2" width="1" height="2" fill="#1a2628" />
      <rect x="2" y="1" width="11" height="1" fill="#1a2628" />
      <rect x="13" y="2" width="1" height="2" fill="#1a2628" />
      <rect x="2" y="4" width="11" height="1" fill="#1a2628" />
      {/* Paper body */}
      <rect x="3" y="5" width="9" height="7" fill="#eef3f2" />
      <rect x="2" y="5" width="1" height="7" fill="#1a2628" />
      <rect x="12" y="5" width="1" height="7" fill="#1a2628" />
      {/* Ink lines */}
      <rect x="4" y="6" width="6" height="1" fill="#7c9193" />
      <rect x="4" y="8" width="5" height="1" fill="#7c9193" />
      <rect x="4" y="10" width="4" height="1" fill="#328983" />
      <rect x="9" y="10" width="2" height="1" fill="#1a2628" />
      {/* Bottom roll */}
      <rect x="3" y="12" width="11" height="2" fill="#c9dad8" />
      <rect x="2" y="12" width="12" height="1" fill="#1a2628" />
      <rect x="3" y="14" width="11" height="1" fill="#1a2628" />
      <rect x="14" y="12" width="1" height="2" fill="#1a2628" />
    </svg>
  );
}

/** 8-bit antique gold coin icon. */
export function PixelCoin({ size = 18, className = "" }: PixelIconProps) {
  return (
    <svg
      width={size}
      height={size}
      viewBox="0 0 16 16"
      shapeRendering="crispEdges"
      fill="none"
      aria-hidden="true"
      className={className}
    >
      <path
        d="M5 1h6v1h2v2h1v8h-1v2h-2v1H5v-1H3v-2H2V4h1V2h2V1z"
        fill="#1a2628"
      />
      <path
        d="M5 2h6v1h1v1h1v8h-1v1h-1v1H5v-1H4v-1H3V4h1V3h1V2z"
        fill="#eab949"
      />
      <rect x="5" y="3" width="6" height="10" fill="#f7d77d" />
      <rect x="4" y="4" width="8" height="8" fill="#f7d77d" />
      <rect x="7" y="4" width="2" height="8" fill="#b88318" />
      <rect x="6" y="5" width="4" height="1" fill="#b88318" />
      <rect x="6" y="7" width="4" height="1" fill="#b88318" />
      <rect x="6" y="10" width="4" height="1" fill="#b88318" />
      <rect x="5" y="3" width="2" height="2" fill="#fff4c4" />
    </svg>
  );
}

/** 8-bit privacy shield crest icon. */
export function PixelShield({ size = 20, className = "" }: PixelIconProps) {
  return (
    <svg
      width={size}
      height={size}
      viewBox="0 0 16 16"
      shapeRendering="crispEdges"
      fill="none"
      aria-hidden="true"
      className={className}
    >
      <path
        d="M7 1h2v1h4v1h1v5h-1v3h-1v2h-2v1H9v1H7v-1H6v-1H4v-2H3V8H2V3h1V2h4V1z"
        fill="#1a2628"
      />
      <path
        d="M7 2h2v1h3v1h1v4h-1v2h-1v2H9v1H7v-1H5v-2H4V8H3V4h1V3h3V2z"
        fill="#328983"
      />
      <rect x="4" y="4" width="4" height="5" fill="#4fa6a0" />
      <rect x="7" y="5" width="2" height="2" fill="#eab949" />
      <rect x="7" y="7" width="2" height="3" fill="#eab949" />
    </svg>
  );
}

/** 8-bit crisp checkmark icon. */
export function PixelCheck({ size = 12, className = "" }: PixelIconProps) {
  return (
    <svg
      width={size}
      height={size}
      viewBox="0 0 12 12"
      shapeRendering="crispEdges"
      fill="none"
      aria-hidden="true"
      className={className}
    >
      <rect x="1" y="6" width="2" height="2" fill="currentColor" />
      <rect x="3" y="8" width="2" height="2" fill="currentColor" />
      <rect x="5" y="6" width="2" height="2" fill="currentColor" />
      <rect x="7" y="4" width="2" height="2" fill="currentColor" />
      <rect x="9" y="2" width="2" height="2" fill="currentColor" />
    </svg>
  );
}

/** 8-bit group chat bubble with link accent for Step 2. */
export function PixelChatLink({ size = 20, className = "" }: PixelIconProps) {
  return (
    <svg
      width={size}
      height={size}
      viewBox="0 0 16 16"
      shapeRendering="crispEdges"
      fill="none"
      aria-hidden="true"
      className={className}
    >
      <path d="M2 2h12v1h1v8h-1v1H7l-3 3v-3H2v-1H1V3h1V2z" fill="#1a2628" />
      <rect x="2" y="3" width="12" height="8" fill="#eef3f2" />
      <rect x="4" y="11" width="3" height="1" fill="#eef3f2" />
      <rect x="4" y="12" width="2" height="1" fill="#eef3f2" />
      <rect x="4" y="5" width="4" height="1" fill="#328983" />
      <rect x="4" y="8" width="4" height="1" fill="#328983" />
      <rect x="3" y="6" width="1" height="2" fill="#328983" />
      <rect x="8" y="5" width="4" height="1" fill="#eab949" />
      <rect x="8" y="8" width="4" height="1" fill="#eab949" />
      <rect x="12" y="6" width="1" height="2" fill="#eab949" />
      <rect x="6" y="6" width="4" height="2" fill="#1a2628" />
    </svg>
  );
}

/** 8-bit gold treasure chest / coin pouch for Step 3. */
export function PixelChest({ size = 20, className = "" }: PixelIconProps) {
  return (
    <svg
      width={size}
      height={size}
      viewBox="0 0 16 16"
      shapeRendering="crispEdges"
      fill="none"
      aria-hidden="true"
      className={className}
    >
      <path d="M2 3h12v1h1v9h-1v1H2v-1H1V4h1V3z" fill="#1a2628" />
      <rect x="2" y="4" width="12" height="3" fill="#eab949" />
      <rect x="2" y="5" width="12" height="1" fill="#f7d77d" />
      <rect x="2" y="7" width="12" height="1" fill="#1a2628" />
      <rect x="2" y="8" width="12" height="5" fill="#328983" />
      <rect x="2" y="8" width="12" height="1" fill="#4fa6a0" />
      <rect x="4" y="4" width="1" height="9" fill="#1a2628" />
      <rect x="11" y="4" width="1" height="9" fill="#1a2628" />
      <rect x="6" y="6" width="4" height="4" fill="#1a2628" />
      <rect x="7" y="7" width="2" height="2" fill="#f7d77d" />
    </svg>
  );
}
