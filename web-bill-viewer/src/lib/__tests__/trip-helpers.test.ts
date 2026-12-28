import { afterEach, describe, expect, it, vi } from "vitest";
import {
  computeFallbackTabNetBalances,
  getTabDisplayRate,
  type Tab,
} from "../api";
import { firstInitial, resolveVenmoUrl } from "../venmo";

describe("trip helpers", () => {
  afterEach(() => {
    vi.restoreAllMocks();
  });

  it("extracts Unicode-safe initials with fallback", () => {
    expect(firstInitial("alice")).toBe("A");
    expect(firstInitial("   ")).toBe("?");
    expect(firstInitial("")).toBe("?");
    expect(firstInitial("élan")).toBe("É");
  });

  it("resolves Venmo URLs for mobile and desktop user agents", () => {
    const mobile = resolveVenmoUrl(
      "@alice",
      "12.50",
      "Dinner",
      "Mozilla/5.0 (iPhone; CPU iPhone OS 18_3 like Mac OS X)",
    );
    const desktop = resolveVenmoUrl(
      "@alice",
      "12.50",
      "Dinner",
      "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7)",
    );
    expect(mobile).toContain("venmo://paycharge?txn=pay&recipients=alice");
    expect(desktop).toContain(
      "https://account.venmo.com/pay?recipients=alice&amount=12.50",
    );
  });

  it("computes simplified fallback net balances from paid_by_name and member IDs", () => {
    const tab: Tab = {
      id: 1,
      name: "Vegas",
      description: "",
      total_amount: 180,
      finalized: false,
      finalized_at: null,
      created_at: "2026-12-28T00:00:00Z",
      net_balances: [],
      bills: [
        {
          id: 10,
          name: "Dinner",
          subtotal: 120,
          tax: 0,
          tip_amount: 0,
          tip_percentage: 0,
          total: 120,
          date: "2026-12-27T00:00:00Z",
          payment_methods: [],
          items: [],
          paid_by_member_id: 1,
          person_shares: [
            {
              id: 1,
              person_name: "Alice",
              items: [],
              subtotal: 40,
              tax_share: 0,
              tip_share: 0,
              total: 40,
              paid: false,
            },
            {
              id: 2,
              person_name: "Bob",
              items: [],
              subtotal: 40,
              tax_share: 0,
              tip_share: 0,
              total: 40,
              paid: false,
            },
            {
              id: 3,
              person_name: "Carlos",
              items: [],
              subtotal: 40,
              tax_share: 0,
              tip_share: 0,
              total: 40,
              paid: false,
            },
          ],
        },
        {
          id: 11,
          name: "Uber",
          subtotal: 60,
          tax: 0,
          tip_amount: 0,
          tip_percentage: 0,
          total: 60,
          date: "2026-12-28T00:00:00Z",
          payment_methods: [],
          items: [],
          paid_by_name: "Carlos",
          person_shares: [
            {
              id: 4,
              person_name: "Alice",
              items: [],
              subtotal: 20,
              tax_share: 0,
              tip_share: 0,
              total: 20,
              paid: false,
            },
            {
              id: 5,
              person_name: "Bob",
              items: [],
              subtotal: 20,
              tax_share: 0,
              tip_share: 0,
              total: 20,
              paid: false,
            },
            {
              id: 6,
              person_name: "Carlos",
              items: [],
              subtotal: 20,
              tax_share: 0,
              tip_share: 0,
              total: 20,
              paid: false,
            },
          ],
        },
      ],
    };

    const balances = computeFallbackTabNetBalances(tab, [
      {
        id: 1,
        tab_id: 1,
        display_name: "Alice",
        role: "creator",
        joined_at: "2026-12-27T00:00:00Z",
      },
    ]);

    expect(balances).toEqual([{ from: "Bob", to: "Alice", amount: 60 }]);
  });

  it("falls back safely to USD rate 1 when currency providers fail", async () => {
    vi.stubGlobal(
      "fetch",
      vi.fn().mockRejectedValue(new Error("network down")),
    );
    const result = await getTabDisplayRate("EUR");
    expect(result).toEqual({ currency: "USD", rate: 1 });
  });
});
