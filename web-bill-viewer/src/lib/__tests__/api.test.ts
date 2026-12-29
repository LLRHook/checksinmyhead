import { beforeEach, describe, expect, it, vi } from "vitest";
import type { Bill } from "../api";
import { getBill, getTab, updatePersonSharePaid } from "../api";

beforeEach(() => {
  vi.restoreAllMocks();
  vi.unstubAllGlobals();
});

describe("getBill", () => {
  it("throws on 403", async () => {
    vi.stubGlobal(
      "fetch",
      vi.fn().mockResolvedValue({ ok: false, status: 403 }),
    );

    await expect(getBill("1", "bad-token")).rejects.toThrow(
      "Invalid access token",
    );
  });

  it("throws on 404", async () => {
    vi.stubGlobal(
      "fetch",
      vi.fn().mockResolvedValue({ ok: false, status: 404 }),
    );

    await expect(getBill("999", "token")).rejects.toThrow("Bill not found");
  });

  it("returns data on success", async () => {
    const mockBill: Bill = {
      id: 1,
      name: "Dinner",
      subtotal: 100,
      tax: 8,
      tip_amount: 20,
      tip_percentage: 20,
      total: 128,
      date: "2025-01-01",
      payment_methods: [{ name: "Venmo", identifier: "@user" }],
      items: [],
      person_shares: [],
    };

    vi.stubGlobal(
      "fetch",
      vi.fn().mockResolvedValue({
        ok: true,
        status: 200,
        json: () => Promise.resolve(mockBill),
      }),
    );

    const result = await getBill("1", "valid-token");
    expect(result).toEqual(mockBill);
  });
});

describe("getTab", () => {
  it("throws on 500", async () => {
    vi.stubGlobal(
      "fetch",
      vi.fn().mockResolvedValue({ ok: false, status: 500 }),
    );

    await expect(getTab("1", "token")).rejects.toThrow("Failed to fetch tab");
  });
});

describe("updatePersonSharePaid", () => {
  it("sends PATCH with correct body", async () => {
    const mockFetch = vi.fn().mockResolvedValue({ ok: true });
    vi.stubGlobal("fetch", mockFetch);

    await updatePersonSharePaid(1, 5, true, "test-token");

    expect(mockFetch).toHaveBeenCalledWith(
      expect.stringContaining("/api/bills/1/shares/5"),
      expect.objectContaining({
        method: "PATCH",
        body: JSON.stringify({ paid: true }),
      }),
    );
  });

  it("throws on failure", async () => {
    vi.stubGlobal(
      "fetch",
      vi.fn().mockResolvedValue({ ok: false, status: 500 }),
    );

    await expect(updatePersonSharePaid(1, 5, true, "token")).rejects.toThrow();
  });
});
