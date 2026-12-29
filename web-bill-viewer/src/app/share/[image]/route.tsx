import { ImageResponse } from "next/og";

export const dynamic = "force-static";
export const dynamicParams = false;

export function generateStaticParams() {
  return [{ image: "bill.png" }, { image: "tab.png" }];
}

const DOT_POSITIONS: Array<{ x: number; y: number }> = [];
for (let y = 24; y < 630; y += 36) {
  for (let x = 24; x < 1200; x += 36) {
    DOT_POSITIONS.push({ x, y });
  }
}

// Both public illustrations are rendered at build time, without a share URL or
// any external network fetches.
export async function GET(
  _request: Request,
  { params }: { params: Promise<{ image: string }> },
) {
  const { image } = await params;
  if (image !== "bill.png" && image !== "tab.png") {
    return new Response(null, { status: 404 });
  }
  const tab = image === "tab.png";
  const paperPath =
    "M0 16 L16 0 L32 16 L48 0 L64 16 L80 0 L96 16 L112 0 L128 16 L144 0 L160 16 L176 0 L192 16 L208 0 L224 16 L240 0 L256 16 L272 0 L288 16 L304 0 L320 16 L320 404 L304 420 L288 404 L272 420 L256 404 L240 420 L224 404 L208 420 L192 404 L176 420 L160 404 L144 420 L128 404 L112 420 L96 404 L80 420 L64 404 L48 420 L32 404 L16 420 L0 404 Z";

  return new ImageResponse(
    <div
      style={{
        display: "flex",
        position: "relative",
        width: "100%",
        height: "100%",
        backgroundColor: "#2b7a75",
        color: "#eef3f2",
        fontFamily: "sans-serif",
      }}
    >
      {/* Background pixel dot grid & receipt scroll artwork */}
      <svg
        width="1200"
        height="630"
        viewBox="0 0 1200 630"
        style={{ position: "absolute", top: 0, left: 0 }}
        aria-hidden="true"
      >
        <g fill="#22635f">
          {DOT_POSITIONS.map((dot) => (
            <rect
              key={`${dot.x}-${dot.y}`}
              x={dot.x}
              y={dot.y}
              width="4"
              height="4"
            />
          ))}
        </g>

        {/* Subtle framed canvas border */}
        <rect
          x="22"
          y="22"
          width="1156"
          height="586"
          fill="none"
          stroke="#1a2628"
          strokeWidth="6"
        />
        <rect
          x="32"
          y="32"
          width="1136"
          height="566"
          fill="none"
          stroke="#4fa6a0"
          strokeWidth="2"
        />

        {/* Scroll card group on the right */}
        <g transform="translate(760 100)">
          {tab && (
            <g transform="translate(-44 26)">
              <path d={paperPath} fill="#1a2628" transform="translate(10 10)" />
              <path
                d={paperPath}
                fill="#c9dad8"
                stroke="#1a2628"
                strokeWidth="6"
              />
              <rect x="28" y="42" width="140" height="14" fill="#7c9193" />
              <rect x="28" y="76" width="220" height="10" fill="#9fb4b1" />
            </g>
          )}

          {/* Hard offset shadow */}
          <path d={paperPath} fill="#1a2628" transform="translate(12 12)" />
          {/* Silver-sage receipt scroll */}
          <path d={paperPath} fill="#eef3f2" stroke="#1a2628" strokeWidth="6" />

          {/* Pixel knight emblem header on the scroll */}
          <g transform="translate(28 42)">
            <rect
              x="0"
              y="0"
              width="52"
              height="52"
              fill="#2b7a75"
              stroke="#1a2628"
              strokeWidth="4"
            />
            <g transform="translate(6 6) scale(2.5)">
              <rect x="6" y="1" width="5" height="2" fill="#eab949" />
              <rect x="5" y="0" width="5" height="1" fill="#1a2628" />
              <rect x="10" y="1" width="2" height="1" fill="#1a2628" />
              <rect x="4" y="3" width="8" height="10" fill="#1a2628" />
              <rect x="3" y="6" width="10" height="5" fill="#1a2628" />
              <rect x="5" y="4" width="6" height="8" fill="#c9dad8" />
              <rect x="4" y="6" width="8" height="4" fill="#c9dad8" />
              <rect x="5" y="4" width="2" height="2" fill="#eef5f4" />
              <rect x="4" y="7" width="8" height="2" fill="#1a2628" />
              <rect x="7" y="6" width="2" height="6" fill="#eab949" />
              <rect x="5" y="7" width="2" height="1" fill="#328983" />
              <rect x="9" y="7" width="2" height="1" fill="#328983" />
              <rect x="5" y="13" width="6" height="2" fill="#328983" />
            </g>
            <rect x="70" y="10" width="128" height="14" fill="#1a2628" />
            <rect x="70" y="32" width="86" height="10" fill="#5b7274" />
          </g>

          {/* Dashed pixel divider */}
          <rect x="28" y="116" width="264" height="4" fill="#1a2628" />

          {/* Item rows */}
          <rect x="28" y="146" width="144" height="14" fill="#5b7274" />
          <rect x="226" y="146" width="66" height="14" fill="#1a2628" />

          <rect x="28" y="186" width="118" height="14" fill="#7c9193" />
          <rect x="234" y="186" width="58" height="14" fill="#1a2628" />

          <rect x="28" y="226" width="158" height="14" fill="#7c9193" />
          <rect x="220" y="226" width="72" height="14" fill="#1a2628" />

          {/* Second divider */}
          <rect x="28" y="272" width="264" height="4" fill="#9fb4b1" />

          {/* Total row */}
          <rect x="28" y="302" width="104" height="20" fill="#2b7a75" />
          <rect x="196" y="302" width="96" height="20" fill="#1a2628" />

          {/* Footer stamp bar */}
          <rect
            x="28"
            y="348"
            width="148"
            height="28"
            fill="#eab949"
            stroke="#1a2628"
            strokeWidth="4"
          />
          <rect x="44" y="358" width="116" height="8" fill="#1a2628" />
        </g>

        {/* Gold pixel check seal overlapping bottom-right of scroll */}
        <g transform="translate(1038 450)">
          <rect x="8" y="8" width="84" height="84" fill="#1a2628" />
          <rect
            x="0"
            y="0"
            width="84"
            height="84"
            fill="#eab949"
            stroke="#1a2628"
            strokeWidth="6"
          />
          <rect
            x="8"
            y="8"
            width="68"
            height="68"
            fill="none"
            stroke="#fff4c4"
            strokeWidth="4"
          />
          {/* Pixel checkmark */}
          <rect x="19" y="42" width="10" height="10" fill="#1a2628" />
          <rect x="29" y="52" width="10" height="10" fill="#1a2628" />
          <rect x="39" y="42" width="10" height="10" fill="#1a2628" />
          <rect x="49" y="32" width="10" height="10" fill="#1a2628" />
          <rect x="59" y="22" width="10" height="10" fill="#1a2628" />
        </g>

        {/* Small antique gold pixel sparkles */}
        <g fill="#eab949">
          <rect x="652" y="106" width="10" height="10" />
          <rect x="642" y="116" width="30" height="10" />
          <rect x="652" y="126" width="10" height="10" />
          <rect x="1104" y="164" width="8" height="8" />
          <rect x="1096" y="172" width="24" height="8" />
          <rect x="1104" y="180" width="8" height="8" />
        </g>
      </svg>

      {/* Left-hand editorial copy block */}
      <div
        style={{
          display: "flex",
          flexDirection: "column",
          position: "absolute",
          left: 78,
          top: 84,
          width: 600,
        }}
      >
        {/* Crest badge */}
        <div
          style={{
            display: "flex",
            alignItems: "center",
            alignSelf: "flex-start",
            backgroundColor: "#eef3f2",
            border: "5px solid #1a2628",
            boxShadow: "6px 6px 0px #1a2628",
            padding: "10px 18px",
            gap: 14,
          }}
        >
          <svg width="36" height="36" viewBox="0 0 16 16" aria-hidden="true">
            <rect x="6" y="1" width="5" height="2" fill="#eab949" />
            <rect x="5" y="0" width="5" height="1" fill="#1a2628" />
            <rect x="4" y="3" width="8" height="10" fill="#1a2628" />
            <rect x="3" y="6" width="10" height="5" fill="#1a2628" />
            <rect x="5" y="4" width="6" height="8" fill="#c9dad8" />
            <rect x="4" y="6" width="8" height="4" fill="#c9dad8" />
            <rect x="4" y="7" width="8" height="2" fill="#1a2628" />
            <rect x="7" y="6" width="2" height="6" fill="#eab949" />
            <rect x="5" y="7" width="2" height="1" fill="#328983" />
            <rect x="9" y="7" width="2" height="1" fill="#328983" />
            <rect x="5" y="13" width="6" height="2" fill="#328983" />
          </svg>
          <span
            style={{
              fontSize: 28,
              fontWeight: 800,
              color: "#1a2628",
              letterSpacing: 1.5,
              textTransform: "uppercase",
            }}
          >
            Billington
          </span>
        </div>

        {/* Main headline */}
        <div
          style={{
            display: "flex",
            flexDirection: "column",
            marginTop: 58,
            fontSize: tab ? 82 : 98,
            fontWeight: 900,
            lineHeight: 1.02,
            letterSpacing: -2,
            color: "#ffffff",
          }}
        >
          <span>{tab ? "One trip," : "Split the"}</span>
          <span style={{ color: "#eab949" }}>
            {tab ? "zero signup." : "check."}
          </span>
        </div>

        {/* Gold accent rule */}
        <div
          style={{
            width: 112,
            height: 8,
            backgroundColor: "#eab949",
            border: "2px solid #1a2628",
            marginTop: 32,
          }}
        />

        {/* Casual subtitle */}
        <div
          style={{
            display: "flex",
            marginTop: 24,
            fontSize: 28,
            fontWeight: 600,
            color: "#eef3f2",
            lineHeight: 1.35,
          }}
        >
          {tab
            ? "Add receipts. See who owes what."
            : "Tap what you had. No account needed."}
        </div>
      </div>
    </div>,
    { width: 1200, height: 630 },
  );
}
