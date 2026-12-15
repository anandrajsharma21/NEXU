import {HttpsError} from "firebase-functions/v2/https";
import {saleTotals} from "../sales/sales.totals";

const states: Record<string, string> = {
  "01": "Jammu and Kashmir", "02": "Himachal Pradesh", "03": "Punjab",
  "04": "Chandigarh", "05": "Uttarakhand", "06": "Haryana", "07": "Delhi",
  "08": "Rajasthan", "09": "Uttar Pradesh", "10": "Bihar", "11": "Sikkim",
  "12": "Arunachal Pradesh", "13": "Nagaland", "14": "Manipur",
  "15": "Mizoram", "16": "Tripura", "17": "Meghalaya", "18": "Assam",
  "19": "West Bengal", "20": "Jharkhand", "21": "Odisha",
  "22": "Chhattisgarh", "23": "Madhya Pradesh", "24": "Gujarat",
  "26": "Dadra and Nagar Haveli and Daman and Diu", "27": "Maharashtra",
  "29": "Karnataka", "30": "Goa", "31": "Lakshadweep", "32": "Kerala",
  "33": "Tamil Nadu", "34": "Puducherry", "35": "Andaman and Nicobar Islands",
  "36": "Telangana", "37": "Andhra Pradesh", "38": "Ladakh",
};
const unionTerritories = new Set(["04", "26", "31", "35", "38"]);
const units = new Set(["NOS", "PCS", "BOX", "PAC", "SET", "PRS", "BTL",
  "BAG", "CTN", "KGS", "GMS", "LTR", "MLT", "MTR", "CMS", "ROL", "OTH"]);

function requiredText(value: unknown, label: string, limit: number) {
  if (typeof value !== "string" || !value.trim() ||
      value.trim().length > limit) {
    throw new HttpsError("invalid-argument", "Enter a valid " + label + ".");
  }
  return value.trim();
}

function gstin(value: unknown, party: string) {
  const id = requiredText(value, party + " GSTIN", 15).toUpperCase();
  if (!/^\d{2}[A-Z]{5}\d{4}[A-Z][1-9A-Z]Z[A-Z0-9]$/.test(id) ||
      !states[id.slice(0, 2)]) {
    throw new HttpsError("invalid-argument", "Invalid " + party + " GSTIN.");
  }
  const digits = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ";
  const sum = [...id.slice(0, 14)].reduce((total, character, index) => {
    const product = digits.indexOf(character) * (index % 2 + 1);
    return total + Math.floor(product / 36) + product % 36;
  }, 0);
  if (id[14] !== digits[(36 - sum % 36) % 36]) {
    throw new HttpsError("invalid-argument", "Invalid " + party + " GSTIN.");
  }
  return id;
}

export function gstInvoiceDetails(value: unknown) {
  if (value === undefined) return null;
  if (!value || typeof value !== "object" || Array.isArray(value)) {
    throw new HttpsError("invalid-argument", "Enter GST invoice details.");
  }
  const data = value as Record<string, unknown>;
  if (data.domesticForwardCharge !== true) {
    throw new HttpsError("invalid-argument", "Confirm the type of GST supply.");
  }
  const stateCode = requiredText(data.stateCode, "place of supply code", 2);
  if (!/^\d{2}$/.test(stateCode) || !states[stateCode]) {
    throw new HttpsError("invalid-argument", "Invalid place of supply code.");
  }
  if (!Array.isArray(data.lines) || !data.lines.length ||
      data.lines.length > 100) {
    throw new HttpsError("invalid-argument", "Complete all GST item details.");
  }
  const lines = data.lines.map((line) => {
    const hsn = requiredText(line?.hsn, "HSN code", 8);
    const unit = requiredText(line?.unit, "unit code", 3).toUpperCase();
    if (!/^(\d{4}|\d{6}|\d{8})$/.test(hsn) || !units.has(unit)) {
      throw new HttpsError("invalid-argument", "Check the HSN and unit codes.");
    }
    return {hsn, unit};
  });
  return {
    sellerName: requiredText(data.sellerName, "supplier legal name", 200),
    sellerGstin: gstin(data.sellerGstin, "supplier"),
    sellerAddress: requiredText(data.sellerAddress, "supplier address", 1000),
    stateCode, lines,
    buyerName: requiredText(data.buyerName, "buyer name", 200),
    buyerAddress: requiredText(data.buyerAddress, "billing address", 1000),
    buyerGstin: data.buyerGstin ? gstin(data.buyerGstin, "buyer") : null,
    deliveryAddress: requiredText(data.deliveryAddress, "delivery address",
      1000),
  };
}

