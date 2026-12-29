import BillyMark from "@/components/BillyMark";

export default function Loading() {
  return (
    <div className="pixel-canvas min-h-screen flex items-center justify-center px-4">
      <div className="pixel-card px-8 py-6 text-center">
        <BillyMark size={36} className="mx-auto mb-3 animate-pulse" />
        <p className="font-pixel text-[11px] uppercase text-[var(--text-secondary)]">
          Loading receipt...
        </p>
      </div>
    </div>
  );
}
