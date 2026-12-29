"use client";

import { useState } from "react";
import { FaCamera, FaPlus, FaTrash, FaXmark } from "react-icons/fa6";
import {
  createTabBill,
  type PaymentMethod,
  parseReceiptImage,
  type Tab,
} from "@/lib/api";

interface TripAddBillModalProps {
  tabId: string;
  token: string;
  tripCurrency: string;
  defaultPayerName: string;
  knownPeople: string[];
  onClose: () => void;
  onCreated: (tab: Tab) => void;
}

const CURRENCY_PRESETS = [
  "USD",
  "EUR",
  "CHF",
  "JPY",
  "GBP",
  "CAD",
  "PEN",
  "AUD",
  "MXN",
  "KRW",
];
const METHOD_NAMES = ["Venmo", "Zelle", "Cash App", "PayPal", "TWINT", "Other"];

type DraftItem = {
  id: number;
  name: string;
  price: string;
  splitWays: number;
};

export default function TripAddBillModal({
  tabId,
  token,
  tripCurrency,
  defaultPayerName,
  knownPeople,
  onClose,
  onCreated,
}: TripAddBillModalProps) {
  const [mode, setMode] = useState<"quick" | "receipt">("quick");
  const [paidBy, setPaidBy] = useState(defaultPayerName);
  const [handleType, setHandleType] = useState("Venmo");
  const [handleValue, setHandleValue] = useState(() => {
    if (typeof window === "undefined" || !defaultPayerName) return "";
    return (
      localStorage.getItem(
        `billington_handle_${defaultPayerName.toLowerCase()}`,
      ) ?? ""
    );
  });
  const [currency, setCurrency] = useState(tripCurrency.toUpperCase() || "USD");
  const [cardOverride, setCardOverride] = useState("");

  // Quick expense fields (e.g. Uber, Airbnb, train ticket)
  const [quickTitle, setQuickTitle] = useState("");
  const [quickTotal, setQuickTotal] = useState("");
  const [splitWays, setSplitWays] = useState(1);
  const [preTagged, setPreTagged] = useState<string[]>([]);

  // Receipt fields (populated by AI scan or manual rows)
  const [receiptTitle, setReceiptTitle] = useState("");
  const [items, setItems] = useState<DraftItem[]>([]);
  const [tax, setTax] = useState("0");
  const [taxIncluded, setTaxIncluded] = useState(false);
  const [serviceCharge, setServiceCharge] = useState("0");
  const [tip, setTip] = useState("0");
  const [receiptTotalOverride, setReceiptTotalOverride] = useState("");

  const [scanning, setScanning] = useState(false);
  const [submitting, setSubmitting] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const normalizedCurrency = currency.trim().toUpperCase() || "USD";
  const isForeign = normalizedCurrency !== tripCurrency.toUpperCase();

  const handleSelectPayer = (person: string) => {
    setPaidBy(person);
    const saved = localStorage.getItem(
      `billington_handle_${person.toLowerCase()}`,
    );
    if (saved) setHandleValue(saved);
  };

  const togglePreTag = (person: string) => {
    setPreTagged((curr) =>
      curr.includes(person)
        ? curr.filter((p) => p !== person)
        : [...curr, person],
    );
  };

  const handlePhotoUpload = async (file: File | null) => {
    if (!file) return;
    setScanning(true);
    setError(null);
    try {
      const parsed = await parseReceiptImage(file);
      if (parsed.vendor) setReceiptTitle(parsed.vendor);
      if (parsed.currency_code) {
        setCurrency(parsed.currency_code.toUpperCase());
      }
      setTaxIncluded(Boolean(parsed.tax_included));
      setTax(parsed.tax != null ? String(parsed.tax) : "0");
      setServiceCharge(
        parsed.service_charge != null ? String(parsed.service_charge) : "0",
      );
      setTip(parsed.tip != null ? String(parsed.tip) : "0");
      if (parsed.total != null) {
        setReceiptTotalOverride(String(parsed.total));
      }
      setItems(
        (parsed.items ?? []).map((it, idx) => ({
          id: Date.now() + idx,
          name: it.name,
          price: String(it.price),
          splitWays: 1,
        })),
      );
    } catch (caught) {
      setError(
        caught instanceof Error ? caught.message : "Could not scan receipt.",
      );
    } finally {
      setScanning(false);
    }
  };

  const addEmptyItem = () => {
    setItems((curr) => [
      ...curr,
      { id: Date.now() + curr.length, name: "", price: "", splitWays: 1 },
    ]);
  };

  const itemsSubtotal = items.reduce((sum, it) => {
    const val = Number.parseFloat(it.price);
    return sum + (Number.isFinite(val) ? val : 0);
  }, 0);
  const taxNum = Number.parseFloat(tax) || 0;
  const serviceNum = Number.parseFloat(serviceCharge) || 0;
  const tipNum = Number.parseFloat(tip) || 0;
  const computedReceiptTotal =
    itemsSubtotal + (taxIncluded ? 0 : taxNum) + serviceNum + tipNum;

  const handleSubmit = async () => {
    const cleanPayer = paidBy.trim();
    if (!cleanPayer) {
      setError("Enter who paid for this.");
      return;
    }
    if (normalizedCurrency.length !== 3) {
      setError("Use a 3-letter ISO currency code (e.g. USD, CHF, JPY, PEN).");
      return;
    }

    const paymentMethods: PaymentMethod[] = handleValue.trim()
      ? [{ name: handleType, identifier: handleValue.trim() }]
      : [];
    if (handleValue.trim()) {
      localStorage.setItem(
        `billington_handle_${cleanPayer.toLowerCase()}`,
        handleValue.trim(),
      );
    }

    const cardOverrideNum = Number.parseFloat(cardOverride);
    const validOverride =
      isForeign && Number.isFinite(cardOverrideNum) && cardOverrideNum > 0
        ? cardOverrideNum
        : undefined;

    setSubmitting(true);
    setError(null);
    try {
      if (mode === "quick") {
        const title = quickTitle.trim();
        const total = Number.parseFloat(quickTotal);
        if (!title || !Number.isFinite(total) || total <= 0) {
          setError("Enter a description and amount.");
          setSubmitting(false);
          return;
        }
        const effectiveSplit = Math.max(splitWays, preTagged.length || 1);
        const { tab } = await createTabBill(
          tabId,
          {
            name: title,
            paid_by_name: cleanPayer,
            currency_code: normalizedCurrency,
            subtotal: total,
            tax: 0,
            tax_included: true,
            service_charge: 0,
            tip_amount: 0,
            total,
            card_override_total: validOverride,
            split_ways: effectiveSplit,
            lazy_mode: true,
            payment_methods: paymentMethods,
            pre_assigned_names: preTagged,
          },
          token,
        );
        onCreated(tab);
      } else {
        const title = receiptTitle.trim() || "Trip Receipt";
        const parsedItems = items
          .map((it) => ({
            name: it.name.trim(),
            price: Number.parseFloat(it.price),
            split_ways: it.splitWays,
          }))
          .filter((it) => it.name && Number.isFinite(it.price));
        const overrideTotal = Number.parseFloat(receiptTotalOverride);
        const total =
          parsedItems.length > 0
            ? computedReceiptTotal > 0
              ? computedReceiptTotal
              : overrideTotal
            : overrideTotal;
        if (!Number.isFinite(total) || total <= 0) {
          setError("Scan a receipt or add at least one item.");
          setSubmitting(false);
          return;
        }
        const { tab } = await createTabBill(
          tabId,
          {
            name: title,
            paid_by_name: cleanPayer,
            currency_code: normalizedCurrency,
            subtotal: itemsSubtotal > 0 ? itemsSubtotal : total,
            tax: taxNum,
            tax_included: taxIncluded,
            service_charge: serviceNum,
            tip_amount: tipNum,
            total,
            card_override_total: validOverride,
            lazy_mode: true,
            payment_methods: paymentMethods,
            items: parsedItems.length > 0 ? parsedItems : undefined,
          },
          token,
        );
        onCreated(tab);
      }
    } catch (caught) {
      setError(
        caught instanceof Error ? caught.message : "Could not save expense.",
      );
      setSubmitting(false);
    }
  };

  return (
    <div className="fixed inset-0 z-50 flex items-end justify-center bg-black/50 p-0 sm:items-center sm:p-4">
      <div className="pixel-card max-h-[92vh] w-full max-w-lg overflow-y-auto rounded-t-2xl p-5 sm:rounded-xl sm:p-6">
        <div className="flex items-center justify-between gap-2 pb-3">
          <h2 className="text-lg font-bold text-[var(--accent)] dark:text-white">
            Add to trip
          </h2>
          <button
            type="button"
            onClick={onClose}
            aria-label="Close"
            className="rounded-lg p-1.5 text-[var(--text-secondary)] hover:bg-[var(--secondary)] dark:hover:bg-white/10 cursor-pointer"
          >
            <FaXmark size={16} />
          </button>
        </div>

        {/* Mode switch */}
        <div className="mb-4 grid grid-cols-2 gap-1 rounded-lg border border-[var(--border-light)] bg-[var(--secondary)] p-1 dark:border-[var(--border-dark)] dark:bg-[#0c0f0f]">
          <button
            type="button"
            onClick={() => setMode("quick")}
            className={`rounded-md py-2 font-mono text-xs font-bold cursor-pointer ${
              mode === "quick"
                ? "bg-[var(--primary)] text-white"
                : "text-[var(--text-secondary)]"
            }`}
          >
            Quick expense
          </button>
          <button
            type="button"
            onClick={() => setMode("receipt")}
            className={`rounded-md py-2 font-mono text-xs font-bold cursor-pointer ${
              mode === "receipt"
                ? "bg-[var(--primary)] text-white"
                : "text-[var(--text-secondary)]"
            }`}
          >
            Scan receipt
          </button>
        </div>

        <div className="space-y-4">
          {/* Who paid */}
          <div>
            <label
              htmlFor="payer-input"
              className="font-mono text-[11px] font-bold uppercase tracking-[0.14em] text-[var(--text-secondary)]"
            >
              Who paid?
            </label>
            <input
              id="payer-input"
              value={paidBy}
              onChange={(e) => setPaidBy(e.target.value)}
              maxLength={30}
              placeholder="Gagan"
              className="mt-1 w-full rounded-lg border-[1.5px] border-[var(--border-light)] bg-white px-3 py-2 text-sm text-[var(--accent)] focus:border-[var(--primary)] focus:outline-none dark:border-[var(--border-dark)] dark:bg-[#0c0f0f] dark:text-white"
            />
            {knownPeople.length > 0 && (
              <div className="mt-1.5 flex flex-wrap gap-1.5">
                {knownPeople.map((person) => (
                  <button
                    key={person}
                    type="button"
                    onClick={() => handleSelectPayer(person)}
                    className={`rounded-md border px-2 py-0.5 text-xs font-semibold cursor-pointer ${
                      paidBy.toLowerCase() === person.toLowerCase()
                        ? "border-[var(--primary)] bg-[var(--primary)]/10 text-[var(--primary-dark)] dark:text-[var(--primary-light)]"
                        : "border-[var(--border-light)] text-[var(--text-secondary)] dark:border-[var(--border-dark)]"
                    }`}
                  >
                    {person}
                  </button>
                ))}
              </div>
            )}
          </div>

          {/* Optional payer handle */}
          <div className="grid grid-cols-3 gap-2">
            <select
              value={handleType}
              onChange={(e) => setHandleType(e.target.value)}
              aria-label="Payment method type"
              className="rounded-lg border-[1.5px] border-[var(--border-light)] bg-white px-2.5 py-2 text-xs text-[var(--accent)] dark:border-[var(--border-dark)] dark:bg-[#0c0f0f] dark:text-white"
            >
              {METHOD_NAMES.map((m) => (
                <option key={m} value={m}>
                  {m}
                </option>
              ))}
            </select>
            <input
              value={handleValue}
              onChange={(e) => setHandleValue(e.target.value)}
              placeholder="@handle (optional)"
              className="col-span-2 rounded-lg border-[1.5px] border-[var(--border-light)] bg-white px-3 py-2 text-xs text-[var(--accent)] focus:border-[var(--primary)] focus:outline-none dark:border-[var(--border-dark)] dark:bg-[#0c0f0f] dark:text-white"
            />
          </div>

          {/* Currency + optional exact card charge override */}
          <div className="space-y-2">
            <div className="flex flex-wrap items-center gap-1.5">
              <span className="font-mono text-[11px] font-bold uppercase tracking-[0.14em] text-[var(--text-secondary)] mr-1">
                Currency:
              </span>
              {CURRENCY_PRESETS.slice(0, 7).map((code) => (
                <button
                  key={code}
                  type="button"
                  onClick={() => setCurrency(code)}
                  className={`rounded border px-2 py-0.5 font-mono text-[11px] font-bold cursor-pointer ${
                    normalizedCurrency === code
                      ? "border-[#1e2d30] bg-[var(--primary)] text-white"
                      : "border-[var(--border-light)] text-[var(--text-secondary)] dark:border-[var(--border-dark)]"
                  }`}
                >
                  {code}
                </button>
              ))}
              <input
                value={currency}
                onChange={(e) => setCurrency(e.target.value.toUpperCase())}
                maxLength={3}
                aria-label="Custom currency code"
                className="w-14 rounded border border-[var(--border-light)] bg-white px-2 py-0.5 font-mono text-[11px] uppercase text-[var(--accent)] dark:border-[var(--border-dark)] dark:bg-[#0c0f0f] dark:text-white"
              />
            </div>

            {isForeign && (
              <div>
                <label
                  htmlFor="card-override-input"
                  className="text-[11px] font-medium text-[var(--text-secondary)]"
                >
                  Exact {tripCurrency.toUpperCase()} charged on card (optional —
                  overrides live FX rate)
                </label>
                <input
                  id="card-override-input"
                  type="number"
                  step="0.01"
                  inputMode="decimal"
                  value={cardOverride}
                  onChange={(e) => setCardOverride(e.target.value)}
                  placeholder={`e.g. 64.18 ${tripCurrency.toUpperCase()}`}
                  className="mt-1 w-full rounded-lg border-[1.5px] border-[var(--border-light)] bg-white px-3 py-2 font-mono text-sm text-[var(--accent)] focus:border-[var(--primary)] focus:outline-none dark:border-[var(--border-dark)] dark:bg-[#0c0f0f] dark:text-white"
                />
              </div>
            )}
          </div>

          {mode === "quick" ? (
            <div className="receipt-rule space-y-3 pt-3">
              <div className="grid grid-cols-3 gap-2">
                <input
                  value={quickTitle}
                  onChange={(e) => setQuickTitle(e.target.value)}
                  placeholder="Uber to airport"
                  className="col-span-2 rounded-lg border-[1.5px] border-[var(--border-light)] bg-white px-3 py-2 text-sm text-[var(--accent)] focus:border-[var(--primary)] focus:outline-none dark:border-[var(--border-dark)] dark:bg-[#0c0f0f] dark:text-white"
                />
                <input
                  type="number"
                  step="0.01"
                  inputMode="decimal"
                  value={quickTotal}
                  onChange={(e) => setQuickTotal(e.target.value)}
                  placeholder="45.00"
                  className="rounded-lg border-[1.5px] border-[var(--border-light)] bg-white px-3 py-2 font-mono text-sm text-[var(--accent)] focus:border-[var(--primary)] focus:outline-none dark:border-[var(--border-dark)] dark:bg-[#0c0f0f] dark:text-white"
                />
              </div>

              <div>
                <p className="font-mono text-[11px] font-bold uppercase tracking-[0.14em] text-[var(--text-secondary)]">
                  Split between N people
                </p>
                <div className="mt-1.5 flex flex-wrap items-center gap-1.5">
                  {[1, 2, 3, 4, 5, 6].map((n) => (
                    <button
                      key={n}
                      type="button"
                      onClick={() => setSplitWays(n)}
                      className={`rounded-md border px-3 py-1.5 font-mono text-xs font-bold cursor-pointer ${
                        splitWays === n
                          ? "border-[#1e2d30] bg-[var(--primary)] text-white"
                          : "border-[var(--border-light)] bg-[var(--secondary)] text-[var(--accent)] dark:border-[var(--border-dark)] dark:bg-white/5 dark:text-white"
                      }`}
                    >
                      ÷{n}
                    </button>
                  ))}
                  {Number.parseFloat(quickTotal) > 0 && splitWays > 1 && (
                    <span className="ml-2 font-mono text-xs text-[var(--text-secondary)]">
                      {(Number.parseFloat(quickTotal) / splitWays).toFixed(2)}{" "}
                      each
                    </span>
                  )}
                </div>
              </div>

              {knownPeople.length > 0 && (
                <div>
                  <p className="text-[11px] text-[var(--text-secondary)]">
                    Pre-tag who was in (optional):
                  </p>
                  <div className="mt-1 flex flex-wrap gap-1.5">
                    {knownPeople.map((person) => {
                      const active = preTagged.includes(person);
                      return (
                        <button
                          key={person}
                          type="button"
                          onClick={() => togglePreTag(person)}
                          className={`rounded-md border px-2.5 py-1 text-xs font-semibold cursor-pointer ${
                            active
                              ? "border-[#1e2d30] bg-[var(--primary)] text-white"
                              : "border-[var(--border-light)] text-[var(--accent)] dark:border-[var(--border-dark)] dark:text-white"
                          }`}
                        >
                          {person}
                        </button>
                      );
                    })}
                  </div>
                </div>
              )}
            </div>
          ) : (
            <div className="receipt-rule space-y-3 pt-3">
              <label className="pixel-btn flex w-full cursor-pointer items-center justify-center gap-2 rounded-lg bg-[var(--secondary)] px-4 py-3 text-sm font-bold text-[var(--accent)] dark:bg-white/5 dark:text-white">
                <FaCamera size={14} className="text-[var(--primary)]" />
                {scanning ? "Reading receipt…" : "Upload or snap receipt photo"}
                <input
                  type="file"
                  accept="image/*"
                  className="hidden"
                  disabled={scanning}
                  onChange={(e) =>
                    void handlePhotoUpload(e.target.files?.[0] ?? null)
                  }
                />
              </label>

              <input
                value={receiptTitle}
                onChange={(e) => setReceiptTitle(e.target.value)}
                placeholder="Restaurant or store name"
                className="w-full rounded-lg border-[1.5px] border-[var(--border-light)] bg-white px-3 py-2 text-sm text-[var(--accent)] focus:border-[var(--primary)] focus:outline-none dark:border-[var(--border-dark)] dark:bg-[#0c0f0f] dark:text-white"
              />

              <label className="flex items-center gap-2 text-xs text-[var(--text-secondary)] cursor-pointer">
                <input
                  type="checkbox"
                  checked={taxIncluded}
                  onChange={(e) => setTaxIncluded(e.target.checked)}
                />
                Tax already included in item prices (VAT / MwSt / IGV / 内税)
              </label>

              <div className="space-y-2">
                {items.map((item) => (
                  <div key={item.id} className="flex items-center gap-1.5">
                    <input
                      value={item.name}
                      onChange={(e) =>
                        setItems((curr) =>
                          curr.map((row) =>
                            row.id === item.id
                              ? { ...row, name: e.target.value }
                              : row,
                          ),
                        )
                      }
                      placeholder="Item"
                      className="min-w-0 flex-1 rounded-md border border-[var(--border-light)] bg-white px-2.5 py-1.5 text-xs dark:border-[var(--border-dark)] dark:bg-[#0c0f0f] dark:text-white"
                    />
                    <input
                      type="number"
                      step="0.01"
                      inputMode="decimal"
                      value={item.price}
                      onChange={(e) =>
                        setItems((curr) =>
                          curr.map((row) =>
                            row.id === item.id
                              ? { ...row, price: e.target.value }
                              : row,
                          ),
                        )
                      }
                      placeholder="0.00"
                      className="w-20 rounded-md border border-[var(--border-light)] bg-white px-2 py-1.5 font-mono text-xs dark:border-[var(--border-dark)] dark:bg-[#0c0f0f] dark:text-white"
                    />
                    <button
                      type="button"
                      onClick={() =>
                        setItems((curr) =>
                          curr.filter((row) => row.id !== item.id),
                        )
                      }
                      aria-label="Remove item"
                      className="p-1.5 text-[var(--text-secondary)] hover:text-red-600 cursor-pointer"
                    >
                      <FaTrash size={11} />
                    </button>
                  </div>
                ))}
                <button
                  type="button"
                  onClick={addEmptyItem}
                  className="inline-flex items-center gap-1.5 font-mono text-xs font-bold text-[var(--primary-dark)] dark:text-[var(--primary-light)] cursor-pointer"
                >
                  <FaPlus size={10} /> Add item
                </button>
              </div>

              <div className="grid grid-cols-3 gap-2">
                <div>
                  <label
                    htmlFor="tax-in"
                    className="font-mono text-[10px] uppercase text-[var(--text-secondary)]"
                  >
                    Tax
                  </label>
                  <input
                    id="tax-in"
                    type="number"
                    step="0.01"
                    inputMode="decimal"
                    value={tax}
                    onChange={(e) => setTax(e.target.value)}
                    className="mt-0.5 w-full rounded-md border border-[var(--border-light)] bg-white px-2 py-1.5 font-mono text-xs dark:border-[var(--border-dark)] dark:bg-[#0c0f0f] dark:text-white"
                  />
                </div>
                <div>
                  <label
                    htmlFor="svc-in"
                    className="font-mono text-[10px] uppercase text-[var(--text-secondary)]"
                  >
                    Svc fee
                  </label>
                  <input
                    id="svc-in"
                    type="number"
                    step="0.01"
                    inputMode="decimal"
                    value={serviceCharge}
                    onChange={(e) => setServiceCharge(e.target.value)}
                    className="mt-0.5 w-full rounded-md border border-[var(--border-light)] bg-white px-2 py-1.5 font-mono text-xs dark:border-[var(--border-dark)] dark:bg-[#0c0f0f] dark:text-white"
                  />
                </div>
                <div>
                  <label
                    htmlFor="tip-in"
                    className="font-mono text-[10px] uppercase text-[var(--text-secondary)]"
                  >
                    Tip
                  </label>
                  <input
                    id="tip-in"
                    type="number"
                    step="0.01"
                    inputMode="decimal"
                    value={tip}
                    onChange={(e) => setTip(e.target.value)}
                    className="mt-0.5 w-full rounded-md border border-[var(--border-light)] bg-white px-2 py-1.5 font-mono text-xs dark:border-[var(--border-dark)] dark:bg-[#0c0f0f] dark:text-white"
                  />
                </div>
              </div>

              <div className="flex items-center justify-between text-sm font-bold text-[var(--accent)] dark:text-white">
                <span>Receipt total</span>
                <span className="font-mono">
                  {normalizedCurrency}{" "}
                  {(computedReceiptTotal > 0
                    ? computedReceiptTotal
                    : Number.parseFloat(receiptTotalOverride) || 0
                  ).toFixed(2)}
                </span>
              </div>
            </div>
          )}

          {error && (
            <p className="rounded-lg border border-red-300 bg-red-50 px-3 py-2 text-xs text-red-800 dark:border-red-900 dark:bg-red-950/40 dark:text-red-200">
              {error}
            </p>
          )}

          <button
            type="button"
            disabled={submitting || scanning}
            onClick={() => void handleSubmit()}
            className="pixel-btn w-full rounded-lg bg-[var(--primary)] px-5 py-3 text-sm font-bold text-white disabled:opacity-60 cursor-pointer"
          >
            {submitting ? "Adding…" : "Add to trip"}
          </button>
        </div>
      </div>
    </div>
  );
}
