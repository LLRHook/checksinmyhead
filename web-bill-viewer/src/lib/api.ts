import { allocateBillUSDShareAmounts } from "./currency";

export interface ItemDetail {
  name: string;
  amount: number;
  is_shared: boolean;
}

export interface ItemAssignment {
  person_name: string;
  percentage: number;
}

export interface PersonShare {
  id: number;
  person_name: string;
  items: ItemDetail[];
  subtotal: number;
  tax_share: number;
  tip_share: number;
  total: number;
  paid: boolean;
}

export interface BillItem {
  id: number;
  name: string;
  price: number;
  split_ways?: number;
  updated_at?: string;
  assignments?: ItemAssignment[];
}

export interface PaymentMethod {
  name: string;
  identifier: string;
}

export interface Bill {
  id: number;
  lazy_mode?: boolean;
  name: string;
  subtotal: number;
  tax: number;
  tax_included?: boolean;
  service_charge?: number;
  tip_amount: number;
  tip_percentage: number;
  total: number;
  currency_code?: string;
  usd_exchange_rate?: number;
  usd_total?: number;
  settlement_currency?: string;
  settlement_exchange_rate?: number;
  settlement_total?: number;
  card_override_total?: number;
  display_currency?: string;
  display_total?: number;
  exchange_rate?: number;
  exchange_rate_source?: string;
  exchange_rate_date?: string;
  expires_at?: string;
  date: string;
  payment_methods: PaymentMethod[];
  items: BillItem[];
  person_shares: PersonShare[];
  paid_by_member_id?: number;
  paid_by_name?: string;
}

export interface TabPayment {
  id: number;
  tab_id: number;
  from: string;
  to: string;
  amount: number;
  created_at: string;
}

export interface TabPersonLedger {
  person_name: string;
  paid: number;
  ate: number;
  settled_out: number;
  settled_in: number;
  net: number;
  payment_methods?: PaymentMethod[];
}

export interface Tab {
  id: number;
  name: string;
  description: string;
  bills: Bill[];
  payments?: TabPayment[];
  total_amount: number;
  display_currency?: string;
  finalized: boolean;
  finalized_at: string | null;
  expires_at?: string;
  created_at: string;
  net_balances: NetBalance[];
  direct_balances?: NetBalance[];
  person_ledgers?: TabPersonLedger[];
  unclaimed_item_count?: number;
  unclaimed_total?: number;
}

export interface TabSettlement {
  id: number;
  tab_id: number;
  person_name: string;
  amount: number;
  paid: boolean;
  created_at: string;
}

export interface TabPersonTotal {
  person_name: string;
  total: number;
  bill_count: number;
  all_paid: boolean;
}

export interface TabMember {
  id: number;
  tab_id: number;
  display_name: string;
  role: string;
  joined_at: string;
}

export interface NetBalance {
  from: string;
  to: string;
  amount: number;
  replaces?: string[];
  payment_methods?: PaymentMethod[];
}

export interface ParsedReceipt {
  vendor?: string;
  currency_code?: string | null;
  currency_symbol?: string | null;
  currency_confidence?: number | null;
  items: { name: string; price: number; quantity?: number }[];
  subtotal?: number | null;
  tax?: number | null;
  tax_included?: boolean;
  service_charge?: number | null;
  tip?: number | null;
  total?: number | null;
}

const API_BASE_URL = process.env.NEXT_PUBLIC_API_URL || "http://localhost:8080";

export { API_BASE_URL };

export async function getBill(id: string, token: string): Promise<Bill> {
  return getAuthorizedResource<Bill>(`/api/bills/${id}`, token, "bill");
}

export async function getTab(id: string, token: string): Promise<Tab> {
  return getAuthorizedResource<Tab>(`/api/tabs/${id}`, token, "tab");
}

export async function createTab(payload: {
  name: string;
  display_currency?: string;
  description?: string;
}): Promise<{
  tab_id: number;
  access_token: string;
  display_currency: string;
  share_url: string;
}> {
  const response = await fetch(`${API_BASE_URL}/api/tabs`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({
      name: payload.name,
      display_currency: (payload.display_currency || "USD").toUpperCase(),
      description: payload.description ?? "",
    }),
  });
  if (!response.ok) {
    const body = (await response.json().catch(() => ({}))) as {
      error?: string;
    };
    throw new Error(body.error || "Could not create trip link");
  }
  return response.json() as Promise<{
    tab_id: number;
    access_token: string;
    display_currency: string;
    share_url: string;
  }>;
}

