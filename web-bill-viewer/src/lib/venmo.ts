/**
 * Venmo deeplink utility.
 *
 * Uses the `venmo://` custom URL scheme to open the Venmo app directly,
 * bypassing universal link issues where clicking a venmo.com link from
 * a webpage navigates to the website instead of opening the app.
 */

function cleanUsername(username: string): string {
  return username.replace(/^@/, "");
}

/**
 * Build a Venmo deeplink URL that opens the app directly.
 */
export function buildVenmoPayUrl(
  username: string,
  amount: string,
  note: string,
): string {
  const user = cleanUsername(username);
  const encodedNote = encodeURIComponent(note);
  return `venmo://paycharge?txn=pay&recipients=${user}&amount=${amount}&note=${encodedNote}`;
}

export function buildVenmoWebPayUrl(
  username: string,
  amount: string,
  note: string,
): string {
  const user = encodeURIComponent(cleanUsername(username));
  const encodedNote = encodeURIComponent(note);
  return `https://account.venmo.com/pay?recipients=${user}&amount=${encodeURIComponent(amount)}&note=${encodedNote}`;
}

export function resolveVenmoUrl(
  username: string,
  amount: string,
  note: string,
  userAgent?: string,
): string {
  const ua =
    userAgent ?? (typeof navigator !== "undefined" ? navigator.userAgent : "");
  const isMobile = /Android|iPhone|iPad|iPod/i.test(ua);
  return isMobile
    ? buildVenmoPayUrl(username, amount, note)
    : buildVenmoWebPayUrl(username, amount, note);
}

export function firstInitial(name: string): string {
  return Array.from(name.trim())[0]?.toUpperCase() ?? "?";
}
