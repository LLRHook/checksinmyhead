import type { ReactNode } from "react";
import { FaLock, FaTriangleExclamation } from "react-icons/fa6";

// Full-page card for private links that are missing a token, denied or unavailable.
export default function MessageCard({
  locked = false,
  title,
  children,
  action,
}: {
  locked?: boolean;
  title: string;
  children: ReactNode;
  action?: ReactNode;
}) {
  return (
    <div className="min-h-screen flex items-center justify-center px-4 bg-[var(--secondary)] dark:bg-[var(--dark-bg)]">
      <div className="text-center bg-[var(--card-bg-light)] dark:bg-[var(--card-bg-dark)] rounded-3xl p-12 shadow-xl dark:shadow-none dark:border dark:border-[var(--border-dark)] max-w-md">
        {locked ? (
          <FaLock className="text-5xl text-[var(--primary)] mb-6 mx-auto" />
        ) : (
          <FaTriangleExclamation className="text-5xl text-red-500 mb-6 mx-auto" />
        )}
        <h1 className="text-2xl font-bold mb-4 text-[var(--accent)] dark:text-white">
          {title}
        </h1>
        <p
          className={
            action
              ? "text-[var(--text-secondary)] mb-6"
              : "text-[var(--text-secondary)]"
          }
        >
          {children}
        </p>
        {action}
      </div>
    </div>
  );
}
