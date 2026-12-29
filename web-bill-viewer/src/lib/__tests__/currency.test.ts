import { describe, expect, it } from "vitest";
import type { Bill } from "../api";
import {
  billCurrencyCode,
  formatMoney,
  formatOriginalMoney,
  formatUSDMoney,
  toUSD,
} from "../currency";

function bill(overrides: Partial<Bill> = {}): Bill {
  return {
    id: 1,
    name: "Receipt",
    subtotal: 100,
    tax: 0,
    tip_amount: 0,
    tip_percentage: 0,
    total: 100,
    date: "2026-08-29",
    payment_methods: [],
    items: [],
    person_shares: [],
    ...overrides,
  };
}

describe("bill currency display", () => {
  it("formats generic bill and trip amounts through one formatter", () => {
    expect(formatMoney(12, "usd")).toBe(
      new Intl.NumberFormat(undefined, {
        style: "currency",
        currency: "USD",
        maximumFractionDigits: 2,
      }).format(12),
    );
    expect(formatMoney(12.345, "EUR")).toBe(
      new Intl.NumberFormat(undefined, {
        style: "currency",
        currency: "EUR",
        maximumFractionDigits: 2,
      }).format(12.345),
    );
  });

  it("shows the original EUR amount and converts shares to USD", () => {
    const eurBill = bill({
      currency_code: "EUR",
      usd_exchange_rate: 1.085,
      usd_total: 108.5,
    });

    expect(formatOriginalMoney(eurBill.total, eurBill)).toBe("EUR\u00a0100.00");
    expect(formatUSDMoney(108.5)).toBe("$108.50 USD");
    expect(toUSD(25, eurBill)).toBe(27.13);
  });

  it("treats legacy bills without currency fields as USD", () => {
    const legacyBill = bill();

    expect(billCurrencyCode(legacyBill)).toBe("USD");
    expect(formatOriginalMoney(legacyBill.total, legacyBill)).toBe(
      "$100.00 USD",
    );
  });

  it("formats another non-USD currency with its code", () => {
    const jpyBill = bill({
      total: 1000,
      currency_code: "JPY",
      usd_exchange_rate: 0.0068,
      usd_total: 6.8,
    });

    expect(formatOriginalMoney(jpyBill.total, jpyBill)).toBe("JPY\u00a01,000");
    expect(formatMoney(3200, "JPY")).toBe(
      new Intl.NumberFormat(undefined, {
        style: "currency",
        currency: "JPY",
        minimumFractionDigits: 0,
        maximumFractionDigits: 0,
      }).format(3200),
    );
  });
});
