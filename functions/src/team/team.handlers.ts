import {FieldPath, FieldValue, Transaction} from "firebase-admin/firestore";
import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import {db} from "../core/firebase";
import {financeActor} from "../finance/finance.operations";
import {validateId} from "../finance/finance.paths";
import {requireInteger, requireString} from "../finance/finance.validation";

function employeeCode(value: unknown) {
  const id = requireString(value, "employee code", 40).toUpperCase();
  if (!/^[A-Z0-9][A-Z0-9-]{0,39}$/.test(id)) {
    throw new HttpsError("invalid-argument", "Invalid employee code.");
  }
  return id;
}

function calendarDay(value: unknown) {
  if (typeof value !== "string" || !/^\d{4}-\d\d-\d\d$/.test(value) ||
      !Number.isFinite(Date.parse(value)) ||
      new Date(value).toISOString().slice(0, 10) !== value) {
    throw new HttpsError("invalid-argument", "Invalid attendance date.");
  }
  return value;
}

async function teamAccess(tx: Transaction, request: CallableRequest) {
  const uid = financeActor(request);
  const id = validateId(request.data?.organizationId);
  const org = db.collection("organizations").doc(id);
  const [o, m] = await tx.getAll(org, org.collection("members").doc(uid));
  const role = m.get("role");
  if (o.get("status") !== "active" || m.get("status") !== "active" ||
      m.get("organizationId") !== id || m.get("userId") !== uid ||
      !["owner", "admin", "manager"].includes(role) ||
      (role === "owner") !== (o.get("ownerId") === uid)) {
    throw new HttpsError("permission-denied", "Team access required.");
  }
  return {org, uid, manages: role !== "manager"};
}

export async function teamRoster(request: CallableRequest) {
  const day = calendarDay(request.data?.day);
  const after = request.data?.after ? employeeCode(request.data.after) : null;
  return db.runTransaction(async (tx) => {
    const {org, manages} = await teamAccess(tx, request);
    let query = org.collection("employees").orderBy(FieldPath.documentId());
    if (after) query = query.startAfter(after);
    const page = await tx.get(query.limit(31));
    const docs = page.docs.slice(0, 30);
    const attendance = docs.length ? await tx.getAll(...docs.map((d) =>
      d.ref.collection("attendance").doc(day))) : [];
    const payroll = manages && docs.length ? await tx.getAll(...docs.map((d) =>
      d.ref.collection("payroll").doc(day.slice(0, 7)))) : [];
    return {more: page.size > 30, employees: docs.map((d, i) => ({
      code: d.id, name: d.get("name"), title: d.get("title"),
      active: d.get("active"), revision: d.get("revision"),
      attendance: attendance[i].get("status") ?? null,
      attendanceRevision: attendance[i].get("revision") ?? 0,
      ...(manages ? {payroll: payroll[i].data() ? {
        grossMinor: payroll[i].get("grossMinor"),
        deductionsMinor: payroll[i].get("deductionsMinor"),
        netMinor: payroll[i].get("netMinor"),
      } : null} : {}),
    }))};
  }, {readOnly: true});
}

export async function teamUpdate(request: CallableRequest) {
  const data = request.data;
  const code = employeeCode(data?.code);
  const action = data.action;
  return db.runTransaction(async (tx) => {
    const {org, uid, manages} = await teamAccess(tx, request);
    if (action !== "attendance" && !manages) {
      throw new HttpsError("permission-denied",
        "Team administration required.");
    }
    const ref = org.collection("employees").doc(code);
    const person = await tx.get(ref);
    const stamp = {updatedBy: uid, updatedAt: FieldValue.serverTimestamp()};
    if (action === "profile") {
      const name = requireString(data.name, "name", 120);
      const title = requireString(data.title, "job title", 120);
      if (typeof data.active !== "boolean") {
        throw new HttpsError("invalid-argument", "Invalid employee status.");
      }
      const revision = requireInteger(data.revision, "revision", 0);
      if (person.exists && person.get("name") === name &&
          person.get("title") === title &&
          person.get("active") === data.active) {
        return {success: true};
      }
      if ((person.get("revision") ?? 0) !== revision) {
        throw new HttpsError("aborted", "Employee changed. Refresh.");
      }
      tx.set(ref, {organizationId: org.id, name, title, active: data.active,
        revision: revision + 1, ...stamp});
    } else {
      if (!person.exists || person.get("active") !== true) {
        throw new HttpsError("failed-precondition",
          "Active employee required.");
      }
      const day = calendarDay(data.day);
      if (action === "attendance") {
        const status = data.status;
        if (!["present", "absent", "leave"].includes(status)) {
          throw new HttpsError("invalid-argument", "Invalid attendance.");
        }
        const target = ref.collection("attendance").doc(day);
        const old = await tx.get(target);
        if (old.get("status") === status) return {success: true};
        const revision = requireInteger(data.revision, "revision", 0);
        if ((old.get("revision") ?? 0) !== revision) {
          throw new HttpsError("aborted", "Attendance changed. Refresh.");
        }
        tx.set(target, {status, revision: revision + 1, ...stamp});
      } else if (action === "payroll") {
        const gross = requireInteger(data.grossMinor, "gross pay", 1);
        const deductions = requireInteger(data.deductionsMinor, "deductions",
          0, gross);
        const target = ref.collection("payroll").doc(day.slice(0, 7));
        const old = await tx.get(target);
        if (old.exists && (old.get("grossMinor") !== gross ||
            old.get("deductionsMinor") !== deductions)) {
          throw new HttpsError("already-exists", "Payroll already recorded.");
        }
        if (!old.exists) {
          tx.create(target, {grossMinor: gross,
            deductionsMinor: deductions, netMinor: gross - deductions,
            currency: "INR", ...stamp});
        }
      } else {
        throw new HttpsError("invalid-argument", "Unknown team action.");
      }
    }
    return {success: true};
  });
}
