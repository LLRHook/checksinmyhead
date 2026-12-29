import { PixelShield } from "@/components/PixelIcons";

interface AccessErrorCardProps {
  kind: "bill" | "trip";
  reason: "missing" | "invalid";
}

export default function AccessErrorCard({
  kind,
  reason,
}: AccessErrorCardProps) {
  const isMissing = reason === "missing";
  return (
    <div className="pixel-canvas min-h-screen flex items-center justify-center px-4">
      <div className="pixel-card text-center p-9 max-w-md w-full">
        <div className="mx-auto mb-4 flex h-12 w-12 items-center justify-center rounded-[3px] border-2 border-[var(--ink-border)] bg-[var(--stamp-gold-bg)]">
          <PixelShield size={28} />
        </div>
        <span className="pixel-stamp stamp-gold">
          {isMissing ? "Link Incomplete" : "Access Denied"}
        </span>
        <h1 className="mt-3 text-xl font-bold text-[var(--accent)]">
          {isMissing ? "Open with the full link" : "This link didn't match"}
        </h1>
        <p className="mt-2 text-sm text-[var(--text-secondary)]">
          {isMissing
            ? `Ask whoever shared this ${kind} to send the complete link.`
            : `This ${kind} link may have been mistyped, revoked, or expired.`}
        </p>
      </div>
    </div>
  );
}
