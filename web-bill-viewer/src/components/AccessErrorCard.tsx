import { FaLock, FaTriangleExclamation } from "react-icons/fa6";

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
    <div className="min-h-screen flex items-center justify-center px-4 bg-[var(--light-bg)] dark:bg-[var(--dark-bg)]">
      <div className="pixel-card text-center rounded-xl p-10 max-w-md">
        {isMissing ? (
          <FaLock className="text-4xl text-[var(--primary)] mb-4 mx-auto" />
        ) : (
          <FaTriangleExclamation className="text-4xl text-red-500 mb-4 mx-auto" />
        )}
        <h1 className="text-xl font-bold mb-2 text-[var(--accent)] dark:text-white">
          {isMissing ? "Access Token Required" : "Invalid Access Token"}
        </h1>
        <p className="text-sm text-[var(--text-secondary)]">
          {isMissing
            ? `This ${kind} requires a valid access token to view.`
            : `The access token provided is not valid for this ${kind}.`}
        </p>
      </div>
    </div>
  );
}
