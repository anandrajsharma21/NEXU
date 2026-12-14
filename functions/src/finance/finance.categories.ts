import {FieldValue} from "firebase-admin/firestore";
import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import {db} from "../core/firebase";
import {digest, financeActor, runOperation} from "./finance.operations";
import {FinancePaths, validateId} from "./finance.paths";
import {requireObject, requireString} from "./finance.validation";

export function addFinanceCategory(request: CallableRequest) {
  const uid = financeActor(request);
  const data = requireObject(request.data);
  const org = validateId(data.organizationId);
  const requestId = validateId(data.requestId);
  const name = requireString(data.name, "category name", 80)
    .replace(/\s+/g, " ");
  const type = data.type;
  if (type !== "income" && type !== "expense") {
    throw new HttpsError("invalid-argument", "Choose income or expense.");
  }
  const id = "custom-" + digest([type, name.toLowerCase()]);
  return runOperation(uid, org, "addFinanceCategory", requestId,
    {name, type}, async (tx) => {
      const ref = db.doc(FinancePaths.category(org, id));
      const existing = await tx.get(ref);
      if (existing.exists) {
        throw new HttpsError("already-exists", "Category already exists.");
      }
      const now = FieldValue.serverTimestamp();
      tx.create(ref, {organizationId: org, name, type,
        isSystem: false, isArchived: false, createdAt: now, updatedAt: now});
      return id;
    });
}

export function archiveFinanceCategory(request: CallableRequest) {
  return changeCategoryArchive(request, true);
}

export function restoreFinanceCategory(request: CallableRequest) {
  return changeCategoryArchive(request, false);
}

function changeCategoryArchive(request: CallableRequest, archived: boolean) {
  const uid = financeActor(request);
  const data = requireObject(request.data);
  const org = validateId(data.organizationId);
  const id = validateId(data.categoryId);
  const requestId = validateId(data.requestId);
  return runOperation(uid, org, "setFinanceCategoryArchive", requestId,
    {id, archived}, async (tx) => {
      const ref = db.doc(FinancePaths.category(org, id));
      const existing = await tx.get(ref);
      if (existing.get("organizationId") !== org ||
          existing.get("isSystem") !== false) {
        throw new HttpsError("failed-precondition", "Category unavailable.");
      }
      if (existing.get("isArchived") !== archived) {
        tx.update(ref, {isArchived: archived,
          updatedAt: FieldValue.serverTimestamp()});
      }
      return id;
    });
}