async function getAuthorizedResource<T>(
  path: string,
  token: string,
  resourceName: "bill" | "tab",
): Promise<T> {
  const response = await fetch(`${API_BASE_URL}${path}`, {
    headers: { Authorization: `Bearer ${token}` },
    cache: "no-store",
  });
  if (!response.ok) {
    if (response.status === 403) throw new Error("Invalid access token");
    if (response.status === 404) {
      throw new Error(
        resourceName === "bill" ? "Bill not found" : "Tab not found",
      );
    }
    throw new Error(`Failed to fetch ${resourceName}`);
  }

  return response.json();
}

export async function deleteBill(
  billId: number | string,
  token: string,
): Promise<void> {
  const response = await fetch(`${API_BASE_URL}/api/bills/${billId}`, {
    method: "DELETE",
    headers: { Authorization: `Bearer ${token}` },
  });
  if (!response.ok) throw new Error("Failed to delete bill");
}

export async function deleteTab(
  tabId: number | string,
  token: string,
): Promise<void> {
  const response = await fetch(`${API_BASE_URL}/api/tabs/${tabId}`, {
    method: "DELETE",
    headers: { Authorization: `Bearer ${token}` },
  });
  if (!response.ok) throw new Error("Failed to delete trip");
}

export async function toggleBillItemClaim(
  billId: number,
  itemId: number,
  payload: {
    person_name: string;
    split_ways?: number;
    set_split_only?: boolean;
  },
  token: string,
): Promise<Bill> {
  const response = await fetch(
    `${API_BASE_URL}/api/bills/${billId}/items/${itemId}/claim`,
    {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        Authorization: `Bearer ${token}`,
      },
      body: JSON.stringify(payload),
    },
  );
  if (response.status === 409) {
    const body = (await response.json().catch(() => ({}))) as {
      error?: string;
    };
    throw new Error(body.error || "paid shares cannot be changed");
  }
  if (!response.ok) throw new Error("Could not update claim");
  return response.json() as Promise<Bill>;
}

export async function splitBillUnclaimed(
  billId: number,
  participants: string[] | undefined,
  token: string,
): Promise<Bill> {
  const response = await fetch(
    `${API_BASE_URL}/api/bills/${billId}/split-unclaimed`,
    {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        Authorization: `Bearer ${token}`,
      },
      body: JSON.stringify({ participants: participants ?? [] }),
    },
  );
  if (!response.ok) {
    const body = (await response.json().catch(() => ({}))) as {
      error?: string;
    };
    throw new Error(body.error || "Could not split unclaimed items");
  }
  return response.json() as Promise<Bill>;
}

export async function parseReceiptImage(file: File): Promise<ParsedReceipt> {
  const formData = new FormData();
  formData.append("image", file);
  const response = await fetch(`${API_BASE_URL}/api/receipts/parse`, {
    method: "POST",
    body: formData,
  });
  if (!response.ok) {
    const body = (await response.json().catch(() => ({}))) as {
      error?: string;
    };
    throw new Error(body.error || "Could not parse receipt photo");
  }
  return response.json() as Promise<ParsedReceipt>;
}

export async function createTabBill(
  tabId: string | number,
  payload: {
    name: string;
    paid_by_name: string;
    currency_code: string;
    subtotal?: number;
    tax?: number;
    tax_included?: boolean;
    service_charge?: number;
    tip_amount?: number;
    tip_percentage?: number;
    total: number;
    card_override_total?: number;
    split_ways?: number;
    lazy_mode?: boolean;
    payment_methods?: PaymentMethod[];
    pre_assigned_names?: string[];
    items?: { name: string; price: number; split_ways?: number }[];
  },
  token: string,
): Promise<{ bill_id: number; tab: Tab }> {
  const response = await fetch(`${API_BASE_URL}/api/tabs/${tabId}/bills`, {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      Authorization: `Bearer ${token}`,
    },
    body: JSON.stringify(payload),
  });
  if (!response.ok) {
    const body = (await response.json().catch(() => ({}))) as {
      error?: string;
    };
    throw new Error(body.error || "Could not add expense to trip");
  }
  return response.json() as Promise<{ bill_id: number; tab: Tab }>;
}

