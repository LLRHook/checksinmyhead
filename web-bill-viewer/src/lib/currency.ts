import type { Bill } from "./api";

const ZERO_DECIMAL_CURRENCIES = new Set([
  "BIF",
  "CLP",
  "DJF",
  "GNF",
  "ISK",
  "JPY",
  "KMF",
  "KRW",
  "PYG",
  "RWF",
  "UGX",
  "VND",
  "VUV",
  "XAF",
  "XOF",
  "XPF",
]);

function currencyDecimals(currency = "USD"): number {
  return ZERO_DECIMAL_CURRENCIES.has(currency.trim().toUpperCase()) ? 0 : 2;
}

export function roundCurrency(amount: number, currency = "USD"): number {
  const factor = currencyDecimals(currency) === 0 ? 1 : 100;
  return Math.round((amount + Number.EPSILON) * factor) / factor;
}

const usdFormatter = new Intl.NumberFormat("en-US", {
  style: "currency",
  currency: "USD",
  minimumFractionDigits: 2,
  maximumFractionDigits: 2,
});

export function formatMoney(amount: number, currency = "USD"): string {
  const normalizedCurrency = currency.trim().toUpperCase() || "USD";
  const decimals = currencyDecimals(normalizedCurrency);
  try {
    return new Intl.NumberFormat(undefined, {
      style: "currency",
      currency: normalizedCurrency,
      minimumFractionDigits: decimals,
      maximumFractionDigits: decimals,
    }).format(amount);
  } catch {
    return `${normalizedCurrency} ${amount.toFixed(decimals)}`;
  }
}

export function billCurrencyCode(bill: Bill): string {
  return bill.currency_code?.trim().toUpperCase() || "USD";
}

function billUSDExchangeRate(bill: Bill): number {
  const rate = bill.usd_exchange_rate;
  return typeof rate === "number" && Number.isFinite(rate) && rate > 0
    ? rate
    : 1;
}

export function toUSD(value: number, bill: Bill): number {
  return (
    Math.round((value * billUSDExchangeRate(bill) + Number.EPSILON) * 100) / 100
  );
}

export function formatUSDMoney(value: number): string {
  return `${usdFormatter.format(value)} USD`;
}

export function formatOriginalMoney(value: number, bill: Bill): string {
  const currency = billCurrencyCode(bill);
  if (currency === "USD") return formatUSDMoney(value);
  const decimals = currencyDecimals(currency);

  try {
    return new Intl.NumberFormat("en-US", {
      style: "currency",
      currency,
      currencyDisplay: "code",
      minimumFractionDigits: decimals,
      maximumFractionDigits: decimals,
    }).format(value);
  } catch {
    return `${currency} ${value.toFixed(decimals)}`;
  }
}
