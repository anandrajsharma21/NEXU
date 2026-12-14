import {FieldValue} from "firebase-admin/firestore";
import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import {db} from "../core/firebase";
import {financeActor, runOperation} from "./finance.operations";
import {FinancePaths, validateId} from "./finance.paths";
import {requireObject} from "./finance.validation";

export function defaultAccountSetting(orgId: string) {
  return db.doc(FinancePaths.organization(orgId))
    .collection("financePreferences").doc("defaultAccount");
}

export function setDefaultAccount(request: CallableRequest) {
  const uid = financeActor(request);
  const data = requireObject(request.data);
  const orgId = validateId(data.organizationId);
  const accountId = validateId(data.accountId);
  const requestId = validateId(data.requestId);
  return runOperation(uid, orgId, "setDefaultAccount", requestId,
    accountId, async (tx) => {
      const setting = defaultAccountSetting(orgId);
      const account = db.doc(FinancePaths.account(orgId, accountId));
      const [current, selected] = await tx.getAll(setting, account);
      if (selected.get("organizationId") !== orgId ||
          selected.get("isArchived") !== false) {
        throw new HttpsError("failed-precondition", "Account is unavailable.");
      }
      const previousId = current.get("accountId");
      const accounts = account.parent;
      if (!current.exists) {
        const legacy = await tx.get(accounts.where("isDefault", "==", true));
        for (const existing of legacy.docs) {
          if (existing.id !== accountId) {
            tx.update(existing.ref, {isDefault: false});
          }
        }
      } else if (previousId && previousId !== accountId) {
        const previous = await tx.get(accounts.doc(previousId));
        if (previous.exists) tx.update(previous.ref, {isDefault: false});
      }
      const updatedAt = FieldValue.serverTimestamp();
      tx.set(setting, {accountId, updatedAt});
      tx.update(account, {isDefault: true, updatedAt});
      return accountId;
    });
}