export async function updateTabBill(
  tabId: string | number,
  billId: number,
  payload: {
    name?: string;
    paid_by_name?: string;
    card_override_total?: number;
    payment_methods?: PaymentMethod[];
  },
  token: string,
): Promise<Tab> {
  const response = await fetch(
    `${API_BASE_URL}/api/tabs/${tabId}/bills/${billId}`,
    {
      method: "PATCH",
      headers: {
        "Content-Type": "application/json",
        Authorization: `Bearer ${token}`,
      },
      body: JSON.stringify(payload),
    },
  );
  if (!response.ok) throw new Error("Could not update expense");
  return response.json() as Promise<Tab>;
}

export async function removeTabBill(
  tabId: string | number,
  billId: number,
  token: string,
): Promise<void> {
  const response = await fetch(
    `${API_BASE_URL}/api/tabs/${tabId}/bills/${billId}`,
    {
      method: "DELETE",
      headers: { Authorization: `Bearer ${token}` },
    },
  );
  if (!response.ok) throw new Error("Could not remove expense");
}

export async function toggleTabBillItemClaim(
  tabId: string | number,
  billId: number,
  itemId: number,
  payload: {
    person_name: string;
    split_ways?: number;
    set_split_only?: boolean;
  },
  token: string,
): Promise<Tab> {
  const response = await fetch(
    `${API_BASE_URL}/api/tabs/${tabId}/bills/${billId}/items/${itemId}/claim`,
    {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        Authorization: `Bearer ${token}`,
      },
      body: JSON.stringify(payload),
    },
  );
  if (response.status === 409) {
    const body = (await response.json().catch(() => ({}))) as {
      error?: string;
    };
    throw new Error(body.error || "paid shares cannot be changed");
  }
  if (!response.ok) throw new Error("Could not update claim");
  return response.json() as Promise<Tab>;
}

export async function splitTabBillUnclaimed(
  tabId: string | number,
  billId: number,
  participants: string[] | undefined,
  token: string,
): Promise<Tab> {
  const response = await fetch(
    `${API_BASE_URL}/api/tabs/${tabId}/bills/${billId}/split-unclaimed`,
    {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        Authorization: `Bearer ${token}`,
      },
      body: JSON.stringify({ participants: participants ?? [] }),
    },
  );
  if (!response.ok) {
    const body = (await response.json().catch(() => ({}))) as {
      error?: string;
    };
    throw new Error(body.error || "Could not split unclaimed items");
  }
  return response.json() as Promise<Tab>;
}

export async function createTabPayment(
  tabId: string | number,
  payload: { from: string; to: string; amount: number },
  token: string,
): Promise<Tab> {
  const response = await fetch(`${API_BASE_URL}/api/tabs/${tabId}/payments`, {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      Authorization: `Bearer ${token}`,
    },
    body: JSON.stringify(payload),
  });
  if (!response.ok) throw new Error("Could not record payment");
  return response.json() as Promise<Tab>;
}

export async function deleteTabPayment(
  tabId: string | number,
  paymentId: number,
  token: string,
): Promise<Tab> {
  const response = await fetch(
    `${API_BASE_URL}/api/tabs/${tabId}/payments/${paymentId}`,
    {
      method: "DELETE",
      headers: { Authorization: `Bearer ${token}` },
    },
  );
  if (!response.ok) throw new Error("Could not undo payment");
  return response.json() as Promise<Tab>;
}

export async function getSettlements(
  id: string,
  token: string,
): Promise<TabSettlement[]> {
  return getTabCollection<TabSettlement>(id, "settlements", token);
}

export async function getTabMembers(
  id: string,
  token: string,
): Promise<TabMember[]> {
  return getTabCollection<TabMember>(id, "members", token);
}

async function getTabCollection<T>(
  id: string,
  collection: "settlements" | "members",
  token: string,
): Promise<T[]> {
  const response = await fetch(`${API_BASE_URL}/api/tabs/${id}/${collection}`, {
    headers: { Authorization: `Bearer ${token}` },
  });

  if (!response.ok) {
    return [];
  }

  return response.json();
}

export async function joinTab(
  id: string,
  token: string,
  displayName: string,
): Promise<{ display_name: string; member_token: string }> {
  const response = await fetch(`${API_BASE_URL}/api/tabs/${id}/join`, {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      Authorization: `Bearer ${token}`,
    },
    body: JSON.stringify({ display_name: displayName }),
  });
  if (!response.ok) throw new Error("Failed to join tab");
  return response.json();
}

