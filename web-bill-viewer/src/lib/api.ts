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
  expires_at?: string;
  created_at: string;
  net_balances: NetBalance[];
  direct_balances?: NetBalance[];
  person_ledgers?: TabPersonLedger[];
  unclaimed_item_count?: number;
  unclaimed_total?: number;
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

export async function updatePersonSharePaid(
  billId: number,
  shareId: number,
  paid: boolean,
  token: string,
): Promise<void> {
  const response = await fetch(
    `${API_BASE_URL}/api/bills/${billId}/shares/${shareId}`,
    {
      method: "PATCH",
      headers: {
        "Content-Type": "application/json",
        Authorization: `Bearer ${token}`,
      },
      body: JSON.stringify({ paid }),
    },
  );
  if (!response.ok) {
    throw new Error("Failed to update share paid status");
  }
}
