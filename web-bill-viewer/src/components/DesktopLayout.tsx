import type { ReactNode } from "react";

interface DesktopLayoutProps {
  sidebar: ReactNode;
  children: ReactNode;
}

export default function DesktopLayout({
  sidebar,
  children,
}: DesktopLayoutProps) {
  return (
    <div className="pixel-canvas min-h-screen">
      <div className="max-w-5xl mx-auto px-4 py-8 lg:px-6 lg:py-10">
        <div className="lg:grid lg:grid-cols-12 lg:gap-7">
          <aside className="lg:col-span-4 mb-7 lg:mb-0">
            <div className="lg:sticky lg:top-8">{sidebar}</div>
          </aside>
          <main className="lg:col-span-8 min-w-0">{children}</main>
        </div>
      </div>
    </div>
  );
}