export async function updatePersonSharePaid(
  billId: number,
  shareId: number,
  paid: boolean,
  token: string,
): Promise<void> {
  await patchPaidStatus(
    `/api/bills/${billId}/shares/${shareId}`,
    paid,
    token,
    "Failed to update share paid status",
  );
}

export async function updateTabPersonSharePaid(
  tabId: string,
  billId: number,
  shareId: number,
  paid: boolean,
  token: string,
  memberToken?: string,
): Promise<void> {
  await patchPaidStatus(
    `/api/tabs/${tabId}/bills/${billId}/shares/${shareId}/paid`,
    paid,
    token,
    "Failed to update lazy payment status",
    memberToken,
  );
}

export async function updateSettlementPaid(
  tabId: string,
  settlementId: number,
  paid: boolean,
  token: string,
): Promise<void> {
  await patchPaidStatus(
    `/api/tabs/${tabId}/settlements/${settlementId}`,
    paid,
    token,
    "Failed to update settlement paid status",
  );
}

async function patchPaidStatus(
  path: string,
  paid: boolean,
  token: string,
  failureMessage: string,
  memberToken?: string,
): Promise<void> {
  const headers: HeadersInit = {
    "Content-Type": "application/json",
    Authorization: `Bearer ${token}`,
  };
  if (memberToken) headers["X-Member-Token"] = memberToken;
  const response = await fetch(`${API_BASE_URL}${path}`, {
    method: "PATCH",
    headers,
    body: JSON.stringify({ paid }),
  });
  if (!response.ok) {
    throw new Error(failureMessage);
  }
}

export async function updateTabBillItemAssignmentsBatch(
  tabId: string,
  billId: number,
  updates: {
    item_id: number;
    split_ways?: number;
    expected_updated_at?: string;
    assignments: ItemAssignment[];
  }[],
  token: string,
  memberToken?: string,
): Promise<void> {
  const headers: HeadersInit = {
    "Content-Type": "application/json",
    Authorization: `Bearer ${token}`,
  };
  if (memberToken) headers["X-Member-Token"] = memberToken;
  const response = await fetch(
    `${API_BASE_URL}/api/tabs/${tabId}/bills/${billId}/assignments`,
    {
      method: "PATCH",
      headers,
      body: JSON.stringify({ updates }),
    },
  );
  if (response.status === 409 || response.status === 404) {
    throw new Error("item changed; refresh and try again");
  }
  if (!response.ok) throw new Error("Failed to update item assignments");
}

export async function updateLazyBillItemAssignmentsBatch(
  billId: number,
  updates: {
    item_id: number;
    split_ways?: number;
    expected_updated_at?: string;
    assignments: ItemAssignment[];
  }[],
  token: string,
): Promise<Bill> {
  const response = await fetch(
    `${API_BASE_URL}/api/bills/${billId}/assignments`,
    {
      method: "PATCH",
      headers: {
        "Content-Type": "application/json",
        Authorization: `Bearer ${token}`,
      },
      body: JSON.stringify({ updates }),
    },
  );
  if (response.status === 409 || response.status === 404) {
    throw new Error("item changed; refresh and try again");
  }
  if (!response.ok) throw new Error("Failed to update item assignments");
  return response.json() as Promise<Bill>;
}

export function computeTabPersonTotals(tab: Tab): TabPersonTotal[] {
  const totals: Record<
    string,
    { total: number; bill_count: number; all_paid: boolean }
  > = {};
  const displayNames: Record<string, string> = {};

  for (const bill of tab.bills) {
    const usdShares = allocateBillUSDShareAmounts(bill);
    for (const [index, share] of bill.person_shares.entries()) {
      const key = share.person_name.toLowerCase();
      if (!totals[key]) {
        totals[key] = { total: 0, bill_count: 0, all_paid: true };
        displayNames[key] = share.person_name;
      } else if (displayNames[key] === key && share.person_name !== key) {
        displayNames[key] = share.person_name;
      }
      totals[key].total += usdShares[index];
      totals[key].bill_count += 1;
      if (!share.paid) {
        totals[key].all_paid = false;
      }
    }
  }

  return Object.entries(totals)
    .map(([key, val]) => ({
      person_name: displayNames[key],
      total: val.total,
      bill_count: val.bill_count,
      all_paid: val.all_paid,
    }))
    .sort((a, b) =>
      a.person_name.localeCompare(b.person_name, undefined, {
        sensitivity: "base",
      }),
    );
}

