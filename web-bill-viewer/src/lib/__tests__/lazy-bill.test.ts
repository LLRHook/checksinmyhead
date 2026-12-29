import { describe, expect, it } from "vitest";
import {
  clampSplitWays,
  formatItemClaimSubtitle,
  formatShortNames,
  formatSplitBadge,
  formatSplitLabel,
  isLazyItemPaid,
  itemSlotSummary,
  lazyBillPaidTotal,
  lazyBillRemainingCurrency,
  lazyBillRemainingTotal,
} from "../lazy-bill";

describe("formatShortNames", () => {
  it("formats 1, 2, and 3+ claimants concisely", () => {
    expect(formatShortNames([])).toBe("");
    expect(formatShortNames([{ person_name: "Alex", percentage: 100 }])).toBe(
      "Alex",
    );
    expect(
      formatShortNames([
        { person_name: "Alex", percentage: 50 },
        { person_name: "Maya", percentage: 50 },
      ]),
    ).toBe("Alex & Maya");
    expect(
      formatShortNames([
        { person_name: "Alex", percentage: 34 },
        { person_name: "Maya", percentage: 33 },
        { person_name: "Sam", percentage: 33 },
      ]),
    ).toBe("Alex +2");
  });
});

describe("lazyBillRemainingTotal", () => {
  it("subtracts paid shares while keeping unclaimed amounts due", () => {
    expect(
      lazyBillRemainingTotal({
        total: 54.18,
        person_shares: [
          { total: 12.34, paid: true },
          { total: 20.0, paid: false },
        ],
      }),
    ).toBe(41.84);
  });

  it("converts the remaining amount to the selected display currency", () => {
    expect(
      lazyBillRemainingTotal({
        total: 50,
        exchange_rate: 1.25,
        person_shares: [{ total: 10, paid: true }],
      }),
    ).toBe(50);
  });

  it("never shows a negative remaining balance", () => {
    expect(
      lazyBillRemainingTotal({
        total: 20,
        person_shares: [{ total: 25, paid: true }],
      }),
    ).toBe(0);
  });

  it("reconciles paid total plus remaining total to the full bill total", () => {
    const bill37 = {
      total: 195.33,
      person_shares: [{ total: 18.76, paid: true }],
    };
    expect(lazyBillPaidTotal(bill37)).toBe(18.76);
    expect(lazyBillRemainingTotal(bill37)).toBe(176.57);
    expect(
      Math.round(
        (lazyBillPaidTotal(bill37) + lazyBillRemainingTotal(bill37)) * 100,
      ) / 100,
    ).toBe(195.33);
  });
});

describe("lazyBillRemainingCurrency", () => {
  it("uses the currency that the remaining total was converted into", () => {
    expect(
      lazyBillRemainingCurrency({
        total: 50,
        display_total: 46,
        currency_code: "USD",
        display_currency: "EUR",
        person_shares: [],
      }),
    ).toBe("EUR");
  });
});

describe("isLazyItemPaid", () => {
  it("marks an item paid when its assigned share is paid", () => {
    expect(
      isLazyItemPaid(
        [{ person_name: "Alex", percentage: 100 }],
        [{ person_name: "alex", paid: true }],
      ),
    ).toBe(true);
  });

  it("keeps unclaimed and partly paid split items unpaid", () => {
    const shares = [
      { person_name: "Alex", paid: true },
      { person_name: "Sam", paid: false },
    ];
    expect(isLazyItemPaid([], shares)).toBe(false);
    expect(
      isLazyItemPaid(
        [
          { person_name: "Alex", percentage: 50 },
          { person_name: "Sam", percentage: 50 },
        ],
        shares,
      ),
    ).toBe(false);
  });
});

describe("itemSlotSummary and formatItemClaimSubtitle", () => {
  it("computes effective slots as max(split_ways, claimed) for Ubers", () => {
    const summary = itemSlotSummary(
      {
        price: 45,
        split_ways: 3,
        assignments: [{ person_name: "Alex", percentage: 33.333333 }],
      },
      "USD",
    );
    expect(summary.effectiveSlots).toBe(3);
    expect(summary.claimedCount).toBe(1);
    expect(summary.openSlots).toBe(2);
    expect(summary.perSlotPrice).toBe(15);
    expect(summary.isFullyClaimed).toBe(false);
  });

  it("shows Split evenly instead of stale 2/3 after splitting unclaimed remainder", () => {
    const summary = itemSlotSummary(
      {
        price: 45,
        split_ways: 3,
        assignments: [
          { person_name: "Alex", percentage: 50 },
          { person_name: "Maya", percentage: 50 },
        ],
      },
      "USD",
    );
    expect(summary.isFullyClaimed).toBe(true);
    expect(
      formatItemClaimSubtitle(
        summary,
        "Alex & Maya",
        "$15.00",
        false,
        "Tap to claim",
      ),
    ).toBe("Split evenly · Alex & Maya");
  });

  it("formats casual split labels without math symbols", () => {
    expect(formatSplitLabel(1)).toBe("Just me");
    expect(formatSplitLabel(3)).toBe("3 ways");
    expect(formatSplitBadge(3)).toBe("Split 3 ways");
    expect(
      formatItemClaimSubtitle(
        itemSlotSummary({ price: 45, split_ways: 3, assignments: [] }, "USD"),
        "",
        "$15.00",
        false,
        "Tap to claim",
      ),
    ).toBe("0 of 3 claimed · $15.00 each");
    expect(
      formatItemClaimSubtitle(
        itemSlotSummary(
          {
            price: 45,
            split_ways: 3,
            assignments: [{ person_name: "Alex", percentage: 33.33 }],
          },
          "USD",
        ),
        "Alex",
        "$15.00",
        false,
        "Tap to claim",
      ),
    ).toBe("Alex (1 of 3 · $15.00 each)");
  });

  it("clamps custom split counts between 1 and 50 and formats large groups", () => {
    expect(clampSplitWays(0)).toBe(1);
    expect(clampSplitWays(-4)).toBe(1);
    expect(clampSplitWays(12)).toBe(12);
    expect(clampSplitWays(99)).toBe(50);
    expect(clampSplitWays(Number.NaN)).toBe(1);
    expect(formatSplitLabel(12)).toBe("12 ways");
    expect(formatSplitBadge(12)).toBe("Split 12 ways");
  });
});
