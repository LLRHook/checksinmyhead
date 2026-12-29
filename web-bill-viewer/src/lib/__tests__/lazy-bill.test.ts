import { describe, expect, it } from "vitest";
import {
  computeLazyPersonPreview,
  formatItemClaimSubtitle,
  isLazyItemPaid,
  isLazyItemSelectionLocked,
  itemSlotSummary,
  lazyAssignmentsEqual,
  lazyBillPaidTotal,
  lazyBillRemainingCurrency,
  lazyBillRemainingTotal,
  updateLazyAssignmentDraft,
} from "../lazy-bill";

describe("updateLazyAssignmentDraft", () => {
  it("keeps the item version from the first edit through later refreshes", () => {
    const first = updateLazyAssignmentDraft(null, 7, [], "version-1");
    const refreshed = updateLazyAssignmentDraft(
      first,
      7,
      [{ person_name: "Alex", percentage: 50 }],
      "version-2",
    );

    expect(refreshed[7]).toEqual({
      assignments: [{ person_name: "Alex", percentage: 50 }],
      expectedUpdatedAt: "version-1",
    });
  });

  it("does not treat a later refreshed version as the original when missing", () => {
    const first = updateLazyAssignmentDraft(null, 7, [], undefined);
    const refreshed = updateLazyAssignmentDraft(
      first,
      7,
      [{ person_name: "Alex", percentage: 50 }],
      "version-2",
    );

    expect(refreshed[7].expectedUpdatedAt).toBeUndefined();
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

describe("isLazyItemSelectionLocked", () => {
  it("locks unclaimed items after the current share is paid", () => {
    expect(isLazyItemSelectionLocked(false, true)).toBe(true);
  });
});

describe("lazyAssignmentsEqual", () => {
  it("compares shares without depending on participant ordering", () => {
    expect(
      lazyAssignmentsEqual(
        [
          { person_name: "Alex", percentage: 40 },
          { person_name: "Sam", percentage: 60 },
        ],
        [
          { person_name: "Sam", percentage: 60 },
          { person_name: "Alex", percentage: 40 },
        ],
      ),
    ).toBe(true);
  });
});

describe("lazyBillPaidTotal and computeLazyPersonPreview", () => {
  const bill37 = {
    subtotal: 152.6,
    tax: 15.26,
    tip_amount: 27.47,
    total: 195.33,
    items: [
      { id: 1, name: "COKE", price: 4.25, assignments: [] },
      {
        id: 2,
        name: "FRIES",
        price: 6.0,
        assignments: [{ person_name: "Gurj", percentage: 100 }],
      },
      {
        id: 3,
        name: "BACON BURGER SOLO",
        price: 8.65,
        assignments: [{ person_name: "Gurj", percentage: 100 }],
      },
    ],
    person_shares: [
      {
        id: 10,
        person_name: "Gurj",
        items: [],
        subtotal: 14.65,
        tax_share: 1.47,
        tip_share: 2.64,
        total: 18.76,
        paid: true,
      },
    ],
  };

  it("reconciles paid total plus remaining total to the full bill total", () => {
    expect(lazyBillPaidTotal(bill37)).toBe(18.76);
    expect(lazyBillRemainingTotal(bill37)).toBe(176.57);
    expect(
      Math.round(
        (lazyBillPaidTotal(bill37) + lazyBillRemainingTotal(bill37)) * 100,
      ) / 100,
    ).toBe(195.33);
  });

  it("apportions tax and tip against the full receipt subtotal for new claimants", () => {
    const preview = computeLazyPersonPreview(bill37, "Sam", {
      1: {
        assignments: [{ person_name: "Sam", percentage: 100 }],
      },
    });
    expect(preview).toEqual({
      id: 0,
      person_name: "Sam",
      subtotal: 4.25,
      tax_share: 0.43,
      tip_share: 0.77,
      total: 5.45,
      paid: false,
    });
  });

  it("apportions tax and tip proportionally for Bill #37 paid items", () => {
    const emptyBill = { ...bill37, person_shares: [] };
    const preview = computeLazyPersonPreview(emptyBill, "Gurj", null);
    expect(preview?.subtotal).toBe(14.65);
    expect(preview?.tax_share).toBe(1.47);
    expect(preview?.tip_share).toBe(2.64);
    expect(preview?.total).toBe(18.76);
  });

  it("updates preview totals immediately when a returning claimant edits drafts", () => {
    const returningBill = {
      ...bill37,
      person_shares: [{ ...bill37.person_shares[0], paid: false }],
    };
    const preview = computeLazyPersonPreview(returningBill, "Gurj", {
      1: {
        assignments: [{ person_name: "Gurj", percentage: 100 }],
      },
    });
    expect(preview?.subtotal).toBe(18.9);
    expect(preview?.tax_share).toBe(1.89);
    expect(preview?.tip_share).toBe(3.4);
    expect(preview?.total).toBe(24.19);
  });

  it("returns zeroed totals when draft removes all items", () => {
    const returningBill = {
      ...bill37,
      person_shares: [{ ...bill37.person_shares[0], paid: false }],
    };
    const preview = computeLazyPersonPreview(returningBill, "Gurj", {
      2: { assignments: [] },
      3: { assignments: [] },
    });
    expect(preview?.total).toBe(0);
    expect(preview?.subtotal).toBe(0);
  });
});

describe("itemSlotSummary and tax-included lazy previews", () => {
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

  it("does not double-tax receipts marked tax_included", () => {
    const swissBill = {
      currency_code: "CHF",
      subtotal: 100,
      tax: 8.1,
      tax_included: true,
      service_charge: 5,
      tip_amount: 0,
      items: [{ id: 1, name: "Fondue", price: 100, assignments: [] }],
      person_shares: [],
    };
    const preview = computeLazyPersonPreview(swissBill, "Alex", {
      1: { assignments: [{ person_name: "Alex", percentage: 100 }] },
    });
    expect(preview?.subtotal).toBe(100);
    expect(preview?.tax_share).toBe(5);
    expect(preview?.total).toBe(105);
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
});
