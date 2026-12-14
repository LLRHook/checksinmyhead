// Uses the `venmo://` custom URL scheme to open the Venmo app directly,
// bypassing universal link issues where clicking a venmo.com link from
// a webpage navigates to the website instead of opening the app.
export function buildVenmoPayUrl(
  username: string,
  amount: string,
  note: string,
): string {
  const user = username.replace(/^@/, "");
  const encodedNote = encodeURIComponent(note);
  return `venmo://paycharge?txn=pay&recipients=${user}&amount=${amount}&note=${encodedNote}`;
}
