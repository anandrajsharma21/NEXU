import {FieldValue} from "firebase-admin/firestore";
import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import {db} from "../core/firebase";
import {financeActor, runOperation} from "../finance/finance.operations";
import {FinancePaths, validateId} from "../finance/finance.paths";
import {inventoryKey} from "../inventory/inventory.validation";

type Settlement = "payment" | "refund";

export function settlementId(
  kind: Settlement, uid: string, requestId: string
) {
  return "purchase-" + kind + "-" + inventoryKey([uid, requestId]);
}

export function settlementClosure(orgId: string, id: string) {
  return db.doc(FinancePaths.organization(orgId))
    .collection("closedPurchaseSettlements").doc(id);
}

export async function resolvePurchaseSettlement(request: CallableRequest) {
  const uid = financeActor(request);
  const orgId = validateId(request.data?.organizationId);
  const requestId = validateId(request.data?.requestId);
  const kind = request.data?.kind;
  if (kind !== "payment" && kind !== "refund") {
    throw new HttpsError("invalid-argument", "Invalid settlement type.");
  }
  const id = settlementId(kind, uid, requestId);
  const entry = db.doc(FinancePaths.transaction(orgId, id));
  const closure = settlementClosure(orgId, id);
  const result = await runOperation(
    uid, orgId, "resolvePurchaseSettlement", id, kind,
    async (tx) => {
      const existing = await tx.get(entry);
      if (existing.exists) {
        const module = kind === "payment" ?
          "purchasePayment" : "purchaseRefund";
        if (existing.get("createdBy") !== uid ||
            existing.get("organizationId") !== orgId ||
            existing.get("sourceModule") !== module) {
          throw new HttpsError("permission-denied", "Settlement unavailable.");
        }
        return "recorded";
      }
      tx.create(closure, {createdBy: uid, kind,
        createdAt: FieldValue.serverTimestamp()});
      return "closed";
    }
  );
  return {status: result.id};
}
