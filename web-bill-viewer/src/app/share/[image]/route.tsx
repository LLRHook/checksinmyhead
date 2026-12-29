import { ImageResponse } from "next/og";

export const dynamic = "force-static";
export const dynamicParams = false;

export function generateStaticParams() {
  return [{ image: "bill.png" }, { image: "tab.png" }];
}

// Both public illustrations are rendered at build time, without a share URL.
export async function GET(
  _request: Request,
  { params }: { params: Promise<{ image: string }> },
) {
  const { image } = await params;
  if (image !== "bill.png" && image !== "tab.png") {
    return new Response(null, { status: 404 });
  }
  const tab = image === "tab.png";
  const paper =
    "M0 0H302V393l-25-16-25 16-25-16-25 16-25-16-26 16-26-16-25 16-25-16-25 16-25-16-25 16Z";
  return new ImageResponse(
    <div
      style={{
        display: "flex",
        width: "100%",
        height: "100%",
        background: "linear-gradient(110deg, #103d3c, #2a736e 74%, #328983)",
        color: "white",
      }}
    >
      <svg width="1200" height="630" viewBox="0 0 1200 630" aria-hidden="true">
        <g fill="none" stroke="#62aaa5" strokeWidth="2" opacity=".44">
          {[284, 320, 356, 392, 428].map((r) => (
            <circle key={r} cx="984" cy="300" r={r} />
          ))}
        </g>
        <g transform="translate(885 306)">
          {tab && (
            <path
              d={paper}
              fill="#9bd8cc"
              transform="rotate(-10) translate(-172 -202)"
            />
          )}
          <g transform="rotate(9) translate(-130 -203)">
            <path
              d={paper}
              fill="#103d3c"
              opacity=".35"
              transform="translate(8 14)"
            />
            <path d={paper} fill="#fffdf7" />
            <g strokeLinecap="round" strokeWidth="15">
              <path d="M42 54h87 M42 309h96 M219 309h41" stroke="#2a736e" />
              <path
                d="M42 128h108m77 0h33 M42 172h81m87 0h50 M42 216h128m57 0h33"
                stroke="#b8d9d4"
              />
            </g>
            <path
              d="M34 87h234M34 261h234"
              stroke="#85b9b2"
              strokeWidth="4"
              strokeDasharray="8 8"
            />
          </g>
        </g>
        <g transform="translate(1026 456)">
          <circle cy="10" r="86" fill="#103d3c" opacity=".3" />
          <circle r="86" fill="#ffd578" />
          <circle r="73" fill="none" stroke="#d4a843" strokeWidth="3" />
          <path
            d="M-36 0l24 24 49-53"
            fill="none"
            stroke="#103d3c"
            strokeWidth="17"
            strokeLinecap="round"
            strokeLinejoin="round"
          />
        </g>
        <path
          d="M615 82q4 36 40 40-36 4-40 40-4-36-40-40 36-4 40-40 M1110 193q3 24 27 27-24 3-27 27-3-24-27-27 24-3 27-27"
          fill="#ffd578"
        />
      </svg>
      <div
        style={{
          position: "absolute",
          left: 80,
          top: 81,
          display: "flex",
          flexDirection: "column",
        }}
      >
        <div
          style={{
            display: "flex",
            alignItems: "center",
            fontSize: 45,
            letterSpacing: -1.5,
            WebkitTextStroke: "1.2px white",
          }}
        >
          <svg
            width="64"
            height="64"
            viewBox="0 0 64 64"
            style={{ marginRight: 17 }}
            aria-hidden="true"
          >
            <rect width="64" height="64" rx="18" fill="#fff" />
            <path
              d="M18 13h28v38l-7-5-7 5-7-5-7 5ZM26 26h12m-12 9h8"
              stroke="#2a736e"
              fill="none"
              strokeWidth="4"
              strokeLinejoin="round"
              strokeLinecap="round"
            />
          </svg>
          Billington
        </div>
        <div
          style={{
            display: "flex",
            flexDirection: "column",
            marginTop: tab ? 93 : 74,
            fontSize: tab ? 102 : 122,
            letterSpacing: -1.5,
            lineHeight: 1.04,
            WebkitTextStroke: "4px white",
          }}
        >
          <span>{tab ? "One tab for" : "Split the"}</span>
          <span style={{ color: "#ffe3a4", WebkitTextStroke: "4px #ffe3a4" }}>
            {tab ? "the group." : "check."}
          </span>
        </div>
      </div>
    </div>,
    { width: 1200, height: 630 },
  );
}
