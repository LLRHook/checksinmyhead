export default function Loading() {
  return (
    <div className="min-h-screen flex items-center justify-center px-4 bg-[var(--light-bg)] dark:bg-[var(--dark-bg)]">
      <div className="pixel-card rounded-xl px-8 py-6 text-center">
        <div className="w-8 h-8 border-2 border-[var(--border-light)] dark:border-[var(--border-dark)] border-t-[var(--primary)] rounded-full animate-spin mx-auto mb-3" />
        <p className="font-mono text-xs uppercase tracking-[0.12em] text-[var(--text-secondary)]">
          Loading bill...
        </p>
      </div>
    </div>
  );
}