export async function getTabDisplayRate(
  displayCurrency?: string,
): Promise<{ currency: string; rate: number }> {
  const code = displayCurrency?.trim().toUpperCase() || "USD";
  if (code === "USD" || code.length !== 3) {
    return { currency: "USD", rate: 1 };
  }

  try {
    const res = await fetch(
      `${API_BASE_URL}/api/currency/rate?from=USD&to=${encodeURIComponent(code)}`,
      { next: { revalidate: 3600 } },
    );
    if (res.ok) {
      const data = (await res.json()) as { rate?: number; value?: number };
      const value = data.rate ?? data.value;
      if (typeof value === "number" && Number.isFinite(value) && value > 0) {
        return { currency: code, rate: value };
      }
    }
  } catch {
    // Fall through to keyless Frankfurter fallback.
  }

  try {
    const res = await fetch(
      `https://api.frankfurter.dev/v2/rate/USD/${encodeURIComponent(code)}`,
      { next: { revalidate: 3600 } },
    );
    if (res.ok) {
      const data = (await res.json()) as { rate?: number };
      if (
        typeof data.rate === "number" &&
        Number.isFinite(data.rate) &&
        data.rate > 0
      ) {
        return { currency: code, rate: data.rate };
      }
    }
  } catch {
    // Safe fallback to USD so we never relabel USD amounts with another symbol.
  }

  return { currency: "USD", rate: 1 };
}

export function resolveBillPayerName(
  bill: Bill,
  members: TabMember[],
): string | null {
  const explicit = bill.paid_by_name?.trim();
  if (explicit) return explicit;
  if (bill.paid_by_member_id != null) {
    const match = members.find((m) => m.id === bill.paid_by_member_id);
    if (match?.display_name?.trim()) return match.display_name.trim();
  }
  return null;
}

export function computeFallbackTabNetBalances(
  tab: Tab,
  members: TabMember[],
): NetBalance[] {
  if ((tab.net_balances ?? []).length > 0) {
    return tab.net_balances;
  }

  const nets = new Map<string, number>();
  const displayNames = new Map<string, string>();

  const rememberName = (name: string) => {
    const key = name.toLowerCase();
    const existing = displayNames.get(key);
    if (!existing || (existing === key && name !== key)) {
      displayNames.set(key, name);
    }
    return key;
  };

  for (const bill of tab.bills) {
    const payerName = resolveBillPayerName(bill, members);
    if (!payerName) continue;

    const payerKey = rememberName(payerName);
    const usdShares = allocateBillUSDShareAmounts(bill);
    for (const [index, share] of bill.person_shares.entries()) {
      const cents = Math.round((usdShares[index] ?? 0) * 100);
      if (cents <= 0) continue;
      const personKey = rememberName(share.person_name);
      nets.set(payerKey, (nets.get(payerKey) ?? 0) + cents);
      nets.set(personKey, (nets.get(personKey) ?? 0) - cents);
    }
  }

  const creditors: { name: string; amount: number }[] = [];
  const debtors: { name: string; amount: number }[] = [];
  for (const [key, net] of nets.entries()) {
    if (net >= 1) {
      creditors.push({ name: displayNames.get(key) ?? key, amount: net });
    } else if (net <= -1) {
      debtors.push({ name: displayNames.get(key) ?? key, amount: -net });
    }
  }

  creditors.sort((a, b) => b.amount - a.amount);
  debtors.sort((a, b) => b.amount - a.amount);

  const balances: NetBalance[] = [];
  let ci = 0;
  let di = 0;
  while (ci < creditors.length && di < debtors.length) {
    const amt = Math.min(creditors[ci].amount, debtors[di].amount);
    if (amt > 0) {
      balances.push({
        from: debtors[di].name,
        to: creditors[ci].name,
        amount: amt / 100,
      });
    }
    creditors[ci].amount -= amt;
    debtors[di].amount -= amt;
    if (creditors[ci].amount === 0) ci++;
    if (debtors[di].amount === 0) di++;
  }

  return balances;
}