export function buildGstInvoice(
  details: NonNullable<ReturnType<typeof gstInvoiceDetails>>,
  invoice: Record<string, unknown>
) {
  const {lines: classifications, ...parties} = details;
  const lines = invoice.lines;
  if (!Array.isArray(lines) || lines.length !== classifications.length) {
    throw new HttpsError("failed-precondition", "Refresh the invoice lines.");
  }
  const supplierState = details.sellerGstin.slice(0, 2);
  const interstate = supplierState !== details.stateCode;
  const localTax = unionTerritories.has(supplierState) ? "UTGST" : "SGST";
  const amounts = {taxableMinor: 0, taxMinor: 0, cgstMinor: 0,
    localMinor: 0, igstMinor: 0, totalMinor: 0};
  const items = lines.map((line, index) => {
    const rate = line.taxBasisPoints;
    const totals = saleTotals(line.quantity, line.unitPriceMinor,
      line.discountMinor, rate);
    if (rate <= 0 || totals.totalMinor !== line.totalMinor ||
        (line.taxMinor !== undefined && totals.taxMinor !== line.taxMinor) ||
        (line.taxableMinor !== undefined &&
          totals.taxableMinor !== line.taxableMinor)) {
      throw new HttpsError("failed-precondition",
        "GST issuance requires a taxable sale with verified line totals.");
    }
    const cgstMinor = interstate ? 0 : Math.floor(totals.taxMinor / 2);
    const item = {
      ...classifications[index], productId: line.productId,
      rate, taxableMinor: totals.taxableMinor, taxMinor: totals.taxMinor,
      cgstMinor, localMinor: interstate ? 0 : totals.taxMinor - cgstMinor,
      igstMinor: interstate ? totals.taxMinor : 0,
      totalMinor: totals.totalMinor,
    };
    for (const key of Object.keys(amounts) as (keyof typeof amounts)[]) {
      amounts[key] += item[key];
    }
    return item;
  });
  if (!["taxableMinor", "taxMinor", "totalMinor"].every((key) =>
    Number.isSafeInteger(invoice[key]) &&
    amounts[key as keyof typeof amounts] === invoice[key])) {
    throw new HttpsError("failed-precondition", "GST totals do not balance.");
  }
  return {...parties, version: 1, supplierState, localTax, interstate,
    placeOfSupply: states[details.stateCode], reverseCharge: false,
    ...amounts, lines: items};
}

export function creditGstLine(
  gst: ReturnType<typeof buildGstInvoice>, productId: string,
  sold: number, returned: number, quantity: number, refund: number
) {
  const item = gst.lines.find((line) => line.productId === productId);
  if (!item) {
    throw new HttpsError("failed-precondition", "GST invoice line missing.");
  }
  // Allocate tax from cumulative refunds so a sequence of partial returns
  // always reconciles to the original line, including odd paise.
  const proportion = (amount: number, part: bigint, whole: number) =>
    whole === 0 ? BigInt(0) : BigInt(amount) * part / BigInt(whole);
  const cumulative = (units: number) => {
    const total = proportion(item.totalMinor, BigInt(units), sold);
    const tax = proportion(item.taxMinor, total, item.totalMinor);
    const cgst = proportion(item.cgstMinor, tax, item.taxMinor);
    return {tax, cgst};
  };
  const prior = cumulative(returned);
  const after = cumulative(returned + quantity);
  const taxMinor = Number(after.tax - prior.tax);
  const cgstMinor = Number(after.cgst - prior.cgst);
  return {hsn: item.hsn, unit: item.unit, rate: item.rate, taxMinor,
    taxableMinor: refund - taxMinor, cgstMinor,
    localMinor: gst.interstate ? 0 : taxMinor - cgstMinor,
    igstMinor: gst.interstate ? taxMinor : 0};
}
